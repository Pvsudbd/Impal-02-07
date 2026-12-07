import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_client.dart';
import '../../team/models/team_task_repository.dart';
import 'schedule_model.dart';

class ScheduleRepository {
  static final ScheduleRepository _instance = ScheduleRepository._internal();
  factory ScheduleRepository() => _instance;
  ScheduleRepository._internal();

  static const String _storageKey = 'saved_schedules_v1';

  final ValueNotifier<List<ScheduleModel>> schedulesNotifier =
      ValueNotifier<List<ScheduleModel>>(_defaultSchedules);

  bool _initialized = false;
  bool _isApiSynced = false;

  bool get isApiSynced => _isApiSynced;

  Future<String?> _getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('auth_token') ?? prefs.getString('jwt_token');
    } catch (_) {
      return null;
    }
  }

  /// Sinkronisasi meeting kelompok secara lokal ke schedulesNotifier tanpa memicu POST balik.
  void syncTeamMeetingUpsert(ScheduleModel meeting) {
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    final idx = current.indexWhere((s) => s.id == meeting.id);
    if (idx != -1) {
      current[idx] = meeting;
    } else {
      current.insert(0, meeting);
    }
    schedulesNotifier.value = current;
    _persist();
  }

  /// Menggabungkan daftar meeting kelompok ke schedulesNotifier sambil menjaga timeEnd akurat.
  void syncTeamMeetingsBatch(List<ScheduleModel> meetings) {
    if (meetings.isEmpty) return;
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    var changed = false;
    for (final m in meetings) {
      final idx = current.indexWhere((s) => s.id == m.id);
      if (idx == -1) {
        current.add(m);
        changed = true;
      } else {
        final existing = current[idx];
        final merged = m.copyWith(
          timeEnd: existing.timeEnd.trim().isNotEmpty ? existing.timeEnd : m.timeEnd,
          teamName: (m.teamName?.trim().isNotEmpty ?? false) ? m.teamName : existing.teamName,
          meetingUrl: existing.meetingUrl ?? m.meetingUrl,
        );
        if (existing.teamName != merged.teamName || existing.title != merged.title) {
          current[idx] = merged;
          changed = true;
        }
      }
    }
    if (changed) {
      schedulesNotifier.value = current;
      _persist();
    }
  }

  /// Menghapus meeting kelompok secara lokal dari schedulesNotifier tanpa memicu DELETE balik.
  void syncTeamMeetingRemove(String id) {
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    final before = current.length;
    current.removeWhere((s) => s.id == id);
    if (current.length != before) {
      schedulesNotifier.value = current;
      _persist();
    }
  }

  /// Sinkronisasi data jadwal terbaru dari Backend API
  Future<void> fetchSchedulesFromApi() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final response = await ApiClient.get('/api/agenda', token: token);
      if (response['status'] == 'success' && response['data'] is List) {
        _isApiSynced = true;
        final List<dynamic> rawList = response['data'];
        final currentMap = {for (final s in schedulesNotifier.value) s.id: s};
        final agendaList = rawList.map((item) {
          final rawMap = item as Map<String, dynamic>;
          final m = ScheduleModel.fromMap(rawMap);
          final existing = currentMap[m.id];
          if (existing == null) return m;

          final preservedTeam = (m.teamName == null || m.teamName!.isEmpty)
              ? existing.teamName
              : m.teamName;
          final preservedNotes = (m.notes == null || m.notes!.trim().isEmpty)
              ? existing.notes
              : m.notes;
          final preservedUrl =
              (m.meetingUrl == null || m.meetingUrl!.trim().isEmpty)
                  ? existing.meetingUrl
                  : m.meetingUrl;
          final preservedDate = (m.type.toLowerCase() == 'lecture' &&
                  existing.date.weekday == m.date.weekday)
              ? existing.date
              : m.date;

          return m.copyWith(
            teamName: preservedTeam,
            notes: preservedNotes,
            meetingUrl: preservedUrl,
            date: preservedDate,
            repeat: rawMap.containsKey('repeat') ? m.repeat : existing.repeat,
            isAlertEnabled: existing.isAlertEnabled,
          );
        }).toList();

        // Gabungkan rapat kelompok dari semua group yang sudah ter-load di TeamTaskRepository
        final agendaIds = agendaList.map((s) => s.id).toSet();
        final mergedTeamMeetings = <ScheduleModel>[];
        for (final m in TeamTaskRepository().allMeetings) {
          if (m.id == 'sch_3' || m.id == 'sch_4') continue;
          if (agendaIds.add(m.id)) {
            mergedTeamMeetings.add(m);
          }
        }
        // Pertahankan meeting lokal yang belum tersinkron ke server
        for (final s in schedulesNotifier.value) {
          if (s.id == 'sch_1' ||
              s.id == 'sch_2' ||
              s.id == 'sch_3' ||
              s.id == 'sch_4' ||
              s.id == 'sch_5') {
            continue;
          }
          if ((s.teamName != null && s.teamName!.isNotEmpty) &&
              agendaIds.add(s.id)) {
            mergedTeamMeetings.add(s);
          }
        }

        schedulesNotifier.value = [...agendaList, ...mergedTeamMeetings];
        await _persist();
      }
    } catch (e) {
      debugPrint('[SCHEDULE_REPO] fetchSchedulesFromApi error: $e');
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
      await fetchSchedulesFromApi();
      return;
    }
    _initialized = true;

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

  Future<void> addSchedule(ScheduleModel item) async {
    // 1. Optimistic update tampilan lokal
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    current.insert(0, item);
    schedulesNotifier.value = current;
    await _persist();

    // 2. Kirim dan simpan ke Backend API & MySQL
    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        String dayName(DateTime dt) {
          const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
          return days[dt.weekday - 1];
        }

        final isCourse = item.type.toLowerCase() == 'lecture';
        final isMeeting = item.type.toLowerCase() == 'meeting';
        final body = {
          'id': item.id,
          'title': item.title,
          'type': item.type,
          'agendaType': isCourse ? 'COURSE' : 'PERSONAL',
          'timeStart': item.timeStart,
          'timeEnd': item.timeEnd,
          'date': item.date.toIso8601String(),
          'courseCode': item.course ?? item.title,
          'day': dayName(item.date),
          'room': item.location ?? 'Classroom',
          'category': isCourse ? 'Kuliah' : (isMeeting ? 'Meeting' : 'External'),
          'location': item.location ?? '',
          'notes': item.notes ?? '',
          if (item.meetingUrl != null && item.meetingUrl!.isNotEmpty) 'meetingUrl': item.meetingUrl,
          if (item.teamName != null && item.teamName!.isNotEmpty) 'teamName': item.teamName,
        };

        var syncedItem = item;
        final response = await ApiClient.post('/api/agenda', body, token: token);
        if (response['status'] == 'success' && response['data'] != null) {
          var serverItem = ScheduleModel.fromMap(response['data'] as Map<String, dynamic>);
          serverItem = serverItem.copyWith(
            teamName: (item.teamName != null && item.teamName!.isNotEmpty)
                ? item.teamName
                : serverItem.teamName,
            meetingUrl: item.meetingUrl ?? serverItem.meetingUrl,
            timeStart: item.timeStart.isNotEmpty ? item.timeStart : serverItem.timeStart,
            timeEnd: item.timeEnd.isNotEmpty ? item.timeEnd : serverItem.timeEnd,
            date: item.date,
          );
          syncedItem = serverItem;
          final updatedList = List<ScheduleModel>.from(schedulesNotifier.value);
          final idx = updatedList.indexWhere((s) => s.id == item.id);
          if (idx != -1) {
            updatedList[idx] = serverItem;
            schedulesNotifier.value = updatedList;
            await _persist();
          }
        }

        // Sinkronisasi ke PostgreSQL jika berupa rapat kelompok (delegasikan ke TeamTaskRepository)
        if (syncedItem.teamName != null && syncedItem.teamName!.trim().isNotEmpty) {
          try {
            await TeamTaskRepository().addMeeting(
              syncedItem.teamName!,
              syncedItem,
              syncToScheduleRepo: false,
            );
          } catch (e) {
            debugPrint('[SCHEDULE_REPO] addSchedule delegate error: $e');
          }
        }
      } catch (e) {
        debugPrint('[SCHEDULE_REPO] addSchedule API error: $e');
      }
    } else if (item.teamName != null && item.teamName!.trim().isNotEmpty) {
      await TeamTaskRepository().addMeeting(
        item.teamName!,
        item,
        syncToScheduleRepo: false,
      );
    }
  }

  Future<void> updateSchedule(ScheduleModel item) async {
    // 1. Optimistic update tampilan lokal
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    final index = current.indexWhere((s) => s.id == item.id);
    final previousItem = index != -1 ? current[index] : null;
    if (index != -1) {
      current[index] = item;
      schedulesNotifier.value = current;
      await _persist();
    }

    // 2. Kirim update ke Backend API & DB
    final token = await _getToken();
    final oldTeam = previousItem?.teamName?.trim() ?? '';
    final newTeam = item.teamName?.trim() ?? '';
    final teamRemovedOrChanged =
        oldTeam.isNotEmpty && oldTeam.toLowerCase() != newTeam.toLowerCase();

    if (token != null && token.isNotEmpty) {
      try {
        String dayName(DateTime dt) {
          const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
          return days[dt.weekday - 1];
        }

        final isCourse = item.type.toLowerCase() == 'lecture';
        final isMeeting = item.type.toLowerCase() == 'meeting';
        final body = {
          'id': item.id,
          'title': item.title,
          'type': item.type,
          'agendaType': isCourse ? 'COURSE' : 'PERSONAL',
          'timeStart': item.timeStart,
          'timeEnd': item.timeEnd,
          'date': item.date.toIso8601String(),
          'courseCode': item.course ?? item.title,
          'day': dayName(item.date),
          'room': item.location ?? 'Classroom',
          'category': isCourse ? 'Kuliah' : (isMeeting ? 'Meeting' : 'External'),
          'location': item.location ?? '',
          'notes': item.notes ?? '',
          if (item.meetingUrl != null && item.meetingUrl!.isNotEmpty) 'meetingUrl': item.meetingUrl,
          if (item.teamName != null && item.teamName!.isNotEmpty) 'teamName': item.teamName,
        };

        await ApiClient.put('/api/agenda/${item.id}', body, token: token);

        if (teamRemovedOrChanged) {
          try {
            await TeamTaskRepository().deleteMeeting(
              oldTeam,
              item.id,
              syncToScheduleRepo: false,
            );
          } catch (e) {
            debugPrint('[SCHEDULE_REPO] updateSchedule remove old team error: $e');
          }
        }

        // Sinkronisasi ke PostgreSQL jika berupa rapat kelompok (delegasikan ke TeamTaskRepository)
        if (newTeam.isNotEmpty) {
          try {
            await TeamTaskRepository().updateMeeting(
              newTeam,
              item,
              syncToScheduleRepo: false,
            );
          } catch (e) {
            debugPrint('[SCHEDULE_REPO] updateSchedule delegate error: $e');
          }
        }
      } catch (e) {
        debugPrint('[SCHEDULE_REPO] updateSchedule API error: $e');
      }
    } else {
      if (teamRemovedOrChanged) {
        await TeamTaskRepository().deleteMeeting(
          oldTeam,
          item.id,
          syncToScheduleRepo: false,
        );
      }
      if (newTeam.isNotEmpty) {
        await TeamTaskRepository().updateMeeting(
          newTeam,
          item,
          syncToScheduleRepo: false,
        );
      }
    }
  }

  Future<void> deleteSchedule(String id, {String? teamName}) async {
    // 1. Optimistic delete tampilan lokal
    final current = List<ScheduleModel>.from(schedulesNotifier.value);
    final targetItem = current.where((s) => s.id == id).firstOrNull;
    final fallbackTeamItem =
        TeamTaskRepository().allMeetings.where((m) => m.id == id).firstOrNull;
    final resolvedTeam = (teamName != null && teamName.trim().isNotEmpty)
        ? teamName.trim()
        : ((targetItem?.teamName != null &&
                targetItem!.teamName!.trim().isNotEmpty)
            ? targetItem.teamName!.trim()
            : fallbackTeamItem?.teamName?.trim());
    final targetTeam =
        (resolvedTeam != null && resolvedTeam.isNotEmpty) ? resolvedTeam : null;

    current.removeWhere((s) => s.id == id);
    schedulesNotifier.value = current;
    await _persist();

    // 2. Hapus di Backend API & DB
    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        await ApiClient.delete('/api/agenda/$id', token: token);
      } catch (e) {
        debugPrint('[SCHEDULE_REPO] deleteSchedule API error: $e');
      }

      if (targetTeam != null) {
        try {
          await TeamTaskRepository().deleteMeeting(
            targetTeam,
            id,
            syncToScheduleRepo: false,
          );
        } catch (e) {
          debugPrint('[SCHEDULE_REPO] deleteMeeting delegate error: $e');
        }
      }
    } else if (targetTeam != null) {
      await TeamTaskRepository().deleteMeeting(
        targetTeam,
        id,
        syncToScheduleRepo: false,
      );
    }
  }

  void resetToDefault() {
    _isApiSynced = false;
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
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = schedulesNotifier.value.map((s) => s.toMap()).toList();
      await prefs.setString(_storageKey, json.encode(list));
    } catch (_) {}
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
