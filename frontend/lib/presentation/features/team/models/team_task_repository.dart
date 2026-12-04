import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/auth_session_cache.dart';
import '../../schedule/models/schedule_model.dart';
import '../../schedule/models/schedule_repository.dart';
import '../../task/models/task_item_model.dart';
import '../../task/models/task_repository.dart';
import 'team_milestone_model.dart';
import 'team_model.dart';
import 'team_repository.dart';
import 'team_task_model.dart';

export 'team_milestone_model.dart';

/// Centralized in-memory repository managing team tasks and milestones for team dashboards.
///
/// Follows singleton pattern with ChangeNotifier, automatically synchronizing
/// team project progress and completion with [TaskRepository].
class TeamTaskRepository with ChangeNotifier {
  static final TeamTaskRepository _instance = TeamTaskRepository._internal();
  factory TeamTaskRepository() => _instance;
  TeamTaskRepository._internal();

  static const Duration _fetchTtl = Duration(seconds: 45);

  final Map<String, List<TeamTaskModel>> _teamTasks = {};
  final Map<String, List<TeamMilestoneModel>> _teamMilestones = {};
  final Map<String, List<ScheduleModel>> _teamMeetings = {};
  final Set<String> _syncedTeamKeys = {};
  final Map<String, DateTime> _tasksFetchedAt = {};
  final Map<String, DateTime> _milestonesFetchedAt = {};
  final Map<String, DateTime> _meetingsFetchedAt = {};
  final Map<String, Future<List<TeamTaskModel>>> _inFlightTasks = {};
  final Map<String, Future<List<TeamMilestoneModel>>> _inFlightMilestones = {};
  final Map<String, Future<List<ScheduleModel>>> _inFlightMeetings = {};
  bool _initialized = false;

  final ValueNotifier<String?> permissionErrorNotifier =
      ValueNotifier<String?>(null);

  bool _isPermissionDeniedResponse(Map<String, dynamic> res) {
    final code = res['statusCode'] ?? res['code'];
    if (code == 403) return true;
    final msg = (res['message'] ?? '').toString().toLowerCase();
    return msg.contains('tidak memiliki izin') ||
        msg.contains('permission') ||
        msg.contains('forbidden');
  }

  void init() {
    if (_initialized) return;
    _teamTasks.clear();
    _teamMilestones.clear();
    _teamMeetings.clear();
    _seedDefaultFixtures();
    _initialized = true;
  }

  void _seedDefaultFixtures() {
    final now = DateTime.now();
    _teamMeetings['7X29'] = [
      ScheduleModel(
        id: 'sch_4',
        title: 'IMPAL Project Mentoring',
        type: 'External',
        course: 'IMPAL Project Mentoring',
        location: 'Discord - Group IMPAL',
        status: 'Upcoming',
        date: now.add(const Duration(days: 1)),
        timeStart: '10:00',
        timeEnd: '11:30',
        timeZone: 'WIB',
        notes: 'Discussion with lab assistant about architecture',
        repeat: false,
        teamName: 'Group IMPAL',
      ),
      ScheduleModel(
        id: 'sch_3',
        title: 'MEETING IMPAL',
        type: 'External',
        location: 'Discord - Group IMPAL',
        status: 'Ongoing',
        date: now,
        timeStart: '19:00',
        timeEnd: '20:30',
        timeZone: 'WIB',
        notes: 'Discussion on frontend and backend integration continuation for sprint 2',
        repeat: false,
        teamName: 'Group IMPAL',
      ),
    ];
    _teamTasks['7X29'] = [
      const TeamTaskModel(
        id: 'task_1',
        title: 'Create team UI page',
        priority: TaskPriority.high,
        assignedTo: 'Yoga Perkasa Didik',
        assigneeColor: Color(0xFFF3A683),
        timeRange: '09:30 - 11:30 WIB',
        dueBadge: '12h',
        isDone: false,
      ),
      const TeamTaskModel(
        id: 'task_2',
        title: 'Create home UI page',
        priority: TaskPriority.medium,
        assignedTo: 'Ahmad Sahroni, Muhammad Kafi Rijal',
        assigneeColor: Color(0xFF63CDDA),
        assigneeColors: [Color(0xFF63CDDA), Color(0xFF786FA6)],
        timeRange: '09:30 - 11:30 WIB',
        dueBadge: '18h',
        isDone: false,
      ),
      const TeamTaskModel(
        id: 'task_3',
        title: 'Create task form UI',
        priority: TaskPriority.low,
        assignedTo: 'Yoga Perkasa Didik',
        assigneeColor: Color(0xFFF3A683),
        timeRange: '09:30 - 11:30 WIB',
        dueBadge: '2d',
        isDone: false,
      ),
    ];

    _teamMilestones['7X29'] = [
      TeamMilestoneModel(
        id: 'milestone_1',
        teamCode: '7X29',
        title: 'Responsi 1 - UI & Architecture',
        description: 'Implementation of team dashboard layout and responsiveness.',
        deadline: DateTime(2026, 10, 18, 23, 59),
        formattedDeadline: 'Sat 18 Oct 2026, 23: 59 WIB',
        dueBadge: '6d',
        taskIds: const ['task_1', 'task_2'],
        dateCreated: DateTime(2026, 10, 1),
      ),
    ];
  }

  /// Resets repository to default mock fixtures (useful for unit tests).
  void resetToDefaults() {
    _initialized = false;
    _teamTasks.clear();
    _teamMilestones.clear();
    _teamMeetings.clear();
    _seedDefaultFixtures();
    _initialized = true;
    _syncWithTaskRepository('7X29');
    notifyListeners();
  }

  /// Returns unmodifiable list of meetings for given team code or name.
  List<ScheduleModel> getMeetings(String teamCode) {
    init();
    final clean = teamCode.trim();
    if (clean.isEmpty) return const [];
    if (_teamMeetings.containsKey(clean) && _teamMeetings[clean]!.isNotEmpty) {
      return List.unmodifiable(_teamMeetings[clean]!);
    }
    for (final entry in _teamMeetings.entries) {
      if (entry.key.toLowerCase() == clean.toLowerCase() && entry.value.isNotEmpty) {
        _teamMeetings[clean] = entry.value;
        return List.unmodifiable(entry.value);
      }
    }
    final cleanUpper = clean.toUpperCase();
    if (cleanUpper == '7X29' || clean.toLowerCase().contains('impal')) {
      return List.unmodifiable(_teamMeetings['7X29'] ?? const []);
    }
    return const [];
  }

