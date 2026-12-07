import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/auth_session_cache.dart';
import '../../smart_system/models/course_rubric_repository.dart';
import 'team_member_model.dart';
import 'team_model.dart';
import 'team_task_repository.dart';

/// Centralized repository for managing teams in the application.
class TeamRepository {
  static final TeamRepository _instance = TeamRepository._internal();
  factory TeamRepository() => _instance;

  TeamRepository._internal() {
    _teams = [];
  }

  static const List<TeamModel> _defaultTeams = [
    TeamModel(
      id: '1',
      name: 'IMPAL Team',
      memberColors: [
        Color(0xFFF3A683),
        Color(0xFF786FA6),
        Color(0xFF63CDDA),
        Color(0xFFE77F67),
        Color(0xFF778BEB),
      ],
    ),
    TeamModel(
      id: '2',
      name: 'IUM Team',
      memberColors: [
        Color(0xFFF3A683),
        Color(0xFF786FA6),
        Color(0xFF63CDDA),
      ],
    ),
    TeamModel(
      id: '3',
      name: 'ICT Project Team',
      memberColors: [
        Color(0xFFF3A683),
        Color(0xFF786FA6),
        Color(0xFF63CDDA),
        Color(0xFFE77F67),
      ],
    ),
    TeamModel(
      id: '4',
      name: 'AI Project Team',
      memberColors: [
        Color(0xFFF3A683),
        Color(0xFF786FA6),
        Color(0xFF63CDDA),
        Color(0xFF778BEB),
      ],
    ),
  ];

  static const Duration _fetchTtl = Duration(seconds: 45);

  late List<TeamModel> _teams;
  bool _hasFetchedFromApi = false;
  Future<void>? _inFlightFetch;
  DateTime? _lastFetchedAt;
  bool get hasFetchedFromApi => _hasFetchedFromApi;
  final ValueNotifier<List<TeamModel>> teamsNotifier =
      ValueNotifier<List<TeamModel>>([]);

  /// Returns an unmodifiable list of joined teams.
  List<TeamModel> get teams => List.unmodifiable(_teams);

  /// Returns the names of all currently joined teams.
  List<String> get joinedTeamNames => _teams.map((t) => t.name).toList();

