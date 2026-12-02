import 'package:flutter/material.dart';

/// Granular per-action permission keys matching `group_member.permissions` JSONB.
class TeamPermissionKeys {
  // Tasks
  static const String tasksCreate = 'tasks_create';
  static const String tasksEdit = 'tasks_edit';
  static const String tasksDelete = 'tasks_delete';
  static const String tasksAssign = 'tasks_assign';

  // Milestones
  static const String milestonesCreate = 'milestones_create';
  static const String milestonesEdit = 'milestones_edit';
  static const String milestonesDelete = 'milestones_delete';

  // Meetings / Schedule
  static const String meetingsCreate = 'meetings_create';
  static const String meetingsEdit = 'meetings_edit';
  static const String meetingsDelete = 'meetings_delete';

  // Members & Group Settings
  static const String membersKick = 'members_kick';
  static const String membersPermissions = 'members_permissions';
  static const String groupSettings = 'group_settings';

  static const Map<String, bool> defaultMember = {
    tasksCreate: true,
    tasksEdit: true,
    tasksDelete: true,
    tasksAssign: true,
    milestonesCreate: true,
    milestonesEdit: true,
    milestonesDelete: true,
    meetingsCreate: true,
    meetingsEdit: true,
    meetingsDelete: true,
    membersKick: false,
    membersPermissions: false,
    groupSettings: false,
  };

  static const Map<String, bool> defaultLeader = {
    tasksCreate: true,
    tasksEdit: true,
    tasksDelete: true,
    tasksAssign: true,
    milestonesCreate: true,
    milestonesEdit: true,
    milestonesDelete: true,
    meetingsCreate: true,
    meetingsEdit: true,
    meetingsDelete: true,
    membersKick: true,
    membersPermissions: true,
    groupSettings: true,
  };

  static bool _toBool(dynamic v) =>
      v == true || v?.toString().toLowerCase() == 'true' || v == 1;

  static String? _legacyGroupKey(String key) {
    if (key.startsWith('tasks_')) return 'manage_tasks';
    if (key.startsWith('milestones_')) return 'manage_milestones';
    if (key.startsWith('meetings_')) return 'manage_meetings';
    if (key.startsWith('members_')) return 'manage_members';
    return null;
  }

  static Map<String, bool> normalize(dynamic raw, {bool isLeader = false}) {
    if (isLeader) return Map<String, bool>.from(defaultLeader);
    final base = Map<String, bool>.from(defaultMember);
    if (raw is Map) {
      for (final key in base.keys) {
        if (raw.containsKey(key)) {
          base[key] = _toBool(raw[key]);
        } else {
          final legacy = _legacyGroupKey(key);
          if (legacy != null && raw.containsKey(legacy)) {
            base[key] = _toBool(raw[legacy]);
          }
        }
      }
    }
    return base;
  }
}

/// Model representing a team member available for task assignment.
class TeamMemberModel {
  final String id;
  final String? memberId;
  final String name;
  final Color avatarColor;
  final String role;
  final String email;
  final Map<String, bool> permissions;

  const TeamMemberModel({
    required this.id,
    this.memberId,
    required this.name,
    required this.avatarColor,
    this.role = 'Member',
    this.email = '',
    this.permissions = TeamPermissionKeys.defaultMember,
  });

  bool get isLeader => role.toLowerCase().contains('lead');

  bool hasPermission(String key) => isLeader || (permissions[key] ?? false);

  TeamMemberModel copyWith({
    String? id,
    String? memberId,
    String? name,
    Color? avatarColor,
    String? role,
    String? email,
    Map<String, bool>? permissions,
  }) {
    return TeamMemberModel(
      id: id ?? this.id,
      memberId: memberId ?? this.memberId,
      name: name ?? this.name,
      avatarColor: avatarColor ?? this.avatarColor,
      role: role ?? this.role,
      email: email ?? this.email,
      permissions: permissions ?? this.permissions,
    );
  }

  /// Default mock members matching Figma design specifications
  static const List<TeamMemberModel> defaultMembers = [
    TeamMemberModel(
      id: 'member_1',
      name: 'Ahmad Sahroni',
      avatarColor: Color(0xFF63CDDA),
      role: 'Frontend Engineer',
      email: 'sahroni@student.telkomuniversity.ac.id',
    ),
    TeamMemberModel(
      id: 'member_2',
      name: 'Muhammad Kafi Rijal',
      avatarColor: Color(0xFF786FA6),
      role: 'UI/UX Designer',
      email: 'kafi@student.telkomuniversity.ac.id',
    ),
    TeamMemberModel(
      id: 'member_3',
      name: 'Yoga Perkakas',
      avatarColor: Color(0xFFF3A683),
      role: 'Team Leader',
      email: 'yoga@student.telkomuniversity.ac.id',
    ),
  ];
}

