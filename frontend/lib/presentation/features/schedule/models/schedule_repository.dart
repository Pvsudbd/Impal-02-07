import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/auth_session_cache.dart';
import '../../team/models/team_task_repository.dart';
import 'schedule_model.dart';

class ScheduleRepository {
  static final ScheduleRepository _instance = ScheduleRepository._internal();
  factory ScheduleRepository() => _instance;
  ScheduleRepository._internal();

  static const String _storageKey = 'saved_schedules_v1';
  static const String _mutedIdsStorageKey = 'muted_schedule_ids_v1';
  static const Duration _fetchTtl = Duration(seconds: 45);

  final ValueNotifier<List<ScheduleModel>> schedulesNotifier =
      ValueNotifier<List<ScheduleModel>>(_defaultSchedules);
  final ValueNotifier<int> carouselFocusTick = ValueNotifier<int>(0);

  void requestCarouselFocus() => carouselFocusTick.value++;

  final Set<String> _mutedScheduleIds = {};
  bool _mutedIdsLoaded = false;
  bool _initialized = false;
  Future<void>? _inFlightFetch;
  DateTime? _lastFetchedAt;
  Timer? _persistDebounce;

  Future<void> _ensureMutedIdsLoaded() async {
    if (_mutedIdsLoaded) return;
    _mutedIdsLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_mutedIdsStorageKey) ?? const [];
      _mutedScheduleIds
        ..clear()
        ..addAll(saved);
    } catch (_) {}
  }

  bool isLocallyMuted(String id) => _mutedScheduleIds.contains(id);

  Future<void> setLocalAlertState(String id, bool isAlertEnabled) async {
    await _ensureMutedIdsLoaded();
    if (isAlertEnabled) {
      _mutedScheduleIds.remove(id);
    } else {
      _mutedScheduleIds.add(id);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _mutedIdsStorageKey,
        _mutedScheduleIds.toList(),
      );
    } catch (_) {}
  }

  Future<String?> _getToken() async {
    try {
      return await AuthSessionCache.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Sinkronisasi data jadwal terbaru dari Backend API
  Future<void> fetchSchedulesFromApi({bool force = false}) {
    if (!force &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _fetchTtl) {
      return Future.value();
    }
    if (_inFlightFetch != null) {
      return _inFlightFetch!;
    }
    final future = _performFetchSchedulesFromApi().whenComplete(() {
      _inFlightFetch = null;
      if (force) {
        requestCarouselFocus();
      }
    });
    _inFlightFetch = future;
    return future;
  }

  Future<void> _performFetchSchedulesFromApi() async {
    await _ensureMutedIdsLoaded();
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final response = await ApiClient.get('/api/agenda', token: token);
      if (response['status'] == 'success' && response['data'] is List) {
        _lastFetchedAt = DateTime.now();
        final List<dynamic> rawList = response['data'];
        final currentMap = {for (final s in schedulesNotifier.value) s.id: s};
        final agendaList = rawList.map((item) {
          final rawMap = item as Map<String, dynamic>;
          var m = ScheduleModel.fromMap(rawMap);
          final existing = currentMap[m.id];
          final serverHasAlert = rawMap.containsKey('isAlertEnabled') ||
              rawMap.containsKey('is_alert_enabled');
          if (!serverHasAlert) {
            final fallbackAlert = _mutedIdsLoaded
                ? !isLocallyMuted(m.id)
                : (existing?.isAlertEnabled ?? true);
            m = m.copyWith(isAlertEnabled: fallbackAlert);
          }
          if (existing != null &&
              existing.teamName != null &&
              existing.teamName!.isNotEmpty &&
              (m.teamName == null || m.teamName!.isEmpty)) {
            m = m.copyWith(teamName: existing.teamName);
          }
          return m;
        }).toList();

        // Pertahankan rapat kelompok yang sudah ada di schedulesNotifier agar tidak tertimpa
        final agendaIds = agendaList.map((s) => s.id).toSet();
        final teamMeetings = schedulesNotifier.value
            .where((s) =>
                (s.teamName != null && s.teamName!.isNotEmpty) &&
                !agendaIds.contains(s.id))
            .toList();

        schedulesNotifier.value = _deduplicateById([...agendaList, ...teamMeetings]);
        await _persist();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SCHEDULE_REPO] fetchSchedulesFromApi error: $e');
      }
    }
  }

  /// Sinkronisasi rapat kelompok dari remote PostgreSQL (didelegasikan ke TeamTaskRepository)
  Future<void> fetchTeamMeetingsFromApi(
    String teamCodeOrName, {
    String? targetTeamName,
  }) async {
    await TeamTaskRepository().fetchMeetingsFromApi(
      teamCodeOrName,
      targetTeamName: targetTeamName,
    );
  }

  Future<void> init() async {
    if (_initialized) {
      await _ensureMutedIdsLoaded();
      await fetchSchedulesFromApi();
      return;
    }
    _initialized = true;
    await _ensureMutedIdsLoaded();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);

    if (raw != null && raw.isNotEmpty) {
      try {
        final List<dynamic> list = json.decode(raw);
        schedulesNotifier.value = list
            .map((item) =>
                ScheduleModel.fromMap(item as Map<String, dynamic>))
            .toList();
      } catch (_) {
        schedulesNotifier.value = _defaultSchedules;
      }
    } else {
      schedulesNotifier.value = _defaultSchedules;
    }

    // Ambil data terbaru dari backend MySQL
    await fetchSchedulesFromApi();
  }

  List<ScheduleModel> get schedules => schedulesNotifier.value;

  ScheduleModel? getById(String id) {
    try {
      return schedulesNotifier.value.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  List<ScheduleModel> _deduplicateById(List<ScheduleModel> items) {
    final seenIds = <String>{};
    final result = <ScheduleModel>[];
    for (final item in items) {
      if (item.id.isEmpty || seenIds.add(item.id)) {
        result.add(item);
      }
    }
    return result;
  }

  Future<String?> addSchedule(ScheduleModel item) async {
    // 1. Optimistic update tampilan lokal (simpan snapshot untuk rollback)
    final previousList = List<ScheduleModel>.from(schedulesNotifier.value);
    final current = previousList.where((s) => s.id != item.id).toList();
    current.insert(0, item);
    schedulesNotifier.value = current;
    await _persist();

    // 2. Kirim dan simpan ke Backend API & PostgreSQL
    final token = await _getToken();
    if (token == null || token.isEmpty) return null;

    try {
      String dayName(DateTime dt) {
        const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
        return days[dt.weekday - 1];
      }

      final isCourse = item.type.toLowerCase() == 'lecture';
      final isMeeting = item.type.toLowerCase() == 'meeting';
      final resolvedCourseName = item.course ?? item.title;
      final body = {
        'id': item.id,
        'title': item.title,
        'type': item.type,
        'agendaType': isCourse ? 'COURSE' : 'PERSONAL',
        'timeStart': item.timeStart,
        'timeEnd': item.timeEnd,
        'date': item.date.toIso8601String(),
        'course': resolvedCourseName,
        'courseName': resolvedCourseName,
        'day': dayName(item.date),
        'room': item.location ?? 'Classroom',
        'category': isCourse ? 'Kuliah' : (isMeeting ? 'Meeting' : 'External'),
        'location': item.location ?? '',
        'notes': item.notes ?? '',
        'meetingUrl': item.meetingUrl ?? '',
        'meeting_url': item.meetingUrl ?? '',
        'isAlertEnabled': item.isAlertEnabled,
        'is_alert_enabled': item.isAlertEnabled,
        if (item.teamName != null && item.teamName!.isNotEmpty) 'teamName': item.teamName,
      };

      final response = await ApiClient.post('/api/agenda', body, token: token);
      if (response['status'] == 'success') {
        var resolvedItem = item;
        if (response['data'] is Map<String, dynamic>) {
          final resMap = response['data'] as Map<String, dynamic>;
          var serverItem = ScheduleModel.fromMap(resMap);
          if (resMap['date'] == null) {
            serverItem = serverItem.copyWith(date: item.date);
          }
          serverItem = serverItem.copyWith(repeat: item.repeat);
          if (item.teamName != null && item.teamName!.isNotEmpty) {
            serverItem = serverItem.copyWith(teamName: item.teamName);
          }
          if (!serverItem.hasMeetingUrl && item.hasMeetingUrl) {
            serverItem = serverItem.copyWith(meetingUrl: item.meetingUrl);
          }
          final serverHasAlert = resMap.containsKey('isAlertEnabled') ||
              resMap.containsKey('is_alert_enabled');
          if (!serverHasAlert) {
            serverItem = serverItem.copyWith(isAlertEnabled: item.isAlertEnabled);
          }
          resolvedItem = serverItem;
          final updatedList = List<ScheduleModel>.from(schedulesNotifier.value);
          final idx = updatedList.indexWhere((s) => s.id == item.id);
          if (idx != -1) {
            updatedList[idx] = serverItem;
            schedulesNotifier.value = _deduplicateById(updatedList);
            await _persist();
          }
        }

        // Sinkronisasi ke PostgreSQL jika berupa rapat kelompok (delegasikan ke TeamTaskRepository)
        if (resolvedItem.teamName != null && resolvedItem.teamName!.trim().isNotEmpty) {
          try {
            await TeamTaskRepository().addMeeting(resolvedItem.teamName!, resolvedItem);
          } catch (e) {
            if (kDebugMode) {
              debugPrint('[SCHEDULE_REPO] addSchedule delegate error: $e');
            }
          }
        }
        return null;
      }

      // Rollback jika server menolak
      schedulesNotifier.value = previousList;
      await _persist();
      return _normalizeApiError(
        response['message'],
        'Failed to sync schedule with server.',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SCHEDULE_REPO] addSchedule API error: $e');
      }
      schedulesNotifier.value = previousList;
      await _persist();
      return 'Unable to connect to server. Changes were reverted.';
    }
  }

  Future<void> syncScheduleLocally(ScheduleModel item) async {
    await setLocalAlertState(item.id, item.isAlertEnabled);
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    final idx = current.indexWhere((s) => s.id == item.id);
    if (idx != -1) {
      current[idx] = item;
      schedulesNotifier.value = current;
      await _persist();
    }
  }

  Future<String?> updateSchedule(ScheduleModel item) async {
    await setLocalAlertState(item.id, item.isAlertEnabled);

    // 1. Optimistic update tampilan lokal (simpan snapshot untuk rollback)
    final previousList = List<ScheduleModel>.from(schedulesNotifier.value);
    final current = List<ScheduleModel>.from(previousList);
    final index = current.indexWhere((s) => s.id == item.id);
    if (index != -1) {
      current[index] = item;
      schedulesNotifier.value = current;
      await _persist();
    }

    final isTeamMeeting =
        item.teamName != null && item.teamName!.trim().isNotEmpty;

    // 2. Kirim update ke Backend API & PostgreSQL
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      if (isTeamMeeting) {
        await TeamTaskRepository().updateMeeting(item.teamName!, item);
      }
      return null;
    }

    if (isTeamMeeting) {
      try {
        await TeamTaskRepository().updateMeeting(item.teamName!, item);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[SCHEDULE_REPO] updateSchedule team meeting error: $e');
        }
      }
      if (item.id.startsWith('meeting_')) {
        return null;
      }
    }

    try {
      String dayName(DateTime dt) {
        const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
        return days[dt.weekday - 1];
      }

      final isCourse = item.type.toLowerCase() == 'lecture';
      final isMeeting = item.type.toLowerCase() == 'meeting';
      final resolvedCourseName = item.course ?? item.title;
      final body = {
        'id': item.id,
        'title': item.title,
        'type': item.type,
        'agendaType': isCourse ? 'COURSE' : 'PERSONAL',
        'timeStart': item.timeStart,
        'timeEnd': item.timeEnd,
        'date': item.date.toIso8601String(),
        'course': resolvedCourseName,
        'courseName': resolvedCourseName,
        'day': dayName(item.date),
        'room': item.location ?? 'Classroom',
        'category': isCourse ? 'Kuliah' : (isMeeting ? 'Meeting' : 'External'),
        'location': item.location ?? '',
        'notes': item.notes ?? '',
        'meetingUrl': item.meetingUrl ?? '',
        'meeting_url': item.meetingUrl ?? '',
        'isAlertEnabled': item.isAlertEnabled,
        'is_alert_enabled': item.isAlertEnabled,
        if (item.teamName != null && item.teamName!.isNotEmpty) 'teamName': item.teamName,
      };

      final response = await ApiClient.put('/api/agenda/${item.id}', body, token: token);
      if (response['status'] == 'success') {
        if (response['data'] is Map<String, dynamic>) {
          final resMap = response['data'] as Map<String, dynamic>;
          var serverItem = ScheduleModel.fromMap(resMap);
          if (resMap['date'] == null) {
            serverItem = serverItem.copyWith(date: item.date);
          }
          serverItem = serverItem.copyWith(repeat: item.repeat);
          if (item.teamName != null && item.teamName!.isNotEmpty) {
            serverItem = serverItem.copyWith(teamName: item.teamName);
          }
          if (!serverItem.hasMeetingUrl && item.hasMeetingUrl) {
            serverItem = serverItem.copyWith(meetingUrl: item.meetingUrl);
          }
          final serverHasAlert = resMap.containsKey('isAlertEnabled') ||
              resMap.containsKey('is_alert_enabled');
          if (!serverHasAlert) {
            serverItem = serverItem.copyWith(isAlertEnabled: item.isAlertEnabled);
          }
          final updatedList = List<ScheduleModel>.from(schedulesNotifier.value);
          final idx = updatedList.indexWhere((s) => s.id == item.id);
          if (idx != -1) {
            updatedList[idx] = serverItem;
            schedulesNotifier.value = _deduplicateById(updatedList);
            await _persist();
          }
        }
        return null;
      }

      // Team meetings live in `meeting_schedule` (not `agenda`), so 404 on
      // `/api/agenda/<id>` must NOT roll back a team meeting update.
      // Likewise, local seed/offline schedules (`sch_*`) may not exist on the
      // server yet; keep the local edit instead of blocking the user from saving.
      final rawMsg = (response['message'] ?? '').toString().toLowerCase();
      final isNotFound =
          rawMsg.contains('tidak ditemukan') || rawMsg.contains('not found');
      if (isTeamMeeting || (isNotFound && item.id.startsWith('sch_'))) {
        return null;
      }

      schedulesNotifier.value = previousList;
      await _persist();
      return _normalizeApiError(
        response['message'],
        'Failed to update schedule on server.',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SCHEDULE_REPO] updateSchedule API error: $e');
      }
      if (isTeamMeeting) {
        return null;
      }
      schedulesNotifier.value = previousList;
      await _persist();
      return 'Unable to connect to server. Changes were reverted.';
    }
  }

  Future<String?> deleteSchedule(String id, {String? teamName}) async {
    // 1. Optimistic delete tampilan lokal (simpan snapshot untuk rollback)
    final previousList = List<ScheduleModel>.from(schedulesNotifier.value);
    final current = List<ScheduleModel>.from(previousList);
    final targetItem = current.where((s) => s.id == id).firstOrNull;
    final targetTeam = teamName ?? targetItem?.teamName;

    current.removeWhere((s) => s.id == id);
    schedulesNotifier.value = current;
    await _persist();

    // 2. Hapus di Backend API & PostgreSQL
    final token = await _getToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await ApiClient.delete('/api/agenda/$id', token: token);
      if (response['status'] == 'success') {
        if (targetTeam != null && targetTeam.trim().isNotEmpty) {
          try {
            await TeamTaskRepository().deleteMeeting(targetTeam, id);
          } catch (e) {
            if (kDebugMode) {
              debugPrint('[SCHEDULE_REPO] deleteMeeting delegate error: $e');
            }
          }
        }
        return null;
      }

      schedulesNotifier.value = previousList;
      await _persist();
      return _normalizeApiError(
        response['message'],
        'Failed to delete schedule on server.',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SCHEDULE_REPO] deleteSchedule API error: $e');
      }
      schedulesNotifier.value = previousList;
      await _persist();
      return 'Unable to connect to server. Changes were reverted.';
    }
  }

  static String _normalizeApiError(dynamic rawMessage, String fallback) {
    final msg = rawMessage?.toString().trim() ?? '';
    if (msg.isEmpty) return fallback;
    final lower = msg.toLowerCase();
    if (lower.contains('waktu mulai harus lebih awal')) {
      return 'Start time must be earlier than end time.';
    }
    if (lower.contains('maksimal 30 mata kuliah')) {
      return 'Maximum limit of 30 custom courses reached.';
    }
    if (lower.contains('room maksimal 50')) {
      return 'Location / room cannot exceed 50 characters.';
    }
    if (lower.contains('format waktu')) {
      return 'Invalid time format. Use HH:MM (00:00 - 23:59).';
    }
    if (lower.contains('field wajib diisi')) {
      return 'Please complete all required schedule fields.';
    }
    if (lower.contains('tidak ditemukan')) {
      return 'Schedule or course not found on server.';
    }
    return msg;
  }

  Future<void> clearLocalCache() async {
    _initialized = false;
    schedulesNotifier.value = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }

  void resetToDefault() {
    _inFlightFetch = null;
    _lastFetchedAt = null;
    schedulesNotifier.value = _defaultSchedules;
  }

  /// Detects whether a proposed schedule overlaps in time with any existing schedule on the same date.
  /// Returns a list of all conflicting schedules.
  List<ScheduleModel> findConflicts({
    required DateTime date,
    required String timeStart,
    required String timeEnd,
    String? excludeId,
  }) {
    final startMinutes = _timeStringToMinutes(timeStart);
    final endMinutes = _timeStringToMinutes(timeEnd);
    if (startMinutes == null || endMinutes == null) return [];

    return schedulesNotifier.value.where((s) {
      if (excludeId != null && s.id == excludeId) return false;
      // Must be on the exact same calendar day
      if (s.date.year != date.year ||
          s.date.month != date.month ||
          s.date.day != date.day) {
        return false;
      }
      final sStart = _timeStringToMinutes(s.timeStart);
      final sEnd = _timeStringToMinutes(s.timeEnd);
      if (sStart == null || sEnd == null) return false;

      // Interval overlap: (startA < endB) && (endA > startB)
      return startMinutes < sEnd && endMinutes > sStart;
    }).toList();
  }

  static int? _timeStringToMinutes(String timeStr) {
    try {
      final parts = timeStr.trim().split(':');
      if (parts.length < 2) return null;
      final h = int.parse(parts[0].trim());
      final m = int.parse(parts[1].trim().split(' ')[0]);
      return h * 60 + m;
    } catch (_) {
      return null;
    }
  }

  static ScheduleModel get defaultTeamSchedule {
    final now = DateTime.now();
    return ScheduleModel(
      id: 'sch_3',
      title: 'MEETING IMPAL',
      type: 'External',
      location: 'Discord - Group IMPAL',
      status: 'Upcoming',
      date: now.add(const Duration(days: 1)),
      timeStart: '19:00',
      timeEnd: '20:30',
      timeZone: 'WIB',
      notes: 'Discussion on frontend and backend integration continuation for sprint 2',
      repeat: false,
    );
  }

  Future<void> _persist() async {
    _persistDebounce?.cancel();
    _persistDebounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final list = schedulesNotifier.value.map((s) => s.toMap()).toList();
        await prefs.setString(_storageKey, json.encode(list));
      } catch (_) {}
    });
  }

  static List<ScheduleModel> get _defaultSchedules {
    final now = DateTime.now();

    String fmt(DateTime dt) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }

    final morningStart = now.subtract(const Duration(hours: 3));
    final morningEnd = now.subtract(const Duration(hours: 1));
    final ongoingStart = now.subtract(const Duration(minutes: 30));
    final ongoingEnd = now.add(const Duration(minutes: 90));

    return [
      ScheduleModel(
        id: 'sch_1',
        title: 'UBXCCB2 - LINGUISTICS & COMMUNICATION',
        type: 'Lecture',
        course: 'UBXCCB2 • LINGUISTICS & COMMUNICATION',
        location: 'KTT B-106 • SSIF-04-REG-GAB02',
        status: 'Overdue',
        date: now,
        timeStart: fmt(morningStart),
        timeEnd: fmt(morningEnd),
        notes: 'Lecture 7: Bibliography and Citation Formatting',
        repeat: true,
      ),
      ScheduleModel(
        id: 'sch_2',
        title: 'SSIF-04-REG • Software Testing & Implementation',
        type: 'Lecture',
        course: 'SSIF-04-REG • Software Testing & Implementation',
        location: 'Lab 3 • Gedung TULT 05.02',
        status: 'Ongoing',
        date: now,
        timeStart: fmt(ongoingStart),
        timeEnd: fmt(ongoingEnd),
        notes: 'Flutter Unit Testing & Integration Testing Lab',
        repeat: true,
      ),
      defaultTeamSchedule,
      ScheduleModel(
        id: 'sch_4',
        title: 'IMPAL Project Mentoring',
        type: 'External',
        location: 'Building B Conference Room, 2nd Floor',
        status: 'Upcoming',
        date: now.add(const Duration(days: 1)),
        timeStart: '10:00',
        timeEnd: '11:30',
        notes: 'Weekly sprint progress report with lab assistant',
        repeat: false,
      ),
      ScheduleModel(
        id: 'sch_5',
        title: 'Advanced Calculus - Tutorial',
        type: 'Lecture',
        course: 'Advanced Calculus',
        location: 'KTT A-101 • Academic Hall',
        status: 'Upcoming',
        date: now.add(const Duration(days: 4)),
        timeStart: '08:00',
        timeEnd: '10:00',
        notes: 'Problem set practice for multiple integrals quiz 2',
        repeat: true,
      ),
    ];
  }
}