  Future<String?> _getToken() async {
    try {
      return await AuthSessionCache.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Sinkronisasi daftar team dari Backend API (GET /api/groups)
  Future<void> fetchTeamsFromApi({bool force = false}) {
    if (!force &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _fetchTtl) {
      return Future.value();
    }
    if (_inFlightFetch != null) {
      return _inFlightFetch!;
    }
    final future = _performFetchTeamsFromApi().whenComplete(() {
      _inFlightFetch = null;
    });
    _inFlightFetch = future;
    return future;
  }

  Future<void> _performFetchTeamsFromApi() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) return;

    await CourseRubricRepository().ensureLocalLoaded();

    try {
      final res = await ApiClient.get('/api/groups', token: token);
      if (res['status'] == 'success' && res['data'] is List) {
        _lastFetchedAt = DateTime.now();
        final List<dynamic> raw = res['data'];
        final fetched = raw
            .map((item) => TeamModel.fromMap(item as Map<String, dynamic>))
            .toList();

        // Selalu sinkronisasikan _teams dengan data milik akun yang sedang aktif
        _teams = fetched;
        _hasFetchedFromApi = true;
        teamsNotifier.value = List.unmodifiable(_teams);
        TeamTaskRepository().fetchAllJoinedTeamMeetings();
        TeamTaskRepository().fetchAllJoinedTeamTasks();

        for (final item in raw) {
          if (item is Map<String, dynamic>) {
            final gId = (item['idGroup'] ?? item['id_group'] ?? '').toString();
            final gName =
                (item['groupName'] ?? item['group_name'] ?? '').toString();
            final gCode =
                (item['inviteCode'] ?? item['invite_code'])?.toString();
            final myRole =
                (item['myRole'] ?? item['my_role'] ?? '').toString().toUpperCase();
            final serverRubric = item['rubricLink'] ?? item['rubric_link'];
            if (gId.isNotEmpty) {
              if (serverRubric != null) {
                CourseRubricRepository().setSharedTeamRubric(
                  teamId: gId,
                  inviteCode: gCode,
                  teamName: gName,
                  rubricLink: serverRubric,
                );
              } else {
                CourseRubricRepository().setSharedTeamRubric(
                  teamId: gId,
                  inviteCode: gCode,
                  teamName: gName,
                  rubricLink: null,
                );
                if (myRole == 'LEADER') {
                  final localLinked =
                      CourseRubricRepository().getLinkedRubricForTeam(
                            teamId: gId,
                            teamName: gName,
                          ) ??
                          (gCode != null && gCode.isNotEmpty
                              ? CourseRubricRepository().getLinkedRubricForTeam(
                                  teamId: gCode,
                                  teamName: gName,
                                )
                              : null);
                  if (localLinked != null) {
                    final payload = CourseRubricRepository.buildRubricLinkPayload(
                      localLinked.course,
                      localLinked.component,
                    );
                    CourseRubricRepository().setSharedTeamRubric(
                      teamId: gId,
                      inviteCode: gCode,
                      teamName: gName,
                      rubricLink: payload,
                    );
                    ApiClient.put(
                      '/api/groups/${Uri.encodeComponent(gId)}',
                      {'rubricLink': payload},
                      token: token,
                    ).catchError((_) => <String, dynamic>{});
                  }
                }
              }
            }
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] fetchTeamsFromApi error: $e');
      }
    }
  }

  /// Membersihkan data tim di memori saat logout
  void clear() {
    _teams = [];
    _hasFetchedFromApi = false;
    _inFlightFetch = null;
    _lastFetchedAt = null;
    _cachedMembers.clear();
    _memberFetchedAt.clear();
    _inFlightMemberFetches.clear();
    teamsNotifier.value = [];
    CourseRubricRepository().clearSharedTeamRubrics();
  }

  static const Duration _memberFetchTtl = Duration(seconds: 45);
  final Map<String, List<TeamMemberModel>> _cachedMembers = {};
  final Map<String, DateTime> _memberFetchedAt = {};
  final Map<String, Future<List<TeamMemberModel>>> _inFlightMemberFetches = {};

  /// Mengambil daftar anggota grup dari Backend (GET /api/groups/<idGroup>)
  Future<List<TeamMemberModel>> fetchGroupMembers(
    String teamCodeOrId, {
    String? fallbackUserName,
    bool force = false,
  }) async {
    if (_teams.isEmpty && !_hasFetchedFromApi) {
      await fetchTeamsFromApi();
    }

    String targetId = teamCodeOrId.trim();
    final cleanInput = teamCodeOrId.trim().toLowerCase();
    final matchedTeam = _teams
        .where((t) =>
            t.id.toLowerCase() == cleanInput ||
            (t.inviteCode != null &&
                t.inviteCode!.trim().toLowerCase() == cleanInput) ||
            t.name.trim().toLowerCase() == cleanInput)
        .firstOrNull;
    if (matchedTeam != null) {
      targetId = matchedTeam.id;
    }

    if (!force) {
      final fetchedAt =
          _memberFetchedAt[targetId] ?? _memberFetchedAt[teamCodeOrId.trim()];
      final cached =
          _cachedMembers[targetId] ?? _cachedMembers[teamCodeOrId.trim()];
      if (fetchedAt != null &&
          cached != null &&
          cached.isNotEmpty &&
          DateTime.now().difference(fetchedAt) < _memberFetchTtl) {
        return cached;
      }
    }

    final inFlight = _inFlightMemberFetches[targetId];
    if (inFlight != null) {
      return inFlight;
    }

    final future = _performFetchGroupMembers(
      teamCodeOrId,
      targetId: targetId,
      matchedTeam: matchedTeam,
      fallbackUserName: fallbackUserName,
    ).whenComplete(() {
      _inFlightMemberFetches.remove(targetId);
    });
    _inFlightMemberFetches[targetId] = future;
    return future;
  }

  Future<List<TeamMemberModel>> _performFetchGroupMembers(
    String teamCodeOrId, {
    required String targetId,
    required TeamModel? matchedTeam,
    String? fallbackUserName,
  }) async {

    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      await CourseRubricRepository().ensureLocalLoaded();
      try {
        final encodedTarget = Uri.encodeComponent(targetId);
        final res = await ApiClient.get('/api/groups/$encodedTarget', token: token);
        if (kDebugMode) {
          debugPrint('[TEAM_REPO] fetchGroupMembers res: $res');
        }
        if (res['status'] == 'success' && res['data'] is Map<String, dynamic>) {
          final data = res['data'] as Map<String, dynamic>;
          final gId = (data['idGroup'] ?? data['id_group'] ?? targetId).toString();
          final gName =
              (data['groupName'] ?? data['group_name'] ?? '').toString();
          final gDesc = data['description']?.toString() ?? '';
          final gCode =
              (data['inviteCode'] ?? data['invite_code'])?.toString();

          final teamIdx = _teams.indexWhere((t) =>
              t.id == gId ||
              (gCode != null &&
                  gCode.isNotEmpty &&
                  t.inviteCode?.toLowerCase() == gCode.toLowerCase()));
          if (teamIdx != -1) {
            final existing = _teams[teamIdx];
            if (existing.name != gName ||
                (existing.description ?? '') != gDesc) {
              _teams[teamIdx] = TeamModel(
                id: existing.id,
                name: gName.isNotEmpty ? gName : existing.name,
                membersLabel: existing.membersLabel,
                memberColors: existing.memberColors,
                inviteCode: gCode ?? existing.inviteCode,
                description: gDesc,
              );
              teamsNotifier.value = List.unmodifiable(_teams);
            }
          }
          final myRole =
              (data['myRole'] ?? data['my_role'] ?? '').toString().toUpperCase();
          final serverRubric = data['rubricLink'] ?? data['rubric_link'];
          if (serverRubric != null) {
            CourseRubricRepository().setSharedTeamRubric(
              teamId: gId,
              inviteCode: gCode,
              teamName: gName,
              rubricLink: serverRubric,
            );
          } else {
            CourseRubricRepository().setSharedTeamRubric(
              teamId: gId,
              inviteCode: gCode,
              teamName: gName,
              rubricLink: null,
            );
            if (myRole == 'LEADER') {
              final localLinked =
                  CourseRubricRepository().getLinkedRubricForTeam(
                        teamId: gId,
                        teamName: gName,
                      ) ??
                      (gCode != null && gCode.isNotEmpty
                          ? CourseRubricRepository().getLinkedRubricForTeam(
                              teamId: gCode,
                              teamName: gName,
                            )
                          : null);
              if (localLinked != null) {
                final payload = CourseRubricRepository.buildRubricLinkPayload(
                  localLinked.course,
                  localLinked.component,
                );
                CourseRubricRepository().setSharedTeamRubric(
                  teamId: gId,
                  inviteCode: gCode,
                  teamName: gName,
                  rubricLink: payload,
                );
                ApiClient.put(
                  '/api/groups/${Uri.encodeComponent(gId)}',
                  {'rubricLink': payload},
                  token: token,
                ).catchError((_) => <String, dynamic>{});
              }
            }
          }
          if (data['members'] is List) {
            final List<dynamic> rawMembers = data['members'];
            const palette = [
              Color(0xFF63CDDA),
              Color(0xFF786FA6),
              Color(0xFFF3A683),
              Color(0xFFE77F67),
              Color(0xFF778BEB),
            ];

            final members = <TeamMemberModel>[];
            for (int i = 0; i < rawMembers.length; i++) {
              final m = rawMembers[i] as Map<String, dynamic>;
              final name = (m['name'] ?? 'Member').toString();
              final id =
                  (m['id_user'] ?? m['idUser'] ?? m['id_member'] ?? m['idMember'] ?? 'member_$i')
                      .toString();
              final memberId =
                  (m['id_member'] ?? m['idMember'])?.toString();
              final rawRole = (m['role'] ?? 'Member').toString();
              final isLeader = rawRole.toLowerCase().contains('lead');
              final role = isLeader ? 'Team Leader' : 'Member';
              final email = (m['email'] ?? '').toString();
              final perms = TeamPermissionKeys.normalize(
                m['permissions'],
                isLeader: isLeader,
              );
              members.add(
                TeamMemberModel(
                  id: id,
                  memberId: memberId,
                  name: name,
                  avatarColor: palette[i % palette.length],
                  role: role,
                  email: email,
                  permissions: perms,
                ),
              );
            }
            if (members.isNotEmpty) {
              final now = DateTime.now();
              _cachedMembers[teamCodeOrId] = members;
              _cachedMembers[targetId] = members;
              _memberFetchedAt[teamCodeOrId] = now;
              _memberFetchedAt[targetId] = now;
              final groupMeta = data['group'] is Map<String, dynamic>
                  ? data['group'] as Map<String, dynamic>
                  : data;
              final realId = groupMeta['id_group']?.toString() ?? groupMeta['id']?.toString();
              final inviteCode = groupMeta['invite_code']?.toString();
              final groupName = groupMeta['group_name']?.toString() ?? groupMeta['name']?.toString();
              if (realId != null && realId.isNotEmpty) {
                _cachedMembers[realId] = members;
                _memberFetchedAt[realId] = now;
              }
              if (inviteCode != null && inviteCode.isNotEmpty) {
                _cachedMembers[inviteCode] = members;
                _memberFetchedAt[inviteCode] = now;
              }
              if (groupName != null && groupName.isNotEmpty) {
                _cachedMembers[groupName] = members;
                _memberFetchedAt[groupName] = now;
              }

              if (matchedTeam != null) {
                _cachedMembers[matchedTeam.id] = members;
                _memberFetchedAt[matchedTeam.id] = now;
                if (matchedTeam.inviteCode != null) {
                  _cachedMembers[matchedTeam.inviteCode!] = members;
                  _memberFetchedAt[matchedTeam.inviteCode!] = now;
                }
                _cachedMembers[matchedTeam.name] = members;
                _memberFetchedAt[matchedTeam.name] = now;
              }
              return members;
            }
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_REPO] fetchGroupMembers error: $e');
        }
      }
    }

    if (_cachedMembers.containsKey(teamCodeOrId) &&
        _cachedMembers[teamCodeOrId]!.isNotEmpty) {
      return _cachedMembers[teamCodeOrId]!;
    }
    if (_cachedMembers.containsKey(targetId) &&
        _cachedMembers[targetId]!.isNotEmpty) {
      return _cachedMembers[targetId]!;
    }

    final fallbackName = (fallbackUserName != null &&
            fallbackUserName.trim().isNotEmpty)
        ? fallbackUserName
        : 'You';
    final isLeader = (matchedTeam != null && matchedTeam.memberColors.length > 1) ? false : true;
    final fallbackList = [
      TeamMemberModel(
        id: 'member_self',
        name: fallbackName,
        avatarColor: const Color(0xFFF3A683),
        role: isLeader ? 'Team Leader' : 'Member',
        email: '$fallbackName@student.telkomuniversity.ac.id'.toLowerCase().replaceAll(' ', '.'),
        permissions: isLeader
            ? TeamPermissionKeys.defaultLeader
            : TeamPermissionKeys.defaultMember,
      ),
    ];
    return fallbackList;
  }

