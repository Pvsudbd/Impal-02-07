import 'dart:convert';
import 'dart:math' as math;
import 'package:uuid/uuid.dart';
import '../../config/db.dart';
import '../../services/fuzzy_mamdani_service.dart';

class GroupNotFoundException implements Exception {
  final String message;
  GroupNotFoundException([this.message = 'Kelompok atau item tidak ditemukan.']);
  @override
  String toString() => message;
}

class GroupForbiddenException implements Exception {
  final String message;
  GroupForbiddenException([
    this.message = 'Anda tidak memiliki izin untuk melakukan aksi ini.',
  ]);
  @override
  String toString() => message;
}

class GroupConflictException implements Exception {
  final String message;
  GroupConflictException([this.message = 'Terjadi konflik data kelompok.']);
  @override
  String toString() => message;
}

class GroupBadRequestException implements Exception {
  final String message;
  GroupBadRequestException([this.message = 'Data kelompok tidak valid.']);
  @override
  String toString() => message;
}

class GroupRepository {
  static const _uuid = Uuid();
  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const List<String> permissionKeys = [
    'tasks_create',
    'tasks_edit',
    'tasks_delete',
    'tasks_assign',
    'milestones_create',
    'milestones_edit',
    'milestones_delete',
    'meetings_create',
    'meetings_edit',
    'meetings_delete',
    'members_kick',
    'members_permissions',
    'group_settings',
  ];

  static Map<String, bool> defaultPermissionsForRole(String role) {
    final isLeader = role.trim().toUpperCase() == 'LEADER';
    return {
      'tasks_create': true,
      'tasks_edit': true,
      'tasks_delete': true,
      'tasks_assign': true,
      'milestones_create': true,
      'milestones_edit': true,
      'milestones_delete': true,
      'meetings_create': true,
      'meetings_edit': true,
      'meetings_delete': true,
      'members_kick': isLeader,
      'members_permissions': isLeader,
      'group_settings': isLeader,
    };
  }

  static bool _toBoolPerm(dynamic v) =>
      v == true || v?.toString().toLowerCase() == 'true' || v == 1;

  static Map<String, bool> normalizePermissions(dynamic raw, String role) {
    if (role.trim().toUpperCase() == 'LEADER') {
      return defaultPermissionsForRole('LEADER');
    }
    final defaults = defaultPermissionsForRole('MEMBER');
    Map<String, dynamic>? parsed;
    if (raw is Map<String, dynamic>) {
      parsed = raw;
    } else if (raw is Map) {
      parsed = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          parsed = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    if (parsed == null) return defaults;

    String? legacyKeyFor(String key) {
      if (key.startsWith('tasks_')) return 'manage_tasks';
      if (key.startsWith('milestones_')) return 'manage_milestones';
      if (key.startsWith('meetings_')) return 'manage_meetings';
      if (key.startsWith('members_')) return 'manage_members';
      return null;
    }

    return {
      for (final key in permissionKeys)
        key: parsed.containsKey(key)
            ? _toBoolPerm(parsed[key])
            : (legacyKeyFor(key) != null &&
                    parsed.containsKey(legacyKeyFor(key)!))
                ? _toBoolPerm(parsed[legacyKeyFor(key)!])
                : (defaults[key] ?? false),
    };
  }

  static DateTime _parseDate(dynamic val) {
    if (val == null) return DateTime.now();
    if (val is DateTime) return val;
    return DateTime.tryParse(val.toString()) ?? DateTime.now();
  }

  static String? _parseIso(dynamic val) {
    if (val == null) return null;
    if (val is DateTime) return val.toIso8601String();
    return DateTime.tryParse(val.toString())?.toIso8601String() ??
        val.toString();
  }

  static int _toInt(dynamic val) => int.tryParse(val?.toString() ?? '0') ?? 0;

  static double _toDouble(dynamic val) =>
      double.tryParse(val?.toString() ?? '0') ?? 0.0;

  static bool _toBool(dynamic val) => val == 1 || val == true;

  static List<String> _parseTags(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  static String _generateCode([int length = 6]) {
    final rng = math.Random.secure();
    return List.generate(
      length,
      (_) => _codeChars[rng.nextInt(_codeChars.length)],
    ).join();
  }

  static Future<String> _resolveGroupId(
    String idGroupOrName,
    String idUser, {
    DbTransaction? tx,
  }) async {
    Future<QueryResult> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);

    final byId = await run(
      'SELECT id_group FROM "groups" WHERE id_group = :val LIMIT 1',
      {'val': idGroupOrName},
    );
    if (byId.rows.isNotEmpty) {
      return idGroupOrName;
    }

    final byMember = await run(
      '''
      SELECT g.id_group
      FROM "groups" g
      INNER JOIN group_member gm ON gm.id_group = g.id_group
      WHERE gm.id_user = :idUser
        AND (UPPER(g.invite_code) = UPPER(:val) OR LOWER(g.group_name) = LOWER(:val))
      LIMIT 1
      ''',
      {'idUser': idUser, 'val': idGroupOrName.trim()},
    );
    if (byMember.rows.isNotEmpty) {
      return byMember.rows.first.assoc()['id_group'].toString();
    }
    return idGroupOrName;
  }

  static Future<String> _requireMembership(
    String idGroup,
    String idUser, {
    DbTransaction? tx,
  }) async {
    Future<QueryResult> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);

    final groupRes = await run(
      'SELECT id_group FROM "groups" WHERE id_group = :idGroup LIMIT 1',
      {'idGroup': idGroup},
    );
    if (groupRes.rows.isEmpty) {
      throw GroupNotFoundException('Kelompok tidak ditemukan.');
    }

    final memberRes = await run(
      'SELECT role FROM group_member WHERE id_group = :idGroup AND id_user = :idUser LIMIT 1',
      {'idGroup': idGroup, 'idUser': idUser},
    );
    if (memberRes.rows.isEmpty) {
      throw GroupForbiddenException('Anda bukan anggota kelompok ini.');
    }

    return (memberRes.rows.first.assoc()['role']?.toString() ?? 'MEMBER')
        .toUpperCase();
  }

  static bool _permissionsColumnAvailable = false;
  static bool _rubricLinkColumnAvailable = false;
  static bool _groupTaskExtColsAvailable = false;
  static bool _groupTagsTableAvailable = false;