  /// Returns all meetings across all registered teams.
  List<ScheduleModel> get allMeetings {
    init();
    final seenIds = <String>{};
    final list = <ScheduleModel>[];
    for (final mList in _teamMeetings.values) {
      for (final m in mList) {
        if (seenIds.add(m.id)) {
          list.add(m);
        }
      }
    }
    return List.unmodifiable(list);
  }

  /// Returns all loaded team tasks across all teams without altering initialization state.
  List<TeamTaskModel> get allTasks {
    final seenIds = <String>{};
    final list = <TeamTaskModel>[];
    for (final tList in _teamTasks.values) {
      for (final t in tList) {
        if (seenIds.add(t.id)) {
          list.add(t);
        }
      }
    }
    return List.unmodifiable(list);
  }

  /// Sinkronisasi daftar meeting dari remote PostgreSQL (/api/groups/<teamCode>/meetings)
  Future<List<ScheduleModel>> fetchMeetingsFromApi(
    String teamCode, {
    String? targetTeamName,
    bool force = false,
  }) async {
    final key = teamCode.trim();
    if (key.isEmpty) return [];
    if (!force) {
      final fetchedAt = _meetingsFetchedAt[key];
      final cached = _teamMeetings[key];
      if (fetchedAt != null &&
          cached != null &&
          DateTime.now().difference(fetchedAt) < _fetchTtl) {
        return List.unmodifiable(cached);
      }
    }
    final inFlight = _inFlightMeetings[key];
    if (inFlight != null) return inFlight;

    final future = _performFetchMeetingsFromApi(
      teamCode,
      targetTeamName: targetTeamName,
    ).whenComplete(() => _inFlightMeetings.remove(key));
    _inFlightMeetings[key] = future;
    return future;
  }