  String _resolveTargetGroupId(String teamCodeOrId) {
    final cleanInput = teamCodeOrId.trim().toLowerCase();
    final matchedTeam = _teams
        .where(
          (t) =>
              t.id.toLowerCase() == cleanInput ||
              (t.inviteCode != null &&
                  t.inviteCode!.trim().toLowerCase() == cleanInput) ||
              t.name.trim().toLowerCase() == cleanInput,
        )
        .firstOrNull;
    return matchedTeam?.id ?? teamCodeOrId.trim();
  }

  Future<bool> kickMember({
    required String teamCodeOrId,
    required TeamMemberModel member,
  }) async {
    final targetGroupId = _resolveTargetGroupId(teamCodeOrId);
    final memberKey =
        (member.memberId != null && member.memberId!.isNotEmpty)
            ? member.memberId!
            : member.id;
    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      await CourseRubricRepository().ensureLocalLoaded();
      try {
        final encodedGroup = Uri.encodeComponent(targetGroupId);
        final encodedMember = Uri.encodeComponent(memberKey);
        final res = await ApiClient.delete(
          '/api/groups/$encodedGroup/members/$encodedMember',
          token: token,
        );
        if (res['status'] != 'success') {
          return false;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_REPO] kickMember error: $e');
        }
        return false;
      }
    }

    for (final key in _cachedMembers.keys.toList()) {
      final list = _cachedMembers[key];
      if (list == null) continue;
      final updated = list
          .where((m) => m.id != member.id && m.memberId != member.memberId)
          .toList();
      if (updated.length != list.length) {
        _cachedMembers[key] = updated;
      }
    }
    return true;
  }

  Future<TeamMemberModel?> updateMemberPermissions({
    required String teamCodeOrId,
    required TeamMemberModel member,
    required Map<String, bool> permissions,
  }) async {
    final targetGroupId = _resolveTargetGroupId(teamCodeOrId);
    final memberKey =
        (member.memberId != null && member.memberId!.isNotEmpty)
            ? member.memberId!
            : member.id;
    final normalized = Map<String, bool>.from(permissions);
    final token = await _getToken();
    if (token != null && token.isNotEmpty) {
      await CourseRubricRepository().ensureLocalLoaded();
      try {
        final encodedGroup = Uri.encodeComponent(targetGroupId);
        final encodedMember = Uri.encodeComponent(memberKey);
        final res = await ApiClient.put(
          '/api/groups/$encodedGroup/members/$encodedMember/permissions',
          {'permissions': normalized},
          token: token,
        );
        if (res['status'] != 'success') {
          return null;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[TEAM_REPO] updateMemberPermissions error: $e');
        }
        return null;
      }
    }

    final updatedMember = member.copyWith(permissions: normalized);
    for (final key in _cachedMembers.keys.toList()) {
      final list = _cachedMembers[key];
      if (list == null) continue;
      bool changed = false;
      final updatedList = list.map((m) {
        if (m.id == member.id ||
            (member.memberId != null && m.memberId == member.memberId)) {
          changed = true;
          return updatedMember;
        }
        return m;
      }).toList();
      if (changed) {
        _cachedMembers[key] = updatedList;
      }
    }
    return updatedMember;
  }

  /// Resolves the best matching [TeamModel] for a team task.
  TeamModel? resolveTeamForTask({
    String? teamName,
    String? course,
    String? subtitle,
    String? title,
  }) {
    if (_teams.isEmpty) return null;
    final cleanTeam = (teamName ?? '').trim().toLowerCase();
    final cleanCourse = (course ?? '').trim().toLowerCase();
    final cleanSub = (subtitle ?? '').trim().toLowerCase();
    final cleanTitle = (title ?? '').trim().toLowerCase();

    for (final t in _teams) {
      final tName = t.name.trim().toLowerCase();
      final cleanName =
          tName.replaceAll('kelompok - ', '').replaceAll(' team', '').trim();
      final code = (t.inviteCode ?? '').trim().toLowerCase();
      if ((cleanTeam.isNotEmpty && cleanTeam == tName) ||
          (cleanCourse.isNotEmpty && cleanCourse.contains(tName)) ||
          (code.isNotEmpty && cleanCourse.contains(code)) ||
          (cleanSub.isNotEmpty && cleanSub.contains(tName)) ||
          (cleanName.isNotEmpty && cleanTitle.contains(cleanName))) {
        return t;
      }
    }
    return _teams.first;
  }

  String lookupKeyForTeam(TeamModel team) {
    if (team.id.isNotEmpty) return team.id;
    if (team.inviteCode != null && team.inviteCode!.isNotEmpty) {
      return team.inviteCode!;
    }
    return team.name;
  }

  bool hasTeamPermission(
    TeamModel team,
    String permissionKey, {
    String? userName,
    String? email,
    String? fullName,
    List<TeamMemberModel>? membersOverride,
  }) {
    final lookupKey = lookupKeyForTeam(team);
    final members = membersOverride ??
        getCachedMembers(lookupKey, fallbackUserName: userName);
    if (members.isEmpty) return true;

    final myEmail = (email ?? '').trim().toLowerCase();
    final myName = (userName?.trim().isNotEmpty == true
            ? userName!
            : (fullName ?? ''))
        .trim()
        .toLowerCase();

    for (final m in members) {
      if (myEmail.isNotEmpty && m.email.trim().toLowerCase() == myEmail) {
        return m.hasPermission(permissionKey);
      }
      if (myName.isNotEmpty && m.name.trim().toLowerCase() == myName) {
        return m.hasPermission(permissionKey);
      }
    }
    return true;
  }

  Future<void> preloadAllTeamMembers({
    String? fallbackUserName,
    bool force = false,
  }) async {
    if (_teams.isEmpty && !_hasFetchedFromApi) {
      await fetchTeamsFromApi();
    }
    final now = DateTime.now();
    final teamsToFetch = <TeamModel>[];
    for (final team in _teams) {
      final key = lookupKeyForTeam(team);
      final cached = _cachedMembers[key];
      final fetchedAt = _memberFetchedAt[key];
      final isFresh = cached != null &&
          cached.isNotEmpty &&
          fetchedAt != null &&
          now.difference(fetchedAt) < _fetchTtl;
      if (force || !isFresh) {
        teamsToFetch.add(team);
      }
    }
    if (teamsToFetch.isEmpty) return;

    await Future.wait([
      for (final team in teamsToFetch)
        fetchGroupMembers(
          lookupKeyForTeam(team),
          fallbackUserName: fallbackUserName,
        ).catchError((_) => const <TeamMemberModel>[]),
    ]);
  }

  /// Looks up a cached team member across loaded teams by [memberId] or [name].
  TeamMemberModel? findCachedMember({
    String? memberId,
    String? name,
    String? teamId,
  }) {
    final cleanId = memberId?.trim();
    final cleanName = name?.trim().toLowerCase();
    if ((cleanId == null || cleanId.isEmpty) &&
        (cleanName == null || cleanName.isEmpty)) {
      return null;
    }

    Iterable<List<TeamMemberModel>> pools;
    if (teamId != null &&
        teamId.trim().isNotEmpty &&
        _cachedMembers.containsKey(teamId.trim())) {
      pools = [_cachedMembers[teamId.trim()]!];
    } else {
      pools = _cachedMembers.values;
    }

    if (cleanId != null && cleanId.isNotEmpty) {
      for (final list in pools) {
        for (final m in list) {
          if (m.id == cleanId || m.memberId == cleanId) return m;
        }
      }
    }

    if (cleanName != null && cleanName.isNotEmpty) {
      for (final list in pools) {
        for (final m in list) {
          if (m.name.trim().toLowerCase() == cleanName) return m;
        }
      }
    }
    return null;
  }

  /// Mengambil anggota grup dari cache memori secara sinkron
  List<TeamMemberModel> getCachedMembers(
    String teamCodeOrId, {
    String? fallbackUserName,
  }) {
    if (_cachedMembers.containsKey(teamCodeOrId) &&
        _cachedMembers[teamCodeOrId]!.isNotEmpty) {
      return _cachedMembers[teamCodeOrId]!;
    }
    final cleanInput = teamCodeOrId.trim().toLowerCase();
    for (final entry in _cachedMembers.entries) {
      if (entry.key.trim().toLowerCase() == cleanInput && entry.value.isNotEmpty) {
        return entry.value;
      }
    }
    final matchedTeam = _teams
        .where((t) =>
            t.id.toLowerCase() == cleanInput ||
            (t.inviteCode != null &&
                t.inviteCode!.trim().toLowerCase() == cleanInput) ||
            t.name.trim().toLowerCase() == cleanInput)
        .firstOrNull;
    if (matchedTeam != null) {
      if (_cachedMembers.containsKey(matchedTeam.id) &&
          _cachedMembers[matchedTeam.id]!.isNotEmpty) {
        return _cachedMembers[matchedTeam.id]!;
      }
      if (matchedTeam.inviteCode != null &&
          _cachedMembers.containsKey(matchedTeam.inviteCode!) &&
          _cachedMembers[matchedTeam.inviteCode!]!.isNotEmpty) {
        return _cachedMembers[matchedTeam.inviteCode!]!;
      }
      if (_cachedMembers.containsKey(matchedTeam.name) &&
          _cachedMembers[matchedTeam.name]!.isNotEmpty) {
        return _cachedMembers[matchedTeam.name]!;
      }
    }
    final fallbackName = (fallbackUserName != null &&
            fallbackUserName.trim().isNotEmpty)
        ? fallbackUserName
        : 'You';
    return [
      TeamMemberModel(
        id: 'member_self',
        name: fallbackName,
        avatarColor: const Color(0xFFF3A683),
        role: 'Team Leader',
        email: '$fallbackName@student.telkomuniversity.ac.id'.toLowerCase().replaceAll(' ', '.'),
      ),
    ];
  }

  /// Cek preview team via 4-character invite code (GET /api/groups/lookup?code=...)
  Future<Map<String, dynamic>?> lookupTeamByCodeApi(String inviteCode) async {
    final normalized = inviteCode.trim().toUpperCase();
    if (normalized.isEmpty) return null;

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final res = await ApiClient.get(
        '/api/groups/lookup?code=${Uri.encodeQueryComponent(normalized)}',
        token: token,
      );
      if (res['status'] == 'success' && res['data'] is Map<String, dynamic>) {
        return {
          'found': true,
          ...Map<String, dynamic>.from(res['data'] as Map),
        };
      }
      if (res['statusCode'] == 404 ||
          (res['status'] == 'error' &&
              (res['message']?.toString().toLowerCase().contains('not found') ??
                  false))) {
        return {'found': false};
      }
      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] lookupTeamByCodeApi error: $e');
      }
      return null;
    }
  }

  /// Panggil API untuk join team via invite code (POST /api/groups/join)
  Future<Map<String, dynamic>> joinTeamApi(String inviteCode) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return {
        'status': 'error',
        'message': 'Authentication token not found. Please log in again.',
      };
    }

    try {
      final res = await ApiClient.post(
        '/api/groups/join',
        {'invite_code': inviteCode.trim().toUpperCase()},
        token: token,
      );

      if (res['status'] == 'success') {
        // Refresh list from API or prepend newly joined group
        if (res['data'] is Map<String, dynamic>) {
          final joinedTeam = TeamModel.fromMap(res['data'] as Map<String, dynamic>);
          // Avoid duplicates
          if (!_teams.any((t) => t.id == joinedTeam.id)) {
            _teams.insert(0, joinedTeam);
            teamsNotifier.value = List.unmodifiable(_teams);
          }
        }
        await fetchTeamsFromApi(force: true);
      }

      return res;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] joinTeamApi error: $e');
      }
      return {
        'status': 'error',
        'message': 'Failed to connect to server: $e',
      };
    }
  }

  /// Panggil API untuk create team baru (POST /api/groups)
  Future<Map<String, dynamic>> createTeamApi({
    required String name,
    String? description,
    String? inviteCode,
  }) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return {
        'status': 'error',
        'message': 'Authentication token not found. Please log in again.',
      };
    }

    try {
      final res = await ApiClient.post(
        '/api/groups',
        {
          'group_name': name.trim(),
          'description': description?.trim() ?? '',
          if (inviteCode != null && inviteCode.trim().isNotEmpty)
            'invite_code': inviteCode.trim().toUpperCase(),
        },
        token: token,
      );

      if (res['status'] == 'success') {
        if (res['data'] is Map<String, dynamic>) {
          final createdTeam = TeamModel.fromMap(res['data'] as Map<String, dynamic>);
          _teams.insert(0, createdTeam);
          teamsNotifier.value = List.unmodifiable(_teams);
        }
        await fetchTeamsFromApi(force: true);
      }

      return res;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] createTeamApi error: $e');
      }
      return {
        'status': 'error',
        'message': 'Failed to connect to server: $e',
      };
    }
  }

  /// Resolves [teamCodeOrId] to a backend `id_group` when available.
  String resolveGroupTargetId(String teamCodeOrId) {
    final cleanInput = teamCodeOrId.trim().toLowerCase();
    final matchedTeam = _teams
        .where((t) =>
            t.id.toLowerCase() == cleanInput ||
            (t.inviteCode != null &&
                t.inviteCode!.trim().toLowerCase() == cleanInput) ||
            t.name.trim().toLowerCase() == cleanInput)
        .firstOrNull;
    return matchedTeam?.id.isNotEmpty == true
        ? matchedTeam!.id
        : teamCodeOrId.trim();
  }

  /// Updates group name and/or description (LEADER only).
  Future<Map<String, dynamic>> updateGroupInfoApi({
    required String teamCodeOrId,
    String? groupName,
    String? description,
  }) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return {
        'status': 'error',
        'message': 'Authentication token not found. Please log in again.',
      };
    }

    final targetId = resolveGroupTargetId(teamCodeOrId);
    try {
      final res = await ApiClient.put(
        '/api/groups/${Uri.encodeComponent(targetId)}',
        {
          if (groupName != null) 'groupName': groupName.trim(),
          if (description != null) 'description': description.trim(),
        },
        token: token,
      );
      if (res['status'] == 'success') {
        await fetchTeamsFromApi(force: true);
      }
      return res;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] updateGroupInfoApi error: $e');
      }
      return {
        'status': 'error',
        'message': 'Failed to update group settings: $e',
      };
    }
  }

  /// Leaves the group (for non-leader members).
  Future<Map<String, dynamic>> leaveGroupApi(String teamCodeOrId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return {
        'status': 'error',
        'message': 'Authentication token not found. Please log in again.',
      };
    }

    final targetId = resolveGroupTargetId(teamCodeOrId);
    try {
      final res = await ApiClient.delete(
        '/api/groups/${Uri.encodeComponent(targetId)}/leave',
        token: token,
      );
      if (res['status'] == 'success') {
        _teams.removeWhere(
          (t) =>
              t.id == targetId ||
              (t.inviteCode != null &&
                  t.inviteCode!.toLowerCase() == teamCodeOrId.trim().toLowerCase()),
        );
        _cachedMembers.remove(targetId);
        teamsNotifier.value = List.unmodifiable(_teams);
      }
      return res;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] leaveGroupApi error: $e');
      }
      return {
        'status': 'error',
        'message': 'Failed to leave group: $e',
      };
    }
  }

  /// Disbands and deletes the group permanently (LEADER only).
  Future<Map<String, dynamic>> disbandGroupApi(String teamCodeOrId) async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      return {
        'status': 'error',
        'message': 'Authentication token not found. Please log in again.',
      };
    }

    final targetId = resolveGroupTargetId(teamCodeOrId);
    try {
      final res = await ApiClient.delete(
        '/api/groups/${Uri.encodeComponent(targetId)}',
        token: token,
      );
      if (res['status'] == 'success') {
        _teams.removeWhere(
          (t) =>
              t.id == targetId ||
              (t.inviteCode != null &&
                  t.inviteCode!.toLowerCase() == teamCodeOrId.trim().toLowerCase()),
        );
        _cachedMembers.remove(targetId);
        teamsNotifier.value = List.unmodifiable(_teams);
      }
      return res;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[TEAM_REPO] disbandGroupApi error: $e');
      }
      return {
        'status': 'error',
        'message': 'Failed to disband group: $e',
      };
    }
  }

  /// Adds a new team to the top of the joined teams list.
  void addTeam(TeamModel team) {
    _teams.insert(0, team);
    teamsNotifier.value = List.unmodifiable(_teams);
  }

  /// Resets teams to the default fixture.
  void reset() {
    _teams = List<TeamModel>.from(_defaultTeams);
    _hasFetchedFromApi = false;
    _inFlightFetch = null;
    _lastFetchedAt = null;
    _memberFetchedAt.clear();
    teamsNotifier.value = List.unmodifiable(_teams);
  }
}