  static Future<bool> _supportsGroupTaskExtColumns({DbTransaction? tx}) async {
    if (_groupTaskExtColsAvailable) return true;
    Future<dynamic> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);
    final res = await run(
      '''
      SELECT COUNT(*) FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'group_task'
        AND column_name IN ('is_alert_enabled', 'rubric_component_id', 'rubric_component_name')
      ''',
      {},
    );
    final cnt = res.rows.isNotEmpty
        ? (int.tryParse(res.rows.first.colAt(0)?.toString() ?? '0') ?? 0)
        : 0;
    if (cnt >= 3) _groupTaskExtColsAvailable = true;
    return _groupTaskExtColsAvailable;
  }

  static Future<bool> _supportsGroupTagsTable({DbTransaction? tx}) async {
    if (_groupTagsTableAvailable) return true;
    Future<dynamic> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);
    final res = await run(
      '''
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = 'group_tags'
      LIMIT 1
      ''',
      {},
    );
    if (res.rows.isNotEmpty) _groupTagsTableAvailable = true;
    return _groupTagsTableAvailable;
  }

  static Future<bool> _supportsRubricLinkColumn({DbTransaction? tx}) async {
    if (_rubricLinkColumnAvailable) return true;
    Future<dynamic> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);
    final res = await run(
      '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'groups'
        AND column_name = 'rubric_link'
      LIMIT 1
      ''',
      {},
    );
    if (res.rows.isNotEmpty) {
      _rubricLinkColumnAvailable = true;
    }
    return _rubricLinkColumnAvailable;
  }

  static Map<String, dynamic>? _decodeRubricLink(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<bool> _supportsPermissionsColumn({DbTransaction? tx}) async {
    if (_permissionsColumnAvailable) return true;
    Future<dynamic> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);
    final res = await run(
      '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'group_member'
        AND column_name = 'permissions'
      LIMIT 1
      ''',
      {},
    );
    if (res.rows.isNotEmpty) {
      _permissionsColumnAvailable = true;
    }
    return _permissionsColumnAvailable;
  }

  static Future<Map<String, bool>> _getMemberPermissions(
    String idGroup,
    String idUser, {
    DbTransaction? tx,
  }) async {
    Future<dynamic> run(String sql, Map<String, dynamic> params) =>
        tx != null ? tx.query(sql, params) : Database.query(sql, params);

    final hasPerms = await _supportsPermissionsColumn(tx: tx);
    final res = await run(
      hasPerms
          ? 'SELECT role, permissions FROM group_member WHERE id_group = :idGroup AND id_user = :idUser LIMIT 1'
          : 'SELECT role FROM group_member WHERE id_group = :idGroup AND id_user = :idUser LIMIT 1',
      {'idGroup': idGroup, 'idUser': idUser},
    );
    if (res.rows.isEmpty) {
      throw GroupForbiddenException('Anda bukan anggota kelompok ini.');
    }
    final row = res.rows.first.assoc();
    final role = (row['role']?.toString() ?? 'MEMBER').toUpperCase();
    return normalizePermissions(hasPerms ? row['permissions'] : null, role);
  }

  static Future<void> _requirePermission(
    String idGroup,
    String idUser,
    String permissionKey, {
    DbTransaction? tx,
  }) async {
    final perms = await _getMemberPermissions(idGroup, idUser, tx: tx);
    if (perms[permissionKey] != true) {
      throw GroupForbiddenException(
        'Anda tidak memiliki izin ($permissionKey) untuk melakukan aksi ini.',
      );
    }
  }

  static Future<String> _resolveGroupAssigneeUserId(
    DbTransaction tx,
    String idGroup,
    String assigneeInput,
  ) async {
    final trimmed = assigneeInput.trim();
    final res = await tx.query(
      '''
      SELECT id_user
      FROM group_member
      WHERE id_group = :idGroup
        AND (id_user = :val OR id_member = :val)
      LIMIT 1
      ''',
      {'idGroup': idGroup, 'val': trimmed},
    );
    if (res.rows.isEmpty) {
      throw GroupBadRequestException(
        'Pengguna yang ditugaskan bukan anggota kelompok ini.',
      );
    }
    return res.rows.first.assoc()['id_user']?.toString() ?? trimmed;
  }

  static Future<void> _ensureMilestoneInGroup(
    DbTransaction tx,
    String idGroup,
    String idMilestone,
  ) async {
    final res = await tx.query(
      'SELECT id_milestone FROM group_milestone WHERE id_milestone = :idMilestone AND id_group = :idGroup LIMIT 1',
      {'idMilestone': idMilestone, 'idGroup': idGroup},
    );
    if (res.rows.isEmpty) {
      throw GroupBadRequestException(
        'Milestone tidak ditemukan pada kelompok ini.',
      );
    }
  }

  // ─── 1. GROUPS & MEMBERS ──────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> listForUser(
    String idUser, {
    String? query,
  }) async {
    final params = <String, dynamic>{'idUser': idUser};
    var searchClause = '';
    if (query != null && query.trim().isNotEmpty) {
      searchClause =
          'AND (LOWER(g.group_name) LIKE LOWER(:q) OR LOWER(COALESCE(g.description, \'\')) LIKE LOWER(:q))';
      params['q'] = '%${query.trim()}%';
    }

    final hasRubricLink = await _supportsRubricLinkColumn();
    final rubricCol = hasRubricLink ? 'g.rubric_link,' : '';

    final sql = '''
      SELECT
        g.id_group,
        g.id_leader,
        g.group_name,
        g.description,
        g.invite_code,
        g.group_size,
        $rubricCol
        g.created_at,
        gm.role AS my_role,
        (SELECT COUNT(*) FROM group_member gm2 WHERE gm2.id_group = g.id_group) AS member_count,
        (SELECT COUNT(*) FROM group_task gt WHERE gt.id_group = g.id_group AND gt.is_completed = 0) AS active_tasks_count,
        (SELECT COUNT(*) FROM meeting_schedule ms WHERE ms.id_group = g.id_group AND ms.start_time >= NOW()) AS upcoming_meetings_count
      FROM "groups" g
      JOIN group_member gm ON g.id_group = gm.id_group
      WHERE gm.id_user = :idUser $searchClause
      ORDER BY g.created_at DESC
    ''';

    final res = await Database.query(sql, params);
    return res.rows.map((r) {
      final row = r.assoc();
      final rubricLink =
          hasRubricLink ? _decodeRubricLink(row['rubric_link']) : null;
      final memberCount = _toInt(row['member_count']);
      final gid = row['id_group']?.toString() ?? '';
      final gLeader = row['id_leader']?.toString() ?? '';
      final gName = row['group_name']?.toString() ?? '';
      final gCode = row['invite_code']?.toString() ?? '';
      final myRole = (row['my_role']?.toString() ?? 'MEMBER').toUpperCase();
      return {
        'id': gid,
        'idGroup': gid,
        'id_group': gid,
        'idLeader': gLeader,
        'id_leader': gLeader,
        'groupName': gName,
        'group_name': gName,
        'name': gName,
        'description': row['description']?.toString() ?? '',
        'inviteCode': gCode,
        'invite_code': gCode,
        'groupSize': _toInt(row['group_size']),
        'memberCount': memberCount,
        'member_count': memberCount,
        'membersLabel': '$memberCount members',
        'myRole': myRole,
        'my_role': myRole,
        'activeTasksCount': _toInt(row['active_tasks_count']),
        'upcomingMeetingsCount': _toInt(row['upcoming_meetings_count']),
        if (rubricLink != null) ...{
          'rubricLink': rubricLink,
          'rubric_link': rubricLink,
        },
        'createdAt': _parseIso(row['created_at']),
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> lookupByInviteCode(
    String inviteCode,
    String idUser,
  ) async {
    final cleanCode = inviteCode.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      throw GroupBadRequestException('Kode undangan kelompok wajib diisi.');
    }
    final res = await Database.query(
      '''
      SELECT
        g.id_group,
        g.id_leader,
        g.group_name,
        g.description,
        g.invite_code,
        g.group_size,
        (SELECT COUNT(*) FROM group_member gm WHERE gm.id_group = g.id_group) AS member_count,
        EXISTS (
          SELECT 1 FROM group_member gm2
          WHERE gm2.id_group = g.id_group AND gm2.id_user = :idUser
        ) AS already_joined
      FROM "groups" g
      WHERE UPPER(g.invite_code) = :code
      LIMIT 1
      ''',
      {'code': cleanCode, 'idUser': idUser},
    );
    if (res.rows.isEmpty) {
      throw GroupNotFoundException('Kelompok dengan kode tersebut tidak ditemukan.');
    }
    final row = res.rows.first.assoc();
    final count = _toInt(row['member_count']);
    final alreadyJoined =
        row['already_joined'] == true || row['already_joined'] == 1;
    return {
      'idGroup': row['id_group']?.toString() ?? '',
      'id_group': row['id_group']?.toString() ?? '',
      'idLeader': row['id_leader']?.toString() ?? '',
      'id_leader': row['id_leader']?.toString() ?? '',
      'groupName': row['group_name']?.toString() ?? '',
      'group_name': row['group_name']?.toString() ?? '',
      'description': row['description']?.toString() ?? '',
      'inviteCode': row['invite_code']?.toString() ?? '',
      'invite_code': row['invite_code']?.toString() ?? '',
      'memberCount': count,
      'member_count': count,
      'membersLabel': '$count members',
      'alreadyJoined': alreadyJoined,
      'already_joined': alreadyJoined,
    };
  }

  static Future<Map<String, dynamic>> getDetail(
    String idGroup,
    String idUser,
  ) async {
    final resolvedId = await _resolveGroupId(idGroup, idUser);
    final role = await _requireMembership(resolvedId, idUser);

    final hasRubricLink = await _supportsRubricLinkColumn();
    final groupRes = await Database.query(
      hasRubricLink
          ? '''
      SELECT id_group, id_leader, group_name, description, invite_code, group_size, rubric_link, created_at
      FROM "groups"
      WHERE id_group = :idGroup
      LIMIT 1
      '''
          : '''
      SELECT id_group, id_leader, group_name, description, invite_code, group_size, created_at
      FROM "groups"
      WHERE id_group = :idGroup
      LIMIT 1
      ''',
      {'idGroup': resolvedId},
    );
    if (groupRes.rows.isEmpty) {
      throw GroupNotFoundException('Kelompok tidak ditemukan.');
    }
    final g = groupRes.rows.first.assoc();

    final hasPerms = await _supportsPermissionsColumn();
    final membersRes = await Database.query(
      hasPerms
          ? '''
      SELECT gm.id_member, gm.id_user, gm.role, gm.permissions, gm.joined_at, u.name, u.email
      FROM group_member gm
      LEFT JOIN users u ON gm.id_user = u.id_user
      WHERE gm.id_group = :idGroup
      ORDER BY CASE UPPER(gm.role) WHEN 'LEADER' THEN 0 ELSE 1 END, gm.joined_at ASC
      '''
          : '''
      SELECT gm.id_member, gm.id_user, gm.role, gm.joined_at, u.name, u.email
      FROM group_member gm
      LEFT JOIN users u ON gm.id_user = u.id_user
      WHERE gm.id_group = :idGroup
      ORDER BY CASE UPPER(gm.role) WHEN 'LEADER' THEN 0 ELSE 1 END, gm.joined_at ASC
      ''',
      {'idGroup': resolvedId},
    );

    final members = membersRes.rows.map((r) {
      final m = r.assoc();
      final memberRole = (m['role']?.toString() ?? 'MEMBER').toUpperCase();
      final idMember = m['id_member']?.toString() ?? '';
      final uid = m['id_user']?.toString() ?? '';
      return {
        'idMember': idMember,
        'id_member': idMember,
        'idUser': uid,
        'id_user': uid,
        'name': m['name']?.toString() ?? '',
        'email': m['email']?.toString() ?? '',
        'role': memberRole,
        'permissions': normalizePermissions(
          hasPerms ? m['permissions'] : null,
          memberRole,
        ),
        'joinedAt': _parseIso(m['joined_at']),
      };
    }).toList();

    final rubricLink =
        hasRubricLink ? _decodeRubricLink(g['rubric_link']) : null;
    final gid = g['id_group']?.toString() ?? '';
    final gLeader = g['id_leader']?.toString() ?? '';
    final gName = g['group_name']?.toString() ?? '';
    final gCode = g['invite_code']?.toString() ?? '';
    return {
      'idGroup': gid,
      'id_group': gid,
      'idLeader': gLeader,
      'id_leader': gLeader,
      'groupName': gName,
      'group_name': gName,
      'description': g['description']?.toString() ?? '',
      'inviteCode': gCode,
      'invite_code': gCode,
      'groupSize': _toInt(g['group_size']),
      'myRole': role,
      'my_role': role,
      if (hasRubricLink) ...{
        'rubricLink': rubricLink,
        'rubric_link': rubricLink,
      },
      'createdAt': _parseIso(g['created_at']),
      'members': members,
    };
  }

  static Future<Map<String, dynamic>> createGroup({
    required String idLeader,
    required String groupName,
    String description = '',
    String? inviteCode,
  }) async {
    final idGroup = _uuid.v4();
    final idMember = _uuid.v4();

    await Database.transaction((tx) async {
      final requestedCode = inviteCode?.trim().toUpperCase();
      var finalCode = (requestedCode != null && requestedCode.isNotEmpty)
          ? (requestedCode.length > 10
              ? requestedCode.substring(0, 10)
              : requestedCode)
          : _generateCode(6);
      for (var attempt = 0; attempt < 5; attempt++) {
        final dup = await tx.query(
          'SELECT id_group FROM "groups" WHERE UPPER(invite_code) = :code LIMIT 1',
          {'code': finalCode},
        );
        if (dup.rows.isEmpty) break;
        finalCode = _generateCode(7);
      }

      await tx.query(
        '''
        INSERT INTO "groups" (id_group, id_leader, group_name, description, invite_code, created_at, group_size)
        VALUES (:idGroup, :idLeader, :groupName, :description, :inviteCode, NOW(), 1)
        ''',
        {
          'idGroup': idGroup,
          'idLeader': idLeader,
          'groupName': groupName.trim(),
          'description': description.trim(),
          'inviteCode': finalCode,
        },
      );

      final hasPerms = await _supportsPermissionsColumn(tx: tx);
      if (hasPerms) {
        await tx.query(
          '''
          INSERT INTO group_member (id_member, id_group, id_user, role, permissions, joined_at)
          VALUES (:idMember, :idGroup, :idUser, 'LEADER', CAST(:permissions AS jsonb), NOW())
          ''',
          {
            'idMember': idMember,
            'idGroup': idGroup,
            'idUser': idLeader,
            'permissions': jsonEncode(defaultPermissionsForRole('LEADER')),
          },
        );
      } else {
        await tx.query(
          '''
          INSERT INTO group_member (id_member, id_group, id_user, role, joined_at)
          VALUES (:idMember, :idGroup, :idUser, 'LEADER', NOW())
          ''',
          {
            'idMember': idMember,
            'idGroup': idGroup,
            'idUser': idLeader,
          },
        );
      }
    });

    return getDetail(idGroup, idLeader);
  }

  static Future<Map<String, dynamic>> updateGroup({
    required String idGroup,
    required String idUser,
    String? groupName,
    String? description,
    Map<String, dynamic>? rubricLink,
    bool clearRubricLink = false,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requirePermission(resolvedGroupId, idUser, 'group_settings');

    final updates = <String>[];
    final params = <String, dynamic>{'idGroup': resolvedGroupId};
    if (groupName != null) {
      updates.add('group_name = :groupName');
      params['groupName'] = groupName.trim();
    }
    if (description != null) {
      updates.add('description = :description');
      params['description'] = description.trim();
    }
    if ((clearRubricLink || rubricLink != null) &&
        await _supportsRubricLinkColumn()) {
      if (clearRubricLink) {
        updates.add('rubric_link = NULL');
      } else if (rubricLink != null) {
        updates.add('rubric_link = :rubricLink::jsonb');
        params['rubricLink'] = jsonEncode(rubricLink);
      }
    }

    if (updates.isNotEmpty) {
      await Database.query(
        'UPDATE "groups" SET ${updates.join(', ')} WHERE id_group = :idGroup',
        params,
      );
    }

    return getDetail(resolvedGroupId, idUser);
  }

  static Future<Map<String, dynamic>> joinByInviteCode({
    required String idUser,
    required String inviteCode,
  }) async {
    final normalizedCode = inviteCode.trim().toUpperCase();
    late String idGroup;

    await Database.transaction((tx) async {
      final groupRes = await tx.query(
        'SELECT id_group FROM "groups" WHERE UPPER(invite_code) = :code LIMIT 1',
        {'code': normalizedCode},
      );
      if (groupRes.rows.isEmpty) {
        throw GroupNotFoundException('Kode undangan kelompok tidak ditemukan.');
      }
      idGroup = groupRes.rows.first.assoc()['id_group'].toString();

      final existingMember = await tx.query(
        'SELECT id_member FROM group_member WHERE id_group = :idGroup AND id_user = :idUser LIMIT 1',
        {'idGroup': idGroup, 'idUser': idUser},
      );
      if (existingMember.rows.isNotEmpty) {
        throw GroupConflictException(
          'Anda sudah terdaftar sebagai anggota kelompok ini.',
        );
      }

      final hasPerms = await _supportsPermissionsColumn(tx: tx);
      if (hasPerms) {
        await tx.query(
          '''
          INSERT INTO group_member (id_member, id_group, id_user, role, permissions, joined_at)
          VALUES (:idMember, :idGroup, :idUser, 'MEMBER', CAST(:permissions AS jsonb), NOW())
          ''',
          {
            'idMember': _uuid.v4(),
            'idGroup': idGroup,
            'idUser': idUser,
            'permissions': jsonEncode(defaultPermissionsForRole('MEMBER')),
          },
        );
      } else {
        await tx.query(
          '''
          INSERT INTO group_member (id_member, id_group, id_user, role, joined_at)
          VALUES (:idMember, :idGroup, :idUser, 'MEMBER', NOW())
          ''',
          {
            'idMember': _uuid.v4(),
            'idGroup': idGroup,
            'idUser': idUser,
          },
        );
      }

      await tx.query(
        '''
        UPDATE "groups"
        SET group_size = (SELECT COUNT(*) FROM group_member WHERE id_group = :idGroup)
        WHERE id_group = :idGroup
        ''',
        {'idGroup': idGroup},
      );
    });

    return getDetail(idGroup, idUser);
  }

  static Future<void> leaveGroup({
    required String idGroup,
    required String idUser,
  }) async {
    await Database.transaction((tx) async {
      final resolvedGroupId = await _resolveGroupId(idGroup, idUser, tx: tx);
      final role = await _requireMembership(resolvedGroupId, idUser, tx: tx);

      final countRes = await tx.query(
        'SELECT COUNT(*) FROM group_member WHERE id_group = :idGroup',
        {'idGroup': resolvedGroupId},
      );
      final totalMembers =
          countRes.rows.isNotEmpty ? _toInt(countRes.rows.first.colAt(0)) : 0;

      if (role == 'LEADER' && totalMembers > 1) {
        throw GroupConflictException(
          'Ketua kelompok tidak dapat keluar selagi masih ada anggota lain. Bubarkan kelompok atau hapus anggota terlebih dahulu.',
        );
      }

      if (totalMembers <= 1) {
        await _disbandGroupTx(tx, resolvedGroupId);
        return;
      }

      await tx.query(
        'DELETE FROM group_member WHERE id_group = :idGroup AND id_user = :idUser',
        {'idGroup': resolvedGroupId, 'idUser': idUser},
      );

      await tx.query(
        '''
        UPDATE "groups"
        SET group_size = (SELECT COUNT(*) FROM group_member WHERE id_group = :idGroup)
        WHERE id_group = :idGroup
        ''',
        {'idGroup': resolvedGroupId},
      );
    });
  }

  static Future<void> kickMember({
    required String idGroup,
    required String idUser,
    required String targetMemberId,
  }) async {
    await Database.transaction((tx) async {
      await _requireMembership(idGroup, idUser, tx: tx);
      await _requirePermission(idGroup, idUser, 'members_kick', tx: tx);

      final hasPerms = await _supportsPermissionsColumn(tx: tx);
      if (!hasPerms) {
        throw GroupConflictException(
          'Kolom permissions belum tersedia di database. Jalankan migrasi 004_add_group_member_permissions.sql terlebih dahulu.',
        );
      }

      final targetRes = await tx.query(
        '''
        SELECT id_member, id_user, role
        FROM group_member
        WHERE id_group = :idGroup
          AND (id_member = :target OR id_user = :target)
        LIMIT 1
        ''',
        {'idGroup': idGroup, 'target': targetMemberId},
      );
      if (targetRes.rows.isEmpty) {
        throw GroupNotFoundException('Anggota tidak ditemukan pada kelompok ini.');
      }

      final target = targetRes.rows.first.assoc();
      final targetUserId = target['id_user']?.toString() ?? '';
      final targetRole = (target['role']?.toString() ?? 'MEMBER').toUpperCase();
      final actualMemberId = target['id_member']?.toString() ?? '';

      if (targetUserId == idUser) {
        throw GroupBadRequestException(
          'Gunakan fitur keluar kelompok untuk mengeluarkan diri sendiri.',
        );
      }
      if (targetRole == 'LEADER') {
        throw GroupForbiddenException('Ketua kelompok tidak dapat dikeluarkan.');
      }

      if (targetUserId.isNotEmpty) {
        await tx.query(
          '''
          UPDATE group_sub_task
          SET id_assigned_to = NULL
          WHERE id_assigned_to = :targetUserId
            AND id_group_task IN (
              SELECT id_group_task FROM group_task WHERE id_group = :idGroup
            )
          ''',
          {'idGroup': idGroup, 'targetUserId': targetUserId},
        );
        await tx.query(
          '''
          UPDATE group_task
          SET id_assigned_to = NULL
          WHERE id_group = :idGroup AND id_assigned_to = :targetUserId
          ''',
          {'idGroup': idGroup, 'targetUserId': targetUserId},
        );
      }

      await tx.query(
        'DELETE FROM group_member WHERE id_group = :idGroup AND id_member = :idMember',
        {'idGroup': idGroup, 'idMember': actualMemberId},
      );

      await tx.query(
        '''
        UPDATE "groups"
        SET group_size = (SELECT COUNT(*) FROM group_member WHERE id_group = :idGroup)
        WHERE id_group = :idGroup
        ''',
        {'idGroup': idGroup},
      );
    });
  }

  static Future<Map<String, dynamic>> updateMemberPermissions({
    required String idGroup,
    required String idUser,
    required String targetMemberId,
    required Map<String, bool> permissions,
  }) async {
    late Map<String, dynamic> updatedMember;

    await Database.transaction((tx) async {
      await _requireMembership(idGroup, idUser, tx: tx);
      await _requirePermission(idGroup, idUser, 'members_permissions', tx: tx);

      final hasPerms = await _supportsPermissionsColumn(tx: tx);
      if (!hasPerms) {
        throw GroupConflictException(
          'Kolom permissions belum tersedia di database. Jalankan migrasi 004_add_group_member_permissions.sql terlebih dahulu.',
        );
      }

      final targetRes = await tx.query(
        '''
        SELECT gm.id_member, gm.id_user, gm.role, gm.permissions, gm.joined_at, u.name, u.email
        FROM group_member gm
        LEFT JOIN users u ON gm.id_user = u.id_user
        WHERE gm.id_group = :idGroup
          AND (gm.id_member = :target OR gm.id_user = :target)
        LIMIT 1
        ''',
        {'idGroup': idGroup, 'target': targetMemberId},
      );
      if (targetRes.rows.isEmpty) {
        throw GroupNotFoundException('Anggota tidak ditemukan pada kelompok ini.');
      }

      final target = targetRes.rows.first.assoc();
      final targetRole = (target['role']?.toString() ?? 'MEMBER').toUpperCase();
      final actualMemberId = target['id_member']?.toString() ?? '';

      if (targetRole == 'LEADER') {
        throw GroupForbiddenException(
          'Permission Ketua kelompok tidak dapat diubah.',
        );
      }

      final currentPerms = normalizePermissions(target['permissions'], targetRole);
      final merged = <String, bool>{
        for (final key in permissionKeys)
          key: permissions.containsKey(key)
              ? (permissions[key] ?? false)
              : (currentPerms[key] ?? false),
      };

      await tx.query(
        '''
        UPDATE group_member
        SET permissions = CAST(:permissions AS jsonb)
        WHERE id_group = :idGroup AND id_member = :idMember
        ''',
        {
          'idGroup': idGroup,
          'idMember': actualMemberId,
          'permissions': jsonEncode(merged),
        },
      );

      updatedMember = {
        'idMember': actualMemberId,
        'idUser': target['id_user']?.toString() ?? '',
        'name': target['name']?.toString() ?? '',
        'email': target['email']?.toString() ?? '',
        'role': targetRole,
        'permissions': merged,
        'joinedAt': _parseIso(target['joined_at']),
      };
    });

    return updatedMember;
  }

  static Future<void> _disbandGroupTx(DbTransaction tx, String idGroup) async {
    // Child-first deletion across all 6 tables (legacy DB lacks ON DELETE CASCADE)
    await tx.query(
      '''
      DELETE FROM group_sub_task
      WHERE id_group_task IN (SELECT id_group_task FROM group_task WHERE id_group = :idGroup)
      ''',
      {'idGroup': idGroup},
    );
    await tx.query(
      'DELETE FROM group_task WHERE id_group = :idGroup',
      {'idGroup': idGroup},
    );
    await tx.query(
      'DELETE FROM group_milestone WHERE id_group = :idGroup',
      {'idGroup': idGroup},
    );
    await tx.query(
      'DELETE FROM meeting_schedule WHERE id_group = :idGroup',
      {'idGroup': idGroup},
    );
    if (await _supportsGroupTagsTable(tx: tx)) {
      await tx.query(
        'DELETE FROM group_tags WHERE id_group = :idGroup',
        {'idGroup': idGroup},
      );
    }
    await tx.query(
      'DELETE FROM group_member WHERE id_group = :idGroup',
      {'idGroup': idGroup},
    );
    await tx.query(
      'DELETE FROM "groups" WHERE id_group = :idGroup',
      {'idGroup': idGroup},
    );
  }

  static Future<void> disbandGroup({
    required String idGroup,
    required String idUser,
  }) async {
    await Database.transaction((tx) async {
      final role = await _requireMembership(idGroup, idUser, tx: tx);
      if (role != 'LEADER') {
        throw GroupForbiddenException(
          'Hanya ketua kelompok (LEADER) yang dapat membubarkan kelompok.',
        );
      }
      await _disbandGroupTx(tx, idGroup);
    });
  }

  // ─── 2. MILESTONES (group_milestone) ──────────────────────────────────────

  static Future<List<Map<String, dynamic>>> listMilestones(
    String idGroup,
    String idUser,
  ) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);

    const sql = '''
      SELECT
        gm.id_milestone,
        gm.id_group,
        gm.title,
        gm.description,
        gm.deadline,
        gm.created_at,
        (SELECT COUNT(*) FROM group_task gt WHERE gt.id_milestone = gm.id_milestone) AS total_tasks,
        (SELECT COUNT(*) FROM group_task gt WHERE gt.id_milestone = gm.id_milestone AND gt.is_completed = 1) AS completed_tasks
      FROM group_milestone gm
      WHERE gm.id_group = :idGroup
      ORDER BY gm.deadline ASC
    ''';

    final res = await Database.query(sql, {'idGroup': resolvedGroupId});
    final taskLinksRes = await Database.query(
      '''
      SELECT id_milestone, id_group_task
      FROM group_task
      WHERE id_group = :idGroup AND id_milestone IS NOT NULL
      ORDER BY created_at ASC
      ''',
      {'idGroup': resolvedGroupId},
    );
    final taskIdsByMilestone = <String, List<String>>{};
    for (final tr in taskLinksRes.rows) {
      final tRow = tr.assoc();
      final msId = tRow['id_milestone']?.toString() ?? '';
      final taskId = tRow['id_group_task']?.toString() ?? '';
      if (msId.isNotEmpty && taskId.isNotEmpty) {
        taskIdsByMilestone.putIfAbsent(msId, () => <String>[]).add(taskId);
      }
    }

    return res.rows.map((r) {
      final row = r.assoc();
      final total = _toInt(row['total_tasks']);
      final completed = _toInt(row['completed_tasks']);
      final progress = total > 0 ? ((completed / total) * 100).round() : 0;
      final mid = row['id_milestone']?.toString() ?? '';
      final gid = row['id_group']?.toString() ?? '';
      final deadlineIso = _parseIso(row['deadline']);
      final createdIso = _parseIso(row['created_at']);
      final taskIds = taskIdsByMilestone[mid] ?? const <String>[];
      return {
        'id': mid,
        'idMilestone': mid,
        'id_milestone': mid,
        'idGroup': gid,
        'id_group': gid,
        'title': row['title']?.toString() ?? '',
        'description': row['description']?.toString() ?? '',
        'deadline': deadlineIso,
        'taskIds': taskIds,
        'task_ids': taskIds,
        'totalTasks': total,
        'completedTasks': completed,
        'progressPercent': progress,
        'createdAt': createdIso,
        'created_at': createdIso,
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> createMilestone({
    required String idGroup,
    required String idUser,
    String? idMilestone,
    required String title,
    String description = '',
    required DateTime deadline,
    List<String>? taskIds,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    final cleanId =
        (idMilestone != null && idMilestone.trim().isNotEmpty)
            ? idMilestone.trim()
            : _uuid.v4();

    await Database.transaction((tx) async {
      await _requirePermission(
        resolvedGroupId,
        idUser,
        'milestones_create',
        tx: tx,
      );

      await tx.query(
        '''
        INSERT INTO group_milestone (id_milestone, id_group, title, description, deadline, created_at)
        VALUES (:idMilestone, :idGroup, :title, :description, :deadline::timestamp, NOW())
        ''',
        {
          'idMilestone': cleanId,
          'idGroup': resolvedGroupId,
          'title': title.trim(),
          'description': description.trim(),
          'deadline': deadline.toIso8601String(),
        },
      );

      if (taskIds != null && taskIds.isNotEmpty) {
        for (final rawTaskId in taskIds) {
          final taskId = rawTaskId.trim();
          if (taskId.isEmpty) continue;
          await tx.query(
            '''
            UPDATE group_task
            SET id_milestone = :idMilestone, updated_at = NOW()
            WHERE id_group = :idGroup AND id_group_task = :idGroupTask
            ''',
            {
              'idMilestone': cleanId,
              'idGroup': resolvedGroupId,
              'idGroupTask': taskId,
            },
          );
        }
      }
    });

    final all = await listMilestones(resolvedGroupId, idUser);
    return all.firstWhere((m) => m['idMilestone'] == cleanId);
  }

  static Future<Map<String, dynamic>> updateMilestone({
    required String idGroup,
    required String idMilestone,
    required String idUser,
    String? title,
    String? description,
    DateTime? deadline,
    List<String>? taskIds,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await Database.transaction((tx) async {
      await _requirePermission(
        resolvedGroupId,
        idUser,
        'milestones_edit',
        tx: tx,
      );

      final existing = await tx.query(
        'SELECT id_milestone FROM group_milestone WHERE id_milestone = :idMilestone AND id_group = :idGroup LIMIT 1',
        {'idMilestone': idMilestone, 'idGroup': resolvedGroupId},
      );
      if (existing.rows.isEmpty) {
        throw GroupNotFoundException('Milestone tidak ditemukan.');
      }

      final updates = <String>[];
      final params = <String, dynamic>{
        'idMilestone': idMilestone,
        'idGroup': resolvedGroupId,
      };
      if (title != null) {
        updates.add('title = :title');
        params['title'] = title.trim();
      }
      if (description != null) {
        updates.add('description = :description');
        params['description'] = description.trim();
      }
      if (deadline != null) {
        updates.add('deadline = :deadline::timestamp');
        params['deadline'] = deadline.toIso8601String();
      }

      if (updates.isNotEmpty) {
        await tx.query(
          'UPDATE group_milestone SET ${updates.join(', ')} WHERE id_milestone = :idMilestone AND id_group = :idGroup',
          params,
        );
      }

      if (taskIds != null) {
        await tx.query(
          'UPDATE group_task SET id_milestone = NULL WHERE id_group = :idGroup AND id_milestone = :idMilestone',
          {'idGroup': resolvedGroupId, 'idMilestone': idMilestone},
        );
        for (final rawTaskId in taskIds) {
          final taskId = rawTaskId.trim();
          if (taskId.isEmpty) continue;
          await tx.query(
            '''
            UPDATE group_task
            SET id_milestone = :idMilestone, updated_at = NOW()
            WHERE id_group = :idGroup AND id_group_task = :idGroupTask
            ''',
            {
              'idMilestone': idMilestone,
              'idGroup': resolvedGroupId,
              'idGroupTask': taskId,
            },
          );
        }
      }
    });

    final all = await listMilestones(resolvedGroupId, idUser);
    return all.firstWhere((m) => m['idMilestone'] == idMilestone);
  }

  static Future<void> deleteMilestone({
    required String idGroup,
    required String idMilestone,
    required String idUser,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await Database.transaction((tx) async {
      await _requirePermission(
        resolvedGroupId,
        idUser,
        'milestones_delete',
        tx: tx,
      );

      final existing = await tx.query(
        'SELECT id_milestone FROM group_milestone WHERE id_milestone = :idMilestone AND id_group = :idGroup LIMIT 1',
        {'idMilestone': idMilestone, 'idGroup': resolvedGroupId},
      );
      if (existing.rows.isEmpty) {
        throw GroupNotFoundException('Milestone tidak ditemukan.');
      }

      // Detach group_task references first to avoid dangling milestone links
      await tx.query(
        'UPDATE group_task SET id_milestone = NULL WHERE id_milestone = :idMilestone AND id_group = :idGroup',
        {'idMilestone': idMilestone, 'idGroup': resolvedGroupId},
      );

      await tx.query(
        'DELETE FROM group_milestone WHERE id_milestone = :idMilestone AND id_group = :idGroup',
        {'idMilestone': idMilestone, 'idGroup': resolvedGroupId},
      );
    });
  }

  // ─── 3. GROUP TASKS (group_task) ──────────────────────────────────────────

  static double _normalizeFuzzyWeight(double rawWeight) {
    if (rawWeight > 0 && rawWeight <= 1.0) {
      return rawWeight * 100.0;
    }
    return rawWeight;
  }

  static Future<List<Map<String, dynamic>>> listGroupTasks(
    String idGroup,
    String idUser, {
    bool assignedToMe = false,
    String? idMilestone,
    bool? isCompleted,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    final hasExtCols = await _supportsGroupTaskExtColumns();

    final conditions = <String>['gt.id_group = :idGroup'];
    final params = <String, dynamic>{'idGroup': resolvedGroupId};

    if (assignedToMe) {
      conditions.add('gt.id_assigned_to = :idUser');
      params['idUser'] = idUser;
    }
    if (idMilestone != null && idMilestone.trim().isNotEmpty) {
      conditions.add('gt.id_milestone = :idMilestone');
      params['idMilestone'] = idMilestone.trim();
    }
    if (isCompleted != null) {
      conditions.add('gt.is_completed = :isCompleted');
      params['isCompleted'] = isCompleted ? 1 : 0;
    }

    final extSelect = hasExtCols
        ? ', gt.is_alert_enabled, gt.rubric_component_id, gt.rubric_component_name'
        : '';

    final sql = '''
      SELECT
        gt.id_group_task,
        gt.id_group,
        gt.id_assigned_to,
        u.name AS assigned_name,
        gt.id_milestone,
        gm.title AS milestone_title,
        gt.task_title,
        gt.description,
        gt.deadline,
        gt.grade_weight,
        gt.priority,
        gt.is_fuzzy_auto,
        gt.is_completed,
        gt.tags,
        gt.created_at,
        gt.updated_at$extSelect,
        (SELECT COUNT(*) FROM group_sub_task gs WHERE gs.id_group_task = gt.id_group_task) AS subtasks_total,
        (SELECT COUNT(*) FROM group_sub_task gs WHERE gs.id_group_task = gt.id_group_task AND gs.is_completed = 1) AS subtasks_completed
      FROM group_task gt
      LEFT JOIN users u ON gt.id_assigned_to = u.id_user
      LEFT JOIN group_milestone gm ON gt.id_milestone = gm.id_milestone
      WHERE ${conditions.join(' AND ')}
      ORDER BY gt.is_completed ASC, gt.deadline ASC
    ''';

    final res = await Database.query(sql, params);
    return res.rows.map((r) {
      final row = r.assoc();
      final taskId = row['id_group_task']?.toString() ?? '';
      final groupId = row['id_group']?.toString() ?? '';
      final assignedTo = row['id_assigned_to']?.toString();
      final assignedName = row['assigned_name']?.toString();
      final milestoneId = row['id_milestone']?.toString();
      final titleStr = row['task_title']?.toString() ?? '';
      final deadlineIso = _parseIso(row['deadline']);
      final gradeWeightVal = _toDouble(row['grade_weight']);
      final priorityStr = row['priority']?.toString() ?? 'MEDIUM';
      final fuzzyAuto = _toBool(row['is_fuzzy_auto']);
      final completed = _toBool(row['is_completed']);
      final tagsList = _parseTags(row['tags']);
      final createdIso = _parseIso(row['created_at']);
      final updatedIso = _parseIso(row['updated_at']);
      final isAlert =
          hasExtCols ? _parseAlertFlag(row['is_alert_enabled']) : true;
      final rubricCompId =
          hasExtCols ? row['rubric_component_id']?.toString() : null;
      final rubricCompName =
          hasExtCols ? row['rubric_component_name']?.toString() : null;
      return {
        'idGroupTask': taskId,
        'id_group_task': taskId,
        'idGroup': groupId,
        'id_group': groupId,
        'idAssignedTo': assignedTo,
        'id_assigned_to': assignedTo,
        'assignedToName': assignedName,
        'pic_name': assignedName,
        'idMilestone': milestoneId,
        'id_milestone': milestoneId,
        'milestoneTitle': row['milestone_title']?.toString(),
        'title': titleStr,
        'taskTitle': titleStr,
        'task_title': titleStr,
        'description': row['description']?.toString() ?? '',
        'deadline': deadlineIso,
        'gradeWeight': gradeWeightVal,
        'grade_weight': gradeWeightVal,
        'priority': priorityStr,
        'isFuzzyAuto': fuzzyAuto,
        'is_fuzzy_auto': fuzzyAuto,
        'isCompleted': completed,
        'is_completed': completed,
        'isAlertEnabled': isAlert,
        'is_alert_enabled': isAlert,
        'rubricComponentId': rubricCompId,
        'rubric_component_id': rubricCompId,
        'rubricComponentName': rubricCompName,
        'rubric_component_name': rubricCompName,
        'tags': tagsList,
        'subtasksTotal': _toInt(row['subtasks_total']),
        'subtasksCompleted': _toInt(row['subtasks_completed']),
        'createdAt': createdIso,
        'updatedAt': updatedIso,
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> getGroupTaskById(
    String idGroup,
    String idGroupTask,
    String idUser,
  ) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);

    final tasks = await listGroupTasks(resolvedGroupId, idUser);
    final match = tasks.where((t) => t['idGroupTask'] == idGroupTask).toList();
    if (match.isEmpty) {
      throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
    }
    return match.first;
  }

  static Future<Map<String, dynamic>> createGroupTask({
    required String idGroup,
    required String idUser,
    String? idGroupTask,
    required String taskTitle,
    String description = '',
    required DateTime deadline,
    double gradeWeight = 20.0,
    bool isFuzzyAuto = true,
    String? manualPriority,
    String? idAssignedTo,
    String? idMilestone,
    bool isAlertEnabled = true,
    String? rubricComponentId,
    String? rubricComponentName,
    List<String> tags = const [],
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    final cleanTaskId =
        (idGroupTask != null && idGroupTask.trim().isNotEmpty)
            ? idGroupTask.trim()
            : _uuid.v4();
    final finalPriority = isFuzzyAuto
        ? FuzzyMamdaniService.evaluate(
            deadline: deadline,
            gradeWeight: _normalizeFuzzyWeight(gradeWeight),
          ).level
        : (manualPriority ?? 'MEDIUM').trim().toUpperCase();

    await Database.transaction((tx) async {
      await _requirePermission(resolvedGroupId, idUser, 'tasks_create', tx: tx);
      final hasExtCols = await _supportsGroupTaskExtColumns(tx: tx);

      String? resolvedAssignee;
      if (idAssignedTo != null && idAssignedTo.trim().isNotEmpty) {
        await _requirePermission(resolvedGroupId, idUser, 'tasks_assign', tx: tx);
        resolvedAssignee = await _resolveGroupAssigneeUserId(
          tx,
          resolvedGroupId,
          idAssignedTo,
        );
      }
      if (idMilestone != null && idMilestone.trim().isNotEmpty) {
        await _ensureMilestoneInGroup(tx, resolvedGroupId, idMilestone.trim());
      }

      if (hasExtCols) {
        await tx.query(
          '''
          INSERT INTO group_task (
            id_group_task, id_group, id_assigned_to, id_milestone,
            task_title, description, deadline, grade_weight, priority,
            is_fuzzy_auto, is_completed, tags,
            is_alert_enabled, rubric_component_id, rubric_component_name,
            created_at, updated_at
          )
          VALUES (
            :idGroupTask, :idGroup, :idAssignedTo, :idMilestone,
            :taskTitle, :description, :deadline::timestamp, :gradeWeight, :priority,
            :isFuzzyAuto, 0, :tags::jsonb,
            :isAlertEnabled, :rubricComponentId, :rubricComponentName,
            NOW(), NOW()
          )
          ''',
          {
            'idGroupTask': cleanTaskId,
            'idGroup': resolvedGroupId,
            'idAssignedTo': resolvedAssignee,
            'idMilestone':
                (idMilestone != null && idMilestone.trim().isNotEmpty)
                    ? idMilestone.trim()
                    : null,
            'taskTitle': taskTitle.trim(),
            'description': description.trim(),
            'deadline': deadline.toIso8601String(),
            'gradeWeight': gradeWeight,
            'priority': finalPriority,
            'isFuzzyAuto': isFuzzyAuto ? 1 : 0,
            'tags': jsonEncode(tags),
            'isAlertEnabled': isAlertEnabled,
            'rubricComponentId':
                (rubricComponentId != null && rubricComponentId.trim().isNotEmpty)
                    ? rubricComponentId.trim()
                    : null,
            'rubricComponentName': (rubricComponentName != null &&
                    rubricComponentName.trim().isNotEmpty)
                ? rubricComponentName.trim()
                : null,
          },
        );
      } else {
        await tx.query(
          '''
          INSERT INTO group_task (
            id_group_task, id_group, id_assigned_to, id_milestone,
            task_title, description, deadline, grade_weight, priority,
            is_fuzzy_auto, is_completed, tags, created_at, updated_at
          )
          VALUES (
            :idGroupTask, :idGroup, :idAssignedTo, :idMilestone,
            :taskTitle, :description, :deadline::timestamp, :gradeWeight, :priority,
            :isFuzzyAuto, 0, :tags::jsonb, NOW(), NOW()
          )
          ''',
          {
            'idGroupTask': cleanTaskId,
            'idGroup': resolvedGroupId,
            'idAssignedTo': resolvedAssignee,
            'idMilestone':
                (idMilestone != null && idMilestone.trim().isNotEmpty)
                    ? idMilestone.trim()
                    : null,
            'taskTitle': taskTitle.trim(),
            'description': description.trim(),
            'deadline': deadline.toIso8601String(),
            'gradeWeight': gradeWeight,
            'priority': finalPriority,
            'isFuzzyAuto': isFuzzyAuto ? 1 : 0,
            'tags': jsonEncode(tags),
          },
        );
      }
    });

    return getGroupTaskById(resolvedGroupId, cleanTaskId, idUser);
  }

  static Future<Map<String, dynamic>> updateGroupTask({
    required String idGroup,
    required String idGroupTask,
    required String idUser,
    String? taskTitle,
    String? description,
    DateTime? deadline,
    double? gradeWeight,
    bool? isFuzzyAuto,
    String? manualPriority,
    String? idAssignedTo,
    bool clearAssignee = false,
    String? idMilestone,
    bool clearMilestone = false,
    bool? isCompleted,
    bool? isAlertEnabled,
    String? rubricComponentId,
    bool clearRubricComponent = false,
    String? rubricComponentName,
    List<String>? tags,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await Database.transaction((tx) async {
      await _requireMembership(resolvedGroupId, idUser, tx: tx);
      final hasExtCols = await _supportsGroupTaskExtColumns(tx: tx);
      final isEditingTaskDetails = taskTitle != null ||
          description != null ||
          deadline != null ||
          gradeWeight != null ||
          isFuzzyAuto != null ||
          manualPriority != null ||
          idMilestone != null ||
          clearMilestone ||
          isAlertEnabled != null ||
          rubricComponentId != null ||
          clearRubricComponent ||
          rubricComponentName != null ||
          tags != null;
      if (isEditingTaskDetails) {
        await _requirePermission(resolvedGroupId, idUser, 'tasks_edit', tx: tx);
      }
      if (clearAssignee ||
          (idAssignedTo != null && idAssignedTo.trim().isNotEmpty)) {
        await _requirePermission(resolvedGroupId, idUser, 'tasks_assign', tx: tx);
      }

      final existingRes = await tx.query(
        '''
        SELECT deadline, grade_weight, is_fuzzy_auto, priority
        FROM group_task
        WHERE id_group_task = :idGroupTask AND id_group = :idGroup
        LIMIT 1
        ''',
        {'idGroupTask': idGroupTask, 'idGroup': resolvedGroupId},
      );
      if (existingRes.rows.isEmpty) {
        throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
      }
      final existing = existingRes.rows.first.assoc();

      final effectiveDeadline = deadline ?? _parseDate(existing['deadline']);
      final effectiveWeight =
          gradeWeight ?? _toDouble(existing['grade_weight']);
      final effectiveFuzzy =
          isFuzzyAuto ?? _toBool(existing['is_fuzzy_auto']);

      String? computedPriority;
      if (effectiveFuzzy) {
        computedPriority = FuzzyMamdaniService.evaluate(
          deadline: effectiveDeadline,
          gradeWeight: _normalizeFuzzyWeight(effectiveWeight),
        ).level;
      } else if (manualPriority != null) {
        computedPriority = manualPriority.trim().toUpperCase();
      }

      String? resolvedAssignee;
      if (!clearAssignee &&
          idAssignedTo != null &&
          idAssignedTo.trim().isNotEmpty) {
        resolvedAssignee = await _resolveGroupAssigneeUserId(
          tx,
          resolvedGroupId,
          idAssignedTo,
        );
      }
      if (!clearMilestone &&
          idMilestone != null &&
          idMilestone.trim().isNotEmpty) {
        await _ensureMilestoneInGroup(tx, resolvedGroupId, idMilestone.trim());
      }

      final updates = <String>[];
      final params = <String, dynamic>{
        'idGroupTask': idGroupTask,
        'idGroup': resolvedGroupId,
      };

      if (taskTitle != null) {
        updates.add('task_title = :taskTitle');
        params['taskTitle'] = taskTitle.trim();
      }
      if (description != null) {
        updates.add('description = :description');
        params['description'] = description.trim();
      }
      if (deadline != null) {
        updates.add('deadline = :deadline::timestamp');
        params['deadline'] = deadline.toIso8601String();
      }
      if (gradeWeight != null) {
        updates.add('grade_weight = :gradeWeight');
        params['gradeWeight'] = gradeWeight;
      }
      if (isFuzzyAuto != null) {
        updates.add('is_fuzzy_auto = :isFuzzyAuto');
        params['isFuzzyAuto'] = isFuzzyAuto ? 1 : 0;
      }
      if (computedPriority != null) {
        updates.add('priority = :priority');
        params['priority'] = computedPriority;
      }
      if (clearAssignee) {
        updates.add('id_assigned_to = NULL');
      } else if (idAssignedTo != null) {
        updates.add('id_assigned_to = :idAssignedTo');
        params['idAssignedTo'] = resolvedAssignee;
      }
      if (clearMilestone) {
        updates.add('id_milestone = NULL');
      } else if (idMilestone != null) {
        updates.add('id_milestone = :idMilestone');
        params['idMilestone'] =
            idMilestone.trim().isEmpty ? null : idMilestone.trim();
      }
      if (isCompleted != null) {
        updates.add('is_completed = :isCompleted');
        params['isCompleted'] = isCompleted ? 1 : 0;
      }
      if (hasExtCols) {
        if (isAlertEnabled != null) {
          updates.add('is_alert_enabled = :isAlertEnabled');
          params['isAlertEnabled'] = isAlertEnabled;
        }
        if (clearRubricComponent) {
          updates.add('rubric_component_id = NULL');
          updates.add('rubric_component_name = NULL');
        } else {
          if (rubricComponentId != null) {
            updates.add('rubric_component_id = :rubricComponentId');
            params['rubricComponentId'] = rubricComponentId.trim().isEmpty
                ? null
                : rubricComponentId.trim();
          }
          if (rubricComponentName != null) {
            updates.add('rubric_component_name = :rubricComponentName');
            params['rubricComponentName'] = rubricComponentName.trim().isEmpty
                ? null
                : rubricComponentName.trim();
          }
        }
      }
      if (tags != null) {
        updates.add('tags = :tags::jsonb');
        params['tags'] = jsonEncode(tags);
      }

      if (updates.isNotEmpty) {
        updates.add('updated_at = NOW()');
        await tx.query(
          'UPDATE group_task SET ${updates.join(', ')} WHERE id_group_task = :idGroupTask AND id_group = :idGroup',
          params,
        );
      }
    });

    return getGroupTaskById(resolvedGroupId, idGroupTask, idUser);
  }

  static Future<Map<String, dynamic>> toggleGroupTaskComplete({
    required String idGroup,
    required String idGroupTask,
    required String idUser,
    bool? isCompleted,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await Database.transaction((tx) async {
      final role = await _requireMembership(resolvedGroupId, idUser, tx: tx);

      final res = await tx.query(
        '''
        SELECT id_assigned_to, is_completed
        FROM group_task
        WHERE id_group_task = :idGroupTask AND id_group = :idGroup
        LIMIT 1
        ''',
        {'idGroupTask': idGroupTask, 'idGroup': resolvedGroupId},
      );
      if (res.rows.isEmpty) {
        throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
      }

      final row = res.rows.first.assoc();
      final assignedTo = row['id_assigned_to']?.toString();
      if (role != 'LEADER' &&
          assignedTo != null &&
          assignedTo.isNotEmpty &&
          assignedTo != idUser) {
        throw GroupForbiddenException(
          'Hanya anggota yang ditugaskan atau ketua kelompok yang dapat menyelesaikan tugas ini.',
        );
      }

      final nextVal = isCompleted ?? !_toBool(row['is_completed']);
      await tx.query(
        '''
        UPDATE group_task
        SET is_completed = :isCompleted, updated_at = NOW()
        WHERE id_group_task = :idGroupTask AND id_group = :idGroup
        ''',
        {
          'idGroupTask': idGroupTask,
          'idGroup': resolvedGroupId,
          'isCompleted': nextVal ? 1 : 0,
        },
      );
    });

    return getGroupTaskById(resolvedGroupId, idGroupTask, idUser);
  }

  static Future<void> deleteGroupTask({
    required String idGroup,
    required String idGroupTask,
    required String idUser,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await Database.transaction((tx) async {
      await _requirePermission(resolvedGroupId, idUser, 'tasks_delete', tx: tx);

      final res = await tx.query(
        'SELECT id_group_task FROM group_task WHERE id_group_task = :idGroupTask AND id_group = :idGroup LIMIT 1',
        {'idGroupTask': idGroupTask, 'idGroup': resolvedGroupId},
      );
      if (res.rows.isEmpty) {
        throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
      }

      await tx.query(
        'DELETE FROM group_sub_task WHERE id_group_task = :idGroupTask',
        {'idGroupTask': idGroupTask},
      );
      await tx.query(
        'DELETE FROM group_task WHERE id_group_task = :idGroupTask AND id_group = :idGroup',
        {'idGroupTask': idGroupTask, 'idGroup': resolvedGroupId},
      );
    });
  }

  // ─── 4. SUBTASKS (group_sub_task) ─────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> listSubTasks(
    String idGroup,
    String idGroupTask,
    String idUser,
  ) async {
    await _requireMembership(idGroup, idUser);

    final parent = await Database.query(
      'SELECT id_group_task FROM group_task WHERE id_group_task = :idGroupTask AND id_group = :idGroup LIMIT 1',
      {'idGroupTask': idGroupTask, 'idGroup': idGroup},
    );
    if (parent.rows.isEmpty) {
      throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
    }

    final res = await Database.query(
      '''
      SELECT
        gs.id_sub_task,
        gs.id_group_task,
        gs.id_assigned_to,
        u.name AS assigned_name,
        gs.sub_task_title,
        gs.description,
        gs.deadline,
        gs.grade_weight,
        gs.is_completed,
        gs.created_at,
        gs.updated_at
      FROM group_sub_task gs
      LEFT JOIN users u ON gs.id_assigned_to = u.id_user
      WHERE gs.id_group_task = :idGroupTask
      ORDER BY gs.is_completed ASC, gs.deadline ASC
      ''',
      {'idGroupTask': idGroupTask},
    );

    return res.rows.map((r) {
      final row = r.assoc();
      return {
        'idSubTask': row['id_sub_task']?.toString() ?? '',
        'idGroupTask': row['id_group_task']?.toString() ?? '',
        'idAssignedTo': row['id_assigned_to']?.toString(),
        'assignedToName': row['assigned_name']?.toString(),
        'subTaskTitle': row['sub_task_title']?.toString() ?? '',
        'description': row['description']?.toString() ?? '',
        'deadline': _parseIso(row['deadline']),
        'gradeWeight': _toDouble(row['grade_weight']),
        'isCompleted': _toBool(row['is_completed']),
        'createdAt': _parseIso(row['created_at']),
        'updatedAt': _parseIso(row['updated_at']),
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> createSubTask({
    required String idGroup,
    required String idGroupTask,
    required String idUser,
    required String subTaskTitle,
    String description = '',
    required DateTime deadline,
    double gradeWeight = 10.0,
    String? idAssignedTo,
  }) async {
    final idSubTask = _uuid.v4();

    await Database.transaction((tx) async {
      await _requireMembership(idGroup, idUser, tx: tx);

      final parent = await tx.query(
        'SELECT id_group_task FROM group_task WHERE id_group_task = :idGroupTask AND id_group = :idGroup LIMIT 1',
        {'idGroupTask': idGroupTask, 'idGroup': idGroup},
      );
      if (parent.rows.isEmpty) {
        throw GroupNotFoundException('Tugas kelompok tidak ditemukan.');
      }

      if (idAssignedTo != null && idAssignedTo.trim().isNotEmpty) {
        await _resolveGroupAssigneeUserId(tx, idGroup, idAssignedTo.trim());
      }

      await tx.query(
        '''
        INSERT INTO group_sub_task (
          id_sub_task, id_group_task, id_assigned_to, sub_task_title,
          description, deadline, grade_weight, is_completed, created_at, updated_at
        )
        VALUES (
          :idSubTask, :idGroupTask, :idAssignedTo, :subTaskTitle,
          :description, :deadline::timestamp, :gradeWeight, 0, NOW(), NOW()
        )
        ''',
        {
          'idSubTask': idSubTask,
          'idGroupTask': idGroupTask,
          'idAssignedTo':
              (idAssignedTo != null && idAssignedTo.trim().isNotEmpty)
                  ? idAssignedTo.trim()
                  : null,
          'subTaskTitle': subTaskTitle.trim(),
          'description': description.trim(),
          'deadline': deadline.toIso8601String(),
          'gradeWeight': gradeWeight,
        },
      );
    });

    final all = await listSubTasks(idGroup, idGroupTask, idUser);
    return all.firstWhere((s) => s['idSubTask'] == idSubTask);
  }

  static Future<Map<String, dynamic>> toggleSubTaskComplete({
    required String idGroup,
    required String idGroupTask,
    required String idSubTask,
    required String idUser,
    bool? isCompleted,
  }) async {
    await Database.transaction((tx) async {
      final role = await _requireMembership(idGroup, idUser, tx: tx);

      final res = await tx.query(
        '''
        SELECT gs.id_assigned_to, gs.is_completed
        FROM group_sub_task gs
        JOIN group_task gt ON gs.id_group_task = gt.id_group_task
        WHERE gs.id_sub_task = :idSubTask
          AND gs.id_group_task = :idGroupTask
          AND gt.id_group = :idGroup
        LIMIT 1
        ''',
        {
          'idSubTask': idSubTask,
          'idGroupTask': idGroupTask,
          'idGroup': idGroup,
        },
      );
      if (res.rows.isEmpty) {
        throw GroupNotFoundException('Sub-tugas tidak ditemukan.');
      }

      final row = res.rows.first.assoc();
      final assignedTo = row['id_assigned_to']?.toString();
      if (role != 'LEADER' &&
          assignedTo != null &&
          assignedTo.isNotEmpty &&
          assignedTo != idUser) {
        throw GroupForbiddenException(
          'Hanya anggota yang ditugaskan atau ketua kelompok yang dapat menyelesaikan sub-tugas ini.',
        );
      }

      final nextVal = isCompleted ?? !_toBool(row['is_completed']);
      await tx.query(
        '''
        UPDATE group_sub_task
        SET is_completed = :isCompleted, updated_at = NOW()
        WHERE id_sub_task = :idSubTask AND id_group_task = :idGroupTask
        ''',
        {
          'idSubTask': idSubTask,
          'idGroupTask': idGroupTask,
          'isCompleted': nextVal ? 1 : 0,
        },
      );
    });

    final all = await listSubTasks(idGroup, idGroupTask, idUser);
    return all.firstWhere((s) => s['idSubTask'] == idSubTask);
  }

  static Future<void> deleteSubTask({
    required String idGroup,
    required String idGroupTask,
    required String idSubTask,
    required String idUser,
  }) async {
    await Database.transaction((tx) async {
      await _requireMembership(idGroup, idUser, tx: tx);

      final res = await tx.query(
        '''
        SELECT gs.id_sub_task
        FROM group_sub_task gs
        JOIN group_task gt ON gs.id_group_task = gt.id_group_task
        WHERE gs.id_sub_task = :idSubTask
          AND gs.id_group_task = :idGroupTask
          AND gt.id_group = :idGroup
        LIMIT 1
        ''',
        {
          'idSubTask': idSubTask,
          'idGroupTask': idGroupTask,
          'idGroup': idGroup,
        },
      );
      if (res.rows.isEmpty) {
        throw GroupNotFoundException('Sub-tugas tidak ditemukan.');
      }

      await tx.query(
        'DELETE FROM group_sub_task WHERE id_sub_task = :idSubTask AND id_group_task = :idGroupTask',
        {'idSubTask': idSubTask, 'idGroupTask': idGroupTask},
      );
    });
  }

  // ─── 5. MEETINGS (meeting_schedule) ───────────────────────────────────────

  static bool _meetingAlertColumnAvailable = false;
  static bool _meetingUrlColumnAvailable = false;

  static Future<bool> _supportsMeetingAlertColumn() async {
    if (_meetingAlertColumnAvailable) return true;
    final res = await Database.query(
      '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'meeting_schedule'
        AND column_name = 'is_alert_enabled'
      LIMIT 1
      ''',
      {},
    );
    if (res.rows.isNotEmpty) {
      _meetingAlertColumnAvailable = true;
    }
    return _meetingAlertColumnAvailable;
  }

  static Future<bool> _supportsMeetingUrlColumn() async {
    if (_meetingUrlColumnAvailable) return true;
    final res = await Database.query(
      '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public'
        AND table_name = 'meeting_schedule'
        AND column_name = 'meeting_url'
      LIMIT 1
      ''',
      {},
    );
    if (res.rows.isNotEmpty) {
      _meetingUrlColumnAvailable = true;
    }
    return _meetingUrlColumnAvailable;
  }

  static bool _parseAlertFlag(dynamic raw) {
    if (raw == null) return true;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    return s != 'false' && s != '0' && s != 'f';
  }

  static Future<List<Map<String, dynamic>>> listMeetings(
    String idGroup,
    String idUser,
  ) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    final hasAlertCol = await _supportsMeetingAlertColumn();
    final selectCols = hasAlertCol
        ? 'id_meeting, id_group, meeting_title, description, start_time, platform_location, meeting_url, is_alert_enabled, created_at'
        : 'id_meeting, id_group, meeting_title, description, start_time, platform_location, meeting_url, created_at';

    final res = await Database.query(
      '''
      SELECT $selectCols
      FROM meeting_schedule
      WHERE id_group = :idGroup
      ORDER BY start_time ASC
      ''',
      {'idGroup': resolvedGroupId},
    );

    return res.rows.map((r) {
      final row = r.assoc();
      final isAlert = _parseAlertFlag(
        hasAlertCol ? row['is_alert_enabled'] : null,
      );
      final meetingId = row['id_meeting']?.toString() ?? '';
      final groupId = row['id_group']?.toString() ?? '';
      final titleStr = row['meeting_title']?.toString() ?? '';
      final startIso = _parseIso(row['start_time']);
      final platformStr = row['platform_location']?.toString() ?? '';
      final urlStr = row['meeting_url']?.toString();
      final createdIso = _parseIso(row['created_at']);
      return {
        'idMeeting': meetingId,
        'id_meeting': meetingId,
        'idGroup': groupId,
        'id_group': groupId,
        'meetingTitle': titleStr,
        'meeting_title': titleStr,
        'description': row['description']?.toString() ?? '',
        'startTime': startIso,
        'start_time': startIso,
        'platformLocation': platformStr,
        'platform_location': platformStr,
        'meetingUrl': urlStr,
        'meeting_url': urlStr,
        if (hasAlertCol) ...{
          'isAlertEnabled': isAlert,
          'is_alert_enabled': isAlert,
        },
        'createdAt': createdIso,
        'created_at': createdIso,
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> createMeeting({
    required String idGroup,
    required String idUser,
    required String meetingTitle,
    String description = '',
    required DateTime startTime,
    required String platformLocation,
    String? meetingUrl,
    bool isAlertEnabled = true,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requirePermission(resolvedGroupId, idUser, 'meetings_create');
    final idMeeting = _uuid.v4();
    final rawMeetingUrl = (meetingUrl ?? '').trim();
    final safeMeetingUrl = rawMeetingUrl.isEmpty
        ? null
        : (rawMeetingUrl.length > 255
            ? rawMeetingUrl.substring(0, 255)
            : rawMeetingUrl);
    final hasAlertCol = await _supportsMeetingAlertColumn();

    if (hasAlertCol) {
      await Database.query(
        '''
        INSERT INTO meeting_schedule (
          id_meeting, id_group, meeting_title, description, start_time, platform_location, meeting_url, is_alert_enabled, created_at
        )
        VALUES (
          :idMeeting, :idGroup, :meetingTitle, :description, :startTime::timestamp, :platformLocation, :meetingUrl, :isAlertEnabled, NOW()
        )
        ''',
        {
          'idMeeting': idMeeting,
          'idGroup': resolvedGroupId,
          'meetingTitle': meetingTitle.trim(),
          'description': description.trim(),
          'startTime': startTime.toIso8601String(),
          'platformLocation': platformLocation.trim(),
          'meetingUrl': safeMeetingUrl,
          'isAlertEnabled': isAlertEnabled,
        },
      );
    } else {
      await Database.query(
        '''
        INSERT INTO meeting_schedule (
          id_meeting, id_group, meeting_title, description, start_time, platform_location, meeting_url, created_at
        )
        VALUES (
          :idMeeting, :idGroup, :meetingTitle, :description, :startTime::timestamp, :platformLocation, :meetingUrl, NOW()
        )
        ''',
        {
          'idMeeting': idMeeting,
          'idGroup': resolvedGroupId,
          'meetingTitle': meetingTitle.trim(),
          'description': description.trim(),
          'startTime': startTime.toIso8601String(),
          'platformLocation': platformLocation.trim(),
          'meetingUrl': safeMeetingUrl,
        },
      );
    }

    final all = await listMeetings(resolvedGroupId, idUser);
    return all.firstWhere((m) => m['idMeeting'] == idMeeting);
  }

  static Future<Map<String, dynamic>> updateMeeting({
    required String idGroup,
    required String idMeeting,
    required String idUser,
    String? meetingTitle,
    String? description,
    DateTime? startTime,
    String? platformLocation,
    String? meetingUrl,
    bool clearMeetingUrl = false,
    bool? isAlertEnabled,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    final isEditingMeetingDetails = meetingTitle != null ||
        description != null ||
        startTime != null ||
        platformLocation != null ||
        clearMeetingUrl ||
        meetingUrl != null;
    if (isEditingMeetingDetails) {
      await _requirePermission(resolvedGroupId, idUser, 'meetings_edit');
    }

    final existing = await Database.query(
      'SELECT id_meeting FROM meeting_schedule WHERE id_meeting = :idMeeting AND id_group = :idGroup LIMIT 1',
      {'idMeeting': idMeeting, 'idGroup': resolvedGroupId},
    );
    if (existing.rows.isEmpty) {
      throw GroupNotFoundException('Jadwal rapat tidak ditemukan.');
    }

    final updates = <String>[];
    final params = <String, dynamic>{
      'idMeeting': idMeeting,
      'idGroup': resolvedGroupId,
    };

    if (meetingTitle != null) {
      updates.add('meeting_title = :meetingTitle');
      params['meetingTitle'] = meetingTitle.trim();
    }
    if (description != null) {
      updates.add('description = :description');
      params['description'] = description.trim();
    }
    if (startTime != null) {
      updates.add('start_time = :startTime::timestamp');
      params['startTime'] = startTime.toIso8601String();
    }
    if (platformLocation != null) {
      updates.add('platform_location = :platformLocation');
      params['platformLocation'] = platformLocation.trim();
    }
    if ((clearMeetingUrl || meetingUrl != null) &&
        await _supportsMeetingUrlColumn()) {
      if (clearMeetingUrl) {
        updates.add('meeting_url = NULL');
      } else if (meetingUrl != null) {
        final trimmedUrl = meetingUrl.trim();
        if (trimmedUrl.isEmpty) {
          updates.add('meeting_url = NULL');
        } else {
          updates.add('meeting_url = :meetingUrl');
          params['meetingUrl'] =
              trimmedUrl.length > 255 ? trimmedUrl.substring(0, 255) : trimmedUrl;
        }
      }
    }
    if (isAlertEnabled != null && await _supportsMeetingAlertColumn()) {
      updates.add('is_alert_enabled = :isAlertEnabled');
      params['isAlertEnabled'] = isAlertEnabled;
    }

    if (updates.isNotEmpty) {
      await Database.query(
        'UPDATE meeting_schedule SET ${updates.join(', ')} WHERE id_meeting = :idMeeting AND id_group = :idGroup',
        params,
      );
    }

    final all = await listMeetings(resolvedGroupId, idUser);
    return all.firstWhere((m) => m['idMeeting'] == idMeeting);
  }

  static Future<void> deleteMeeting({
    required String idGroup,
    required String idMeeting,
    required String idUser,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requirePermission(resolvedGroupId, idUser, 'meetings_delete');

    final existing = await Database.query(
      'SELECT id_meeting FROM meeting_schedule WHERE id_meeting = :idMeeting AND id_group = :idGroup LIMIT 1',
      {'idMeeting': idMeeting, 'idGroup': resolvedGroupId},
    );
    if (existing.rows.isEmpty) {
      throw GroupNotFoundException('Jadwal rapat tidak ditemukan.');
    }

    await Database.query(
      'DELETE FROM meeting_schedule WHERE id_meeting = :idMeeting AND id_group = :idGroup',
      {'idMeeting': idMeeting, 'idGroup': resolvedGroupId},
    );
  }

  /// Returns active assigned group tasks for [idUser] across all joined groups
  /// so Smart Priority Mamdani can rank personal + team deliverables together.
  static Future<List<Map<String, dynamic>>> findAssignedActiveTasksForUser(
    String idUser,
  ) async {
    final res = await Database.query(
      '''
      SELECT
        gt.id_group_task,
        gt.id_group,
        g.group_name,
        gt.id_assigned_to,
        gt.task_title,
        gt.description,
        gt.deadline,
        gt.grade_weight,
        gt.priority,
        gt.is_fuzzy_auto,
        gt.is_completed,
        gt.tags
      FROM group_task gt
      JOIN "groups" g ON gt.id_group = g.id_group
      JOIN group_member gm ON gm.id_group = g.id_group AND gm.id_user = :idUser
      WHERE gt.is_completed = 0
        AND (gt.id_assigned_to = :idUser OR gt.id_assigned_to = gm.id_member)
      ORDER BY gt.deadline ASC
      ''',
      {'idUser': idUser},
    );

    return res.rows.map((r) {
      final row = r.assoc();
      final rawWeight = _toDouble(row['grade_weight']);
      // group_task.grade_weight may be stored as 0..1 fraction (from legacy FE) or 0..100%
      final normalizedWeight =
          (rawWeight > 0 && rawWeight <= 1.0) ? (rawWeight * 100.0) : rawWeight;
      return {
        'idGroupTask': row['id_group_task']?.toString() ?? '',
        'idGroup': row['id_group']?.toString() ?? '',
        'groupName': row['group_name']?.toString() ?? 'Team',
        'taskTitle': row['task_title']?.toString() ?? '',
        'description': row['description']?.toString() ?? '',
        'deadline': _parseDate(row['deadline']),
        'gradeWeight': normalizedWeight,
        'priority': row['priority']?.toString() ?? 'MEDIUM',
        'isFuzzyAuto': _toBool(row['is_fuzzy_auto']),
        'tags': _parseTags(row['tags']),
      };
    }).toList();
  }

  /// Recalculates Fuzzy Mamdani priority level for all active auto-fuzzy group
  /// tasks assigned to [idUser].
  static Future<int> recalculateAssignedGroupTasksForUser(
    String idUser,
  ) async {
    return Database.transaction((tx) async {
      final rowsRes = await tx.query(
        '''
        SELECT gt.id_group_task, gt.deadline, gt.grade_weight
        FROM group_task gt
        JOIN group_member gm ON gm.id_group = gt.id_group AND gm.id_user = :idUser
        WHERE gt.is_completed = 0
          AND gt.is_fuzzy_auto = 1
          AND (gt.id_assigned_to = :idUser OR gt.id_assigned_to = gm.id_member)
        ''',
        {'idUser': idUser},
      );

      var updatedCount = 0;
      final now = DateTime.now();

      for (final row in rowsRes.rows) {
        final data = row.assoc();
        final idTask = data['id_group_task']?.toString() ?? '';
        if (idTask.isEmpty) continue;

        final deadline = _parseDate(data['deadline']);
        final rawWeight = _toDouble(data['grade_weight']);
        final gradeWeight =
            (rawWeight > 0 && rawWeight <= 1.0) ? (rawWeight * 100.0) : rawWeight;

        final eval = FuzzyMamdaniService.evaluate(
          deadline: deadline,
          gradeWeight: gradeWeight,
          now: now,
        );

        await tx.query(
          '''
          UPDATE group_task
          SET priority = :priority, updated_at = NOW()
          WHERE id_group_task = :idTask
          ''',
          {
            'idTask': idTask,
            'priority': eval.level,
          },
        );
        updatedCount++;
      }

      return updatedCount;
    });
  }

  // ─── 6. GROUP TAGS (group_tags) ───────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> listGroupTags(
    String idGroup,
    String idUser,
  ) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    if (!await _supportsGroupTagsTable()) return [];

    final res = await Database.query(
      '''
      SELECT id_tag, id_group, label, background_color, text_color, created_at
      FROM group_tags
      WHERE id_group = :idGroup
      ORDER BY created_at ASC
      ''',
      {'idGroup': resolvedGroupId},
    );

    return res.rows.map((r) {
      final row = r.assoc();
      final idTag = row['id_tag']?.toString() ?? '';
      final gid = row['id_group']?.toString() ?? '';
      final bg = _toInt(row['background_color']);
      final fg = _toInt(row['text_color']);
      return {
        'id': idTag,
        'idTag': idTag,
        'id_tag': idTag,
        'idGroup': gid,
        'id_group': gid,
        'label': row['label']?.toString() ?? '',
        'backgroundColor': bg,
        'background_color': bg,
        'textColor': fg,
        'text_color': fg,
        'createdAt': _parseIso(row['created_at']),
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> createGroupTag({
    required String idGroup,
    required String idUser,
    String? idTag,
    required String label,
    required int backgroundColor,
    required int textColor,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    if (!await _supportsGroupTagsTable()) {
      throw GroupBadRequestException('Tabel group_tags belum tersedia.');
    }

    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) {
      throw GroupBadRequestException('Label tag wajib diisi.');
    }

    final duplicate = await Database.query(
      '''
      SELECT id_tag FROM group_tags
      WHERE id_group = :idGroup AND LOWER(label) = LOWER(:label)
      LIMIT 1
      ''',
      {'idGroup': resolvedGroupId, 'label': trimmedLabel},
    );
    if (duplicate.rows.isNotEmpty) {
      throw GroupConflictException('Tag kelompok "$trimmedLabel" sudah ada.');
    }

    final cleanId =
        (idTag != null && idTag.trim().isNotEmpty) ? idTag.trim() : _uuid.v4();
    await Database.query(
      '''
      INSERT INTO group_tags (id_tag, id_group, label, background_color, text_color, created_at)
      VALUES (:idTag, :idGroup, :label, :backgroundColor, :textColor, NOW())
      ''',
      {
        'idTag': cleanId,
        'idGroup': resolvedGroupId,
        'label': trimmedLabel,
        'backgroundColor': backgroundColor,
        'textColor': textColor,
      },
    );

    final all = await listGroupTags(resolvedGroupId, idUser);
    return all.firstWhere((t) => t['idTag'] == cleanId);
  }

  static Future<void> deleteGroupTag({
    required String idGroup,
    required String idTag,
    required String idUser,
  }) async {
    final resolvedGroupId = await _resolveGroupId(idGroup, idUser);
    await _requireMembership(resolvedGroupId, idUser);
    if (!await _supportsGroupTagsTable()) {
      throw GroupNotFoundException('Tag kelompok tidak ditemukan.');
    }

    final existing = await Database.query(
      'SELECT id_tag FROM group_tags WHERE id_tag = :idTag AND id_group = :idGroup LIMIT 1',
      {'idTag': idTag, 'idGroup': resolvedGroupId},
    );
    if (existing.rows.isEmpty) {
      throw GroupNotFoundException('Tag kelompok tidak ditemukan.');
    }

    await Database.query(
      'DELETE FROM group_tags WHERE id_tag = :idTag AND id_group = :idGroup',
      {'idTag': idTag, 'idGroup': resolvedGroupId},
    );
  }
}