  Future<List<ScheduleModel>> _performFetchMeetingsFromApi(
    String teamCode, {
    String? targetTeamName,
  }) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return getMeetings(teamCode);
    }

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final res = await ApiClient.get(
        '/api/groups/$encodedCode/meetings',
        token: token,
      );

      if (res['status'] == 'success' && res['data'] is List) {
        final List<dynamic> raw = res['data'];
        final resolvedTeam = targetTeamName?.trim().isNotEmpty == true
            ? targetTeamName!.trim()
            : teamCode.trim();

        final fetched = <ScheduleModel>[];
        for (final item in raw) {
          if (item is! Map) continue;
          final row = Map<String, dynamic>.from(item);
          final idMeeting =
              (row['id_meeting'] ?? row['id'])?.toString() ?? '';
          if (idMeeting.isEmpty) continue;

          final title = (row['meeting_title'] ?? row['title'])?.toString() ??
              'Team Meeting';
          final desc =
              (row['description'] ?? row['notes'])?.toString() ?? '';
          final rawTime =
              (row['start_time'] ?? row['date'])?.toString() ?? '';
          final rawParsed = DateTime.tryParse(rawTime) ?? DateTime.now();
          final parsedDate = rawParsed.isUtc ? rawParsed.toLocal() : rawParsed;
          final rawLoc = (row['platform_location'] ?? row['location'])
                  ?.toString()
                  .trim() ??
              '';

          final existingCached = (_teamMeetings[teamCode.trim()] ?? [])
              .where((m) => m.id == idMeeting)
              .firstOrNull;
          final matchingSchedule = ScheduleRepository()
              .schedulesNotifier
              .value
              .where((s) => s.id == idMeeting)
              .firstOrNull;

          final isUrlLocation = rawLoc.toLowerCase().startsWith('http://') ||
              rawLoc.toLowerCase().startsWith('https://');
          final cachedNonUrlLoc = [
            existingCached?.location,
            matchingSchedule?.location,
          ]
              .whereType<String>()
              .map((l) => l.trim())
              .where((l) =>
                  l.isNotEmpty &&
                  !l.toLowerCase().startsWith('http://') &&
                  !l.toLowerCase().startsWith('https://'))
              .firstOrNull;
          final loc = (rawLoc.isNotEmpty && !isUrlLocation)
              ? rawLoc
              : (cachedNonUrlLoc ?? 'Online / Google Meet');

          final timeStart =
              '${parsedDate.hour.toString().padLeft(2, '0')}:${parsedDate.minute.toString().padLeft(2, '0')}';
          final endDt = parsedDate.add(const Duration(hours: 2));
          final fallbackTimeEnd =
              '${endDt.hour.toString().padLeft(2, '0')}:${endDt.minute.toString().padLeft(2, '0')}';
          final timeEnd = (matchingSchedule?.timeEnd.isNotEmpty == true)
              ? matchingSchedule!.timeEnd
              : ((existingCached?.timeEnd.isNotEmpty == true)
                  ? existingCached!.timeEnd
                  : fallbackTimeEnd);

          final rawMeetingUrl =
              (row['meetingUrl'] ?? row['meeting_url'] ?? '').toString().trim();
          final resolvedMeetingUrl = rawMeetingUrl.isNotEmpty
              ? rawMeetingUrl
              : (isUrlLocation ? rawLoc : null);
          final serverHasAlert = row.containsKey('isAlertEnabled') ||
              row.containsKey('is_alert_enabled');
          final resolvedAlert = serverHasAlert
              ? ScheduleModel.parseAlertFlag(
                  row['isAlertEnabled'] ?? row['is_alert_enabled'],
                )
              : (existingCached != null
                  ? existingCached.isAlertEnabled
                  : !ScheduleRepository().isLocallyMuted(idMeeting));

          fetched.add(
            ScheduleModel(
              id: idMeeting,
              title: title,
              type: 'Meeting',
              status: ScheduleModel.calculateStatus(
                date: parsedDate,
                timeStart: timeStart,
                timeEnd: timeEnd,
              ),
              teamName: resolvedTeam,
              location: loc,
              meetingUrl: resolvedMeetingUrl,
              notes: desc,
              date: parsedDate,
              timeStart: timeStart,
              timeEnd: timeEnd,
              timeZone: 'WIB',
              repeat: false,
              isAlertEnabled: resolvedAlert,
            ),
          );
        }

        _meetingsFetchedAt[teamCode.trim()] = DateTime.now();
        _teamMeetings[teamCode.trim()] = fetched;
        if (targetTeamName != null &&
            targetTeamName.trim().isNotEmpty &&
            targetTeamName.trim() != teamCode.trim()) {
          _teamMeetings[targetTeamName.trim()] = fetched;
        }
        notifyListeners();
        ScheduleRepository().requestCarouselFocus();
        return fetched;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] fetchMeetingsFromApi error: $e');
      }
    }
    return getMeetings(teamCode);
  }

  /// Tambah meeting baru ke repository kelompok dan simpan ke database remote PostgreSQL
  Future<void> addMeeting(String teamCode, ScheduleModel meeting) async {
    init();
    final cleanCode = teamCode.trim();
    final list = List<ScheduleModel>.from(_teamMeetings[cleanCode] ?? []);
    final idx = list.indexWhere((m) => m.id == meeting.id);
    if (idx != -1) {
      list[idx] = meeting;
    } else {
      list.insert(0, meeting);
    }
    _teamMeetings[cleanCode] = list;
    if (meeting.teamName != null &&
        meeting.teamName!.trim().isNotEmpty &&
        meeting.teamName!.trim() != cleanCode) {
      _teamMeetings[meeting.teamName!.trim()] = list;
    }
    notifyListeners();

    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        final encodedCode = Uri.encodeComponent(cleanCode);
        final startDt = meeting.startDateTime ?? meeting.date;
        final body = {
          'id': meeting.id,
          'id_meeting': meeting.id,
          'meeting_title': meeting.title,
          'description': meeting.notes ?? '',
          'start_time': startDt.toIso8601String(),
          'platform_location': meeting.location?.trim().isNotEmpty == true
              ? meeting.location!.trim()
              : 'Online / Google Meet',
          'meeting_url': meeting.meetingUrl ?? '',
          'meetingUrl': meeting.meetingUrl ?? '',
          'is_alert_enabled': meeting.isAlertEnabled,
          'isAlertEnabled': meeting.isAlertEnabled,
        };
        await ApiClient.post(
          '/api/groups/$encodedCode/meetings',
          body,
          token: token,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_TASK_REPO] addMeeting API error: $e');
        }
      }
    }
  }

  /// Update meeting kelompok dan sinkronisasi ke PostgreSQL
  Future<void> updateMeeting(String teamCode, ScheduleModel meeting) async {
    init();
    final cleanCode = teamCode.trim();
    final teams = TeamRepository().teams;
    final matchedTeam = teams.where((t) {
      final lower = cleanCode.toLowerCase();
      final nameLower = (meeting.teamName ?? '').trim().toLowerCase();
      return t.id == cleanCode ||
          (t.inviteCode != null && t.inviteCode == cleanCode) ||
          t.name.trim().toLowerCase() == lower ||
          (nameLower.isNotEmpty && t.name.trim().toLowerCase() == nameLower);
    }).firstOrNull;

    final candidateKeys = <String>{
      if (cleanCode.isNotEmpty) cleanCode,
      if (meeting.teamName != null && meeting.teamName!.trim().isNotEmpty)
        meeting.teamName!.trim(),
      if (matchedTeam != null) matchedTeam.id,
      if (matchedTeam?.inviteCode != null &&
          matchedTeam!.inviteCode!.trim().isNotEmpty)
        matchedTeam.inviteCode!.trim(),
      if (matchedTeam != null && matchedTeam.name.trim().isNotEmpty)
        matchedTeam.name.trim(),
    };

    // Update matching team caches and remove from non-matching team caches.
    var updatedAny = false;
    for (final entry in _teamMeetings.entries.toList()) {
      final list = List<ScheduleModel>.from(entry.value);
      final idx = list.indexWhere((m) => m.id == meeting.id);
      if (candidateKeys.contains(entry.key)) {
        if (idx != -1) {
          list[idx] = meeting;
        } else {
          list.insert(0, meeting);
        }
        _teamMeetings[entry.key] = list;
        updatedAny = true;
      } else if (idx != -1) {
        list.removeAt(idx);
        _teamMeetings[entry.key] = list;
      }
    }
    if (!updatedAny) {
      final targetKey = matchedTeam?.id ?? cleanCode;
      if (targetKey.isNotEmpty) {
        _teamMeetings[targetKey] = [meeting];
      }
    }
    notifyListeners();

    await ScheduleRepository().syncScheduleLocally(meeting);

    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        final targetGroupId = matchedTeam?.id ?? cleanCode;
        final encodedCode = Uri.encodeComponent(targetGroupId);
        final startDt = meeting.startDateTime ?? meeting.date;
        final body = {
          'id_meeting': meeting.id,
          'meeting_title': meeting.title,
          'description': meeting.notes ?? '',
          'start_time': startDt.toIso8601String(),
          'platform_location': meeting.location?.trim().isNotEmpty == true
              ? meeting.location!.trim()
              : 'Online / Google Meet',
          'meeting_url': meeting.meetingUrl ?? '',
          'meetingUrl': meeting.meetingUrl ?? '',
          'is_alert_enabled': meeting.isAlertEnabled,
          'isAlertEnabled': meeting.isAlertEnabled,
        };
        await ApiClient.put(
          '/api/groups/$encodedCode/meetings/${Uri.encodeComponent(meeting.id)}',
          body,
          token: token,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_TASK_REPO] updateMeeting API error: $e');
        }
      }
    }
  }

  /// Hapus meeting kelompok dan sinkronisasi ke PostgreSQL
  Future<void> deleteMeeting(String teamCode, String idMeeting) async {
    init();
    final cleanCode = teamCode.trim();
    final list = List<ScheduleModel>.from(_teamMeetings[cleanCode] ?? []);
    list.removeWhere((m) => m.id == idMeeting);
    _teamMeetings[cleanCode] = list;
    notifyListeners();

    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      try {
        final encodedCode = Uri.encodeComponent(cleanCode);
        await ApiClient.delete(
          '/api/groups/$encodedCode/meetings/${Uri.encodeComponent(idMeeting)}',
          token: token,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_TASK_REPO] deleteMeeting API error: $e');
        }
      }
    }
  }

  /// Returns unmodifiable list of tasks for given team code.
  List<TeamTaskModel> getTasks(String teamCode) {
    init();
    return List.unmodifiable(_teamTasks[teamCode] ?? []);
  }

  Future<String?> _getToken() async {
    try {
      return await AuthSessionCache.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Resolves the active user's ID from AuthSessionCache or JWT payload.
  Future<String?> resolveCurrentUserId() async {
    try {
      final cachedId = (await AuthSessionCache.instance.getUserId()).trim();
      if (cachedId.isNotEmpty) return cachedId;

      final token = await AuthSessionCache.instance.getToken();
      if (token == null || token.trim().isEmpty) return null;
      final parts = token.split('.');
      if (parts.length < 2) return null;

      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is Map) {
        final rawId = payload['id_user'] ??
            payload['id'] ??
            payload['userId'] ??
            payload['sub'];
        final idStr = rawId?.toString().trim();
        if (idStr != null && idStr.isNotEmpty) return idStr;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Fetches tasks from backend for all joined teams so Home/Task views stay synced.
  Future<void> fetchTasksForTeams(List<TeamModel> teams) async {
    init();
    final token = await _getToken();
    if (token == null || token.isEmpty || teams.isEmpty) return;

    final seenKeys = <String>{};
    final keysToFetch = <String>[];
    for (final team in teams) {
      final key = team.id.trim().isNotEmpty
          ? team.id.trim()
          : (team.inviteCode?.trim() ?? '');
      if (key.isEmpty || !seenKeys.add(key)) continue;
      keysToFetch.add(key);
    }
    if (keysToFetch.isEmpty) return;

    final has7x29 = teams.any(
      (t) => t.id == '7X29' || (t.inviteCode?.trim().toUpperCase() == '7X29'),
    );
    if (!has7x29 && _teamTasks.containsKey('7X29')) {
      _teamTasks.remove('7X29');
    }

    await Future.wait(keysToFetch.map(fetchTasksFromApi));
  }

  /// Synchronizes tasks from backend only for joined teams not yet fetched
  /// (or all joined teams when [force] is true).
  Future<void> syncTeamsTasksIfNeeded(
    List<TeamModel> teams, {
    bool force = false,
  }) async {
    init();
    final pendingTeams = <TeamModel>[];
    for (final team in teams) {
      final key = team.id.trim().isNotEmpty
          ? team.id.trim()
          : (team.inviteCode?.trim() ?? '');
      if (key.isEmpty) continue;
      if (force || _syncedTeamKeys.add(key)) {
        pendingTeams.add(team);
      }
    }
    if (pendingTeams.isEmpty) return;
    await fetchTasksForTeams(pendingTeams);
  }

  Future<void> _saveMilestonesToLocal(String teamCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _teamMilestones[teamCode] ?? [];
      final encoded = jsonEncode(list.map((m) => m.toMap()).toList());
      await prefs.setString('offline_milestones_$teamCode', encoded);
      for (final m in list) {
        if (m.teamCode.isNotEmpty && m.teamCode != teamCode) {
          await prefs.setString('offline_milestones_${m.teamCode}', encoded);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _saveMilestonesToLocal error: $e');
      }
    }
  }

  Future<void> _loadMilestonesFromLocal(String teamCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? raw = prefs.getString('offline_milestones_$teamCode');
      if (raw == null || raw.isEmpty) {
        // Fallback: search any offline_milestones_* keys in prefs
        final allKeys = prefs.getKeys().where((k) => k.startsWith('offline_milestones_'));
        for (final k in allKeys) {
          final val = prefs.getString(k);
          if (val != null && val.contains(teamCode)) {
            raw = val;
            break;
          }
        }
      }
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw);
        final list = decoded
            .map((item) => TeamMilestoneModel.fromMap(item as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          _teamMilestones[teamCode] = list;
          for (final m in list) {
            if (m.teamCode.isNotEmpty && m.teamCode != teamCode) {
              _teamMilestones[m.teamCode] = list;
            }
          }
          notifyListeners();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _loadMilestonesFromLocal error: $e');
      }
    }
  }

  /// Sinkronisasi daftar task dari Backend API (GET /api/groups/<teamCode>/tasks).
  /// Offline-first: data lama tetap tampil jika request gagal.
  Future<List<TeamTaskModel>> fetchTasksFromApi(
    String teamCode, {
    bool force = false,
  }) async {
    init();
    final key = teamCode.trim();
    if (key.isEmpty) return [];
    if (!force) {
      final fetchedAt = _tasksFetchedAt[key];
      final cached = _teamTasks[teamCode] ?? _teamTasks[key];
      if (fetchedAt != null &&
          cached != null &&
          DateTime.now().difference(fetchedAt) < _fetchTtl) {
        return List.unmodifiable(cached);
      }
    }
    final inFlight = _inFlightTasks[key];
    if (inFlight != null) return inFlight;

    final future = _performFetchTasksFromApi(teamCode)
        .whenComplete(() => _inFlightTasks.remove(key));
    _inFlightTasks[key] = future;
    return future;
  }

  Future<List<TeamTaskModel>> _performFetchTasksFromApi(String teamCode) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return List.unmodifiable(_teamTasks[teamCode] ?? []);
    }

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final res = await ApiClient.get('/api/groups/$encodedCode/tasks', token: token);
      if (res['status'] == 'success' && res['data'] is List) {
        final List<dynamic> raw = res['data'];
        final fetched = <TeamTaskModel>[];
        final milestoneTaskMap = <String, List<String>>{};
        for (final item in raw) {
          if (item is! Map) continue;
          final row = Map<String, dynamic>.from(item);
          final task = TeamTaskModel.fromMap(row);
          if (task.id.isNotEmpty && task.title.isNotEmpty) {
            fetched.add(task);
            final mid = row['id_milestone']?.toString().trim();
            if (mid != null && mid.isNotEmpty) {
              milestoneTaskMap.putIfAbsent(mid, () => []).add(task.id);
            }
          }
        }

        _tasksFetchedAt[teamCode.trim()] = DateTime.now();
        _teamTasks[teamCode] = fetched;
        final existingMilestones = _teamMilestones[teamCode];
        if (existingMilestones != null && milestoneTaskMap.isNotEmpty) {
          bool milestoneChanged = false;
          for (int i = 0; i < existingMilestones.length; i++) {
            final m = existingMilestones[i];
            final linkedIds = milestoneTaskMap[m.id];
            if (linkedIds != null && linkedIds.isNotEmpty) {
              final mergedIds = {...m.taskIds, ...linkedIds}.toList();
              if (mergedIds.length != m.taskIds.length) {
                existingMilestones[i] = m.copyWith(taskIds: mergedIds);
                milestoneChanged = true;
              }
            }
          }
          if (milestoneChanged) {
            await _saveMilestonesToLocal(teamCode);
          }
        }
        notifyListeners();
        ScheduleRepository().requestCarouselFocus();
        return fetched;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] fetchTasksFromApi error (offline fallback active): $e');
      }
    }

    return List.unmodifiable(_teamTasks[teamCode] ?? []);
  }

  /// Sinkronisasi daftar milestone dari Backend API (GET /api/groups/<teamCode>/milestones)
  /// dengan Fallback ke Local Storage (Offline-First).
  Future<List<TeamMilestoneModel>> fetchMilestonesFromApi(
    String teamCode, {
    bool force = false,
  }) async {
    init();
    final key = teamCode.trim();
    if (key.isEmpty) return [];
    if (!force) {
      final fetchedAt = _milestonesFetchedAt[key];
      final cached = _teamMilestones[teamCode] ?? _teamMilestones[key];
      if (fetchedAt != null &&
          cached != null &&
          DateTime.now().difference(fetchedAt) < _fetchTtl) {
        return List.unmodifiable(cached);
      }
    }
    final inFlight = _inFlightMilestones[key];
    if (inFlight != null) return inFlight;

    final future = _performFetchMilestonesFromApi(teamCode)
        .whenComplete(() => _inFlightMilestones.remove(key));
    _inFlightMilestones[key] = future;
    return future;
  }

  Future<List<TeamMilestoneModel>> _performFetchMilestonesFromApi(
    String teamCode,
  ) async {
    // 1. Baca dari cache lokal dulu (0ms - Offline First)
    await _loadMilestonesFromLocal(teamCode);

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return getMilestones(teamCode);
    }

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final res = await ApiClient.get('/api/groups/$encodedCode/milestones', token: token);
      if (res['status'] == 'success' && res['data'] is List) {
        final List<dynamic> raw = res['data'];
        final fetched = raw
            .map((item) => TeamMilestoneModel.fromMap(item as Map<String, dynamic>))
            .toList();

        _milestonesFetchedAt[teamCode.trim()] = DateTime.now();
        _teamMilestones[teamCode] = fetched;
        for (final m in fetched) {
          if (m.teamCode.isNotEmpty && m.teamCode != teamCode) {
            _teamMilestones[m.teamCode] = fetched;
          }
        }
        await _saveMilestonesToLocal(teamCode);
        notifyListeners();
        ScheduleRepository().requestCarouselFocus();
        return fetched;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] fetchMilestonesFromApi error (offline fallback active): $e');
      }
    }

    return getMilestones(teamCode);
  }

  /// Returns unmodifiable list of milestones for given team code.
  List<TeamMilestoneModel> getMilestones(String teamCode) {
    init();
    if (teamCode.trim().isEmpty) return [];
    if (_teamMilestones.containsKey(teamCode) && _teamMilestones[teamCode]!.isNotEmpty) {
      return List.unmodifiable(_teamMilestones[teamCode]!);
    }
    // Cek apakah ada milestone di memori yang memiliki m.teamCode sama
    for (final entry in _teamMilestones.entries) {
      if (entry.value.any((m) => m.teamCode == teamCode)) {
        _teamMilestones[teamCode] = entry.value;
        return List.unmodifiable(entry.value);
      }
    }
    _loadMilestonesFromLocal(teamCode);
    return List.unmodifiable(_teamMilestones[teamCode] ?? []);
  }

  /// Returns tasks belonging to a specific milestone.
  List<TeamTaskModel> getTasksForMilestone(String teamCode, String milestoneId) {
    init();
    final milestones = _teamMilestones[teamCode] ?? [];
    final milestone = milestones.where((m) => m.id == milestoneId).firstOrNull;
    if (milestone == null) return [];
    final allTasks = getTasks(teamCode);
    return milestone.getMemberTasks(allTasks);
  }

  /// Returns tasks that are not assigned to any milestone in this team.
  List<TeamTaskModel> getUncategorizedTasks(String teamCode) {
    init();
    final allTasks = getTasks(teamCode);
    final milestones = _teamMilestones[teamCode] ?? [];
    final assignedTaskIds = <String>{};
    for (final m in milestones) {
      assignedTaskIds.addAll(m.taskIds);
    }
    return allTasks.where((t) => !assignedTaskIds.contains(t.id)).toList();
  }

  /// Adds a new milestone.
  void addMilestone(String teamCode, TeamMilestoneModel milestone) {
    init();
    final list = _teamMilestones.putIfAbsent(teamCode, () => []);
    list.removeWhere((m) => m.id == milestone.id);
    list.insert(0, milestone);
    _saveMilestonesToLocal(teamCode);
    if (milestone.teamCode.isNotEmpty && milestone.teamCode != teamCode) {
      final altList = _teamMilestones.putIfAbsent(milestone.teamCode, () => []);
      altList.removeWhere((m) => m.id == milestone.id);
      altList.insert(0, milestone);
      _saveMilestonesToLocal(milestone.teamCode);
    }
    notifyListeners();

    _pushCreateMilestone(teamCode, milestone);
  }

  Future<void> _pushCreateMilestone(String teamCode, TeamMilestoneModel milestone) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      await ApiClient.post(
        '/api/groups/$encodedCode/milestones',
        {
          'id': milestone.id,
          'id_milestone': milestone.id,
          'title': milestone.title,
          'description': milestone.description ?? '',
          'deadline': milestone.deadline.toIso8601String(),
          'task_ids': milestone.taskIds,
        },
        token: token,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushCreateMilestone error: $e');
      }
    }
  }

  /// Updates an existing milestone.
  void updateMilestone(String teamCode, TeamMilestoneModel updated) {
    init();
    void updateIn(String key) {
      final list = _teamMilestones[key];
      if (list != null) {
        final index = list.indexWhere((m) => m.id == updated.id);
        if (index != -1) {
          list[index] = updated;
          _saveMilestonesToLocal(key);
        }
      }
    }
    updateIn(teamCode);
    if (updated.teamCode.isNotEmpty && updated.teamCode != teamCode) {
      updateIn(updated.teamCode);
    }
    notifyListeners();

    _pushUpdateMilestone(teamCode, updated);
  }

  Future<void> _pushUpdateMilestone(String teamCode, TeamMilestoneModel milestone) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(milestone.id.trim());
      await ApiClient.put(
        '/api/groups/$encodedCode/milestones/$encodedId',
        {
          'title': milestone.title,
          'description': milestone.description ?? '',
          'deadline': milestone.deadline.toIso8601String(),
          'task_ids': milestone.taskIds,
        },
        token: token,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushUpdateMilestone error: $e');
      }
    }
  }

  /// Finds which milestone contains this task id, if any.
  TeamMilestoneModel? getMilestoneForTask(String teamCode, String taskId) {
    init();
    final list = _teamMilestones[teamCode] ?? [];
    return list.where((m) => m.taskIds.contains(taskId)).firstOrNull;
  }

  /// Sets or clears the milestone association for a task.
  void setTaskMilestone({
    required String teamCode,
    required String taskId,
    String? milestoneId,
  }) {
    init();
    final list = _teamMilestones[teamCode];
    if (list != null) {
      bool changed = false;
      for (int i = 0; i < list.length; i++) {
        final m = list[i];
        final contains = m.taskIds.contains(taskId);
        if (m.id == milestoneId && !contains) {
          final updatedIds = List<String>.from(m.taskIds)..add(taskId);
          list[i] = m.copyWith(taskIds: updatedIds);
          changed = true;
        } else if (m.id != milestoneId && contains) {
          final updatedIds = List<String>.from(m.taskIds)..remove(taskId);
          list[i] = m.copyWith(taskIds: updatedIds);
          changed = true;
        }
      }
      if (changed) {
        _saveMilestonesToLocal(teamCode);
        notifyListeners();
        _pushSetTaskMilestone(teamCode, taskId, milestoneId);
      }
    }
  }

  /// Deletes a milestone without deleting its member tasks.
  void deleteMilestone(String teamCode, String milestoneId) {
    init();
    final list = _teamMilestones[teamCode];
    if (list != null) {
      list.removeWhere((m) => m.id == milestoneId);
      _saveMilestonesToLocal(teamCode);
    }
    for (final entry in _teamMilestones.entries) {
      if (entry.key != teamCode) {
        entry.value.removeWhere((m) => m.id == milestoneId);
        _saveMilestonesToLocal(entry.key);
      }
    }
    notifyListeners();

    _pushDeleteMilestone(teamCode, milestoneId);
  }

  /// Membersihkan data memori saat logout tanpa menghapus cache lokal offline.
  void clear() {
    _teamTasks.clear();
    _teamMilestones.clear();
    _teamMeetings.clear();
    _syncedTeamKeys.clear();
    _tasksFetchedAt.clear();
    _milestonesFetchedAt.clear();
    _meetingsFetchedAt.clear();
    _inFlightTasks.clear();
    _inFlightMilestones.clear();
    _inFlightMeetings.clear();
    notifyListeners();
  }

  Future<void> _pushDeleteMilestone(String teamCode, String milestoneId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(milestoneId.trim());
      await ApiClient.delete(
        '/api/groups/$encodedCode/milestones/$encodedId',
        token: token,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushDeleteMilestone error: $e');
      }
    }
  }

  /// Checks if all team tasks under given team code are finished.
  bool areAllTasksCompleted(String teamCode) {
    init();
    final tasks = _teamTasks[teamCode];
    if (tasks == null || tasks.isEmpty) return false;
    return tasks.every((t) => t.isDone);
  }

  /// Calculates percentage of completed tasks (0 - 100).
  int getCompletionPercentage(String teamCode) {
    init();
    final tasks = _teamTasks[teamCode];
    if (tasks == null || tasks.isEmpty) return 0;
    final done = tasks.where((t) => t.isDone).length;
    return ((done / tasks.length) * 100).round();
  }

  /// Toggles completion of a specific team task and automatically syncs project status.
  void toggleTaskCompletion({
    required String teamCode,
    required String taskId,
  }) {
    init();
    String targetKey = teamCode;
    List<TeamTaskModel>? list = _teamTasks[teamCode];
    int index = list?.indexWhere((t) => t.id == taskId) ?? -1;

    if (index == -1) {
      for (final entry in _teamTasks.entries) {
        final foundIdx = entry.value.indexWhere((t) => t.id == taskId);
        if (foundIdx != -1) {
          targetKey = entry.key;
          list = entry.value;
          index = foundIdx;
          break;
        }
      }
    }

    if (list != null && index != -1) {
      list[index] = list[index].copyWith(isDone: !list[index].isDone);
      _syncWithTaskRepository(targetKey);
      notifyListeners();
      _pushToggleTask(targetKey, taskId);
    }
  }

  /// Convenience alias for [toggleTaskCompletion].
  void toggleTaskDone(String teamCode, String taskId) {
    toggleTaskCompletion(teamCode: teamCode, taskId: taskId);
  }

  /// Adds a new team task. Idempotent: skips insertion if a task with the same id already exists.
  void addTask(String teamCode, TeamTaskModel task, {String? milestoneId}) {
    init();
    final list = _teamTasks.putIfAbsent(teamCode, () => []);
    if (list.any((t) => t.id == task.id)) return; // idempotent guard
    list.insert(0, task);
    _syncWithTaskRepository(teamCode);
    notifyListeners();
    _pushCreateTask(teamCode, task, milestoneId: milestoneId);
  }

  Future<void> _pushCreateTask(String teamCode, TeamTaskModel task, {String? milestoneId}) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final res = await ApiClient.post(
        '/api/groups/$encodedCode/tasks',
        {
          ...task.toApiMap(),
          'title': task.title,
          if (task.assignedMemberId != null && task.assignedMemberId!.isNotEmpty)
            'id_assigned_to': task.assignedMemberId,
          if (task.assignedTo.isNotEmpty)
            'assigned_to': task.assignedTo,
          if (milestoneId != null && milestoneId.isNotEmpty) 'id_milestone': milestoneId,
        },
        token: token,
      );
      if (res['status'] != 'success' && _isPermissionDeniedResponse(res)) {
        final list = _teamTasks[teamCode];
        list?.removeWhere((t) => t.id == task.id);
        _syncWithTaskRepository(teamCode);
        notifyListeners();
        TeamRepository().fetchGroupMembers(teamCode);
        permissionErrorNotifier.value =
            'You do not have permission to create or assign team tasks.';
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushCreateTask error: $e');
      }
    }
  }

  Future<void> _pushUpdateTask(
    String teamCode,
    TeamTaskModel task, {
    TeamTaskModel? previousTask,
  }) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(task.id.trim());
      final currentMilestone = getMilestoneForTask(teamCode, task.id);
      final res = await ApiClient.put(
        '/api/groups/$encodedCode/tasks/$encodedId',
        {
          ...task.toApiMap(),
          'title': task.title,
          if (task.assignedMemberId != null && task.assignedMemberId!.isNotEmpty)
            'id_assigned_to': task.assignedMemberId,
          if (task.assignedTo.isNotEmpty)
            'assigned_to': task.assignedTo,
          if (currentMilestone != null) 'id_milestone': currentMilestone.id,
        },
        token: token,
      );
      if (res['status'] != 'success' && _isPermissionDeniedResponse(res)) {
        if (previousTask != null) {
          final list = _teamTasks[teamCode];
          if (list != null) {
            final idx = list.indexWhere((t) => t.id == task.id);
            if (idx != -1) {
              list[idx] = previousTask;
              _syncWithTaskRepository(teamCode);
              notifyListeners();
            }
          }
        }
        TeamRepository().fetchGroupMembers(teamCode);
        permissionErrorNotifier.value =
            'You do not have permission to edit team tasks.';
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushUpdateTask error: $e');
      }
    }
  }

  Future<void> _pushDeleteTask(String teamCode, String taskId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(taskId.trim());
      await ApiClient.delete(
        '/api/groups/$encodedCode/tasks/$encodedId',
        token: token,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushDeleteTask error: $e');
      }
    }
  }

  Future<void> _pushToggleTask(String teamCode, String taskId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(taskId.trim());
      final list = _teamTasks[teamCode];
      final task = list?.where((t) => t.id == taskId).firstOrNull;
      if (task != null) {
        await ApiClient.put(
          '/api/groups/$encodedCode/tasks/$encodedId',
          {
            'is_completed': task.isDone ? 1 : 0,
          },
          token: token,
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushToggleTask error: $e');
      }
    }
  }

  Future<void> _pushSetTaskMilestone(String teamCode, String taskId, String? milestoneId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    try {
      final encodedCode = Uri.encodeComponent(teamCode.trim());
      final encodedId = Uri.encodeComponent(taskId.trim());
      await ApiClient.put(
        '/api/groups/$encodedCode/tasks/$encodedId',
        {
          'id_milestone': milestoneId ?? '',
        },
        token: token,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_TASK_REPO] _pushSetTaskMilestone error: $e');
      }
    }
  }

  /// Updates an existing team task.
  void updateTask(String teamCode, TeamTaskModel updatedTask) {
    init();
    var targetKey = teamCode;
    TeamTaskModel? previousTask;
    var updatedAny = false;

    for (final entry in _teamTasks.entries) {
      final foundIdx = entry.value.indexWhere((t) => t.id == updatedTask.id);
      if (foundIdx != -1) {
        if (!updatedAny) {
          targetKey = entry.key;
          previousTask = entry.value[foundIdx];
        }
        entry.value[foundIdx] = updatedTask;
        updatedAny = true;
      }
    }

    if (updatedAny) {
      _syncWithTaskRepository(targetKey);
      notifyListeners();
      _pushUpdateTask(targetKey, updatedTask, previousTask: previousTask);
    }
  }

  /// Deletes a team task.
  void deleteTask(String teamCode, String taskId) {
    init();
    final list = _teamTasks[teamCode];
    if (list != null) {
      list.removeWhere((t) => t.id == taskId);
      _syncWithTaskRepository(teamCode);
      notifyListeners();
      _pushDeleteTask(teamCode, taskId);
    }
  }

  static final RegExp _userIdPrefixRegex = RegExp(r'^(member_|usr_|user_)');
  static final RegExp _nameTokenSplitRegex = RegExp(r'[\s,]+');

  String _normalizeUserId(String? raw) {
    if (raw == null) return '';
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return '';
    return trimmed.replaceFirst(_userIdPrefixRegex, '');
  }

  /// Returns true when [task] is assigned to [userName] or [userId].
  bool isTaskAssignedToUser(
    TeamTaskModel task,
    String userName, {
    String? userId,
  }) {
    final cleanTaskId = _normalizeUserId(task.assignedMemberId);
    final cleanUserId = _normalizeUserId(userId);
    if (cleanUserId.isNotEmpty &&
        cleanTaskId.isNotEmpty &&
        cleanTaskId == cleanUserId) {
      return true;
    }

    final userLower = userName.toLowerCase().trim();
    final assignedLower = task.assignedTo.toLowerCase().trim();
    if (userLower.isEmpty ||
        assignedLower.isEmpty ||
        assignedLower == 'unassigned' ||
        assignedLower == '-') {
      return false;
    }
    if (assignedLower.contains(userLower) || userLower.contains(assignedLower)) {
      return true;
    }
    if (userLower == 'jarvis' &&
        (assignedLower.contains('yoga') || assignedLower.contains('jarvis'))) {
      return true;
    }
    final parts = userLower.split(_nameTokenSplitRegex).where((s) => s.length >= 3);
    for (final p in parts) {
      if (assignedLower.contains(p)) return true;
    }
    final assignedParts = assignedLower.split(_nameTokenSplitRegex).where((s) => s.length >= 3);
    for (final ap in assignedParts) {
      if (userLower.contains(ap)) return true;
    }
    return false;
  }

  ({String teamName, String courseLabel}) _resolveTeamMeta(
    String teamKey,
    List<TeamModel>? teams,
  ) {
    final cleanKey = teamKey.trim();
    final lowerKey = cleanKey.toLowerCase();
    if (teams != null && teams.isNotEmpty) {
      final matched = teams
          .where(
            (t) =>
                t.id.trim().toLowerCase() == lowerKey ||
                (t.inviteCode != null &&
                    t.inviteCode!.trim().toLowerCase() == lowerKey) ||
                t.name.trim().toLowerCase() == lowerKey,
          )
          .firstOrNull;
      if (matched != null) {
        final code = matched.inviteCode?.trim();
        final course = (code != null && code.isNotEmpty)
            ? '${matched.name} • $code'
            : matched.name;
        return (teamName: matched.name, courseLabel: course);
      }
    }
    if (cleanKey.isEmpty || cleanKey.toUpperCase() == '7X29') {
      return (teamName: 'Kelompok IMPAL', courseLabel: 'Kelompok IMPAL • 7X29');
    }
    return (teamName: cleanKey, courseLabel: cleanKey);
  }

  /// Converts team tasks assigned to [userName] / [userId] into [TaskItemModel]
  /// items not already duplicated by title in [existingRepoTasks].
  /// Scans all loaded teams unless [teamCode] is explicitly specified.
  List<TaskItemModel> getAssignedTaskItemsForUser(
    String userName,
    List<TaskItemModel> existingRepoTasks, {
    String? teamCode,
    String? userId,
    List<TeamModel>? teams,
  }) {
    init();
    final seenIds = <String>{
      for (final r in existingRepoTasks)
        if (r.id.isNotEmpty) r.id.replaceFirst('team_task_', ''),
    };
    final result = <TaskItemModel>[];

    final entries = teamCode != null
        ? [MapEntry(teamCode, getTasks(teamCode))]
        : _teamTasks.entries;

    for (final entry in entries) {
      final meta = _resolveTeamMeta(entry.key, teams);
      for (final task in entry.value) {
        if (task.id.isNotEmpty && !seenIds.add(task.id)) continue;
        if (!isTaskAssignedToUser(task, userName, userId: userId)) continue;
        result.add(
          _convertTeamTaskToTaskItem(
            task,
            teamName: meta.teamName,
            courseLabel: meta.courseLabel,
          ),
        );
      }
    }
    return result;
  }

  /// Single source of truth merging personal/college tasks from [TaskRepository]
  /// with all assigned team tasks across [teams], deduplicated and sorted by
  /// [TaskItemModel.compareTaskDeadlines] so Home, Mobile Task, and Desktop Task
  /// show consistent items and order.
  List<TaskItemModel> mergeVisibleTasksForUser({
    required String userName,
    String? userId,
    List<TaskItemModel>? baseTasks,
    List<TeamModel>? teams,
  }) {
    final source = baseTasks ?? TaskRepository().tasks;
    final seenRepoIds = <String>{};
    final repoTasks = <TaskItemModel>[];
    for (final t in source) {
      if (t.isTeamTask && !t.isAssignedToUser) continue;
      if (t.id.isNotEmpty && !seenRepoIds.add(t.id)) continue;
      repoTasks.add(t);
    }
    final teamTasks = getAssignedTaskItemsForUser(
      userName,
      repoTasks,
      userId: userId,
      teams: teams ?? TeamRepository().teams,
    );
    final merged = [...repoTasks, ...teamTasks];
    merged.sort(TaskItemModel.compareTaskDeadlines);
    return merged;
  }

  TaskItemModel _convertTeamTaskToTaskItem(
    TeamTaskModel task, {
    String teamName = 'Kelompok IMPAL',
    String courseLabel = 'Kelompok IMPAL • 7X29',
  }) {
    final priorityLevel = task.priority == TaskPriority.high
        ? TaskPriorityLevel.high
        : (task.priority == TaskPriority.medium
            ? TaskPriorityLevel.medium
            : TaskPriorityLevel.low);

    final mergedTags = <TaskTagModel>[
      const TaskTagModel(
        label: 'Team',
        backgroundColor: Color(0xFF786FA6),
        textColor: Color(0xFF4A3C8C),
      ),
      for (final tag in task.tags)
        if (tag.label.trim().toLowerCase() != 'team') tag,
    ];

    final formattedDeadline = task.deadline != null
        ? TaskItemModel.formatDeadlineDateTime(task.deadline!)
        : 'Sun 18 Oct 2026, ${task.timeRange}';

    return TaskItemModel(
      id: 'team_task_${task.id}',
      title: task.title,
      teamName: teamName,
      priority: priorityLevel,
      durationBadge: task.effectiveDueBadge,
      durationBadgeColor: task.isUrgent
          ? const Color(0xFFFF7D65)
          : const Color(0xFF5B93FF),
      durationTextColor: Colors.white,
      subtitle: task.assignedTo,
      deadlineDate: task.deadline ?? DateTime(2026, 10, 18, 23, 59),
      formattedDeadline: formattedDeadline,
      memberAvatars: task.colors,
      tags: mergedTags,
      groupMembers: [task.assignedTo],
      course: courseLabel,
      notes: task.description ?? '',
      isCompleted: task.isDone,
      isAssignedToUser: true,
      isCollegeTask: true,
      isAutomaticWeight: task.isFuzzyAuto,
      rubricComponentId: task.rubricComponentId,
      rubricComponentName: task.rubricComponentName,
      gradeWeightPercent: task.gradeWeightPercent,
      isAlertEnabled: task.isAlertEnabled,
    );
  }

  /// Private helper to automatically synchronize group task state in TaskRepository.
  void _syncWithTaskRepository(String teamCode) {
    final allDone = areAllTasksCompleted(teamCode);
    final percentage = getCompletionPercentage(teamCode);
    TaskRepository().syncTeamProjectStatus(
      isCompleted: allDone,
      progressPercent: percentage,
    );
  }
}

