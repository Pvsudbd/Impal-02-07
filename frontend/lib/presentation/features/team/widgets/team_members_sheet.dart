import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/task_swipe_reveal_action.dart';
import '../../../common_widgets/desktop_mobile_form_popup.dart';
import '../../../common_widgets/impal_motion_bottom_sheet.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../schedule/pop_up_konfirmasi_delete.dart';
import '../models/team_member_model.dart';
import '../models/team_repository.dart';

/// Displays the team members list in a Bottom Sheet (mobile) or Dialog (desktop),
/// supporting left-swipe reveal actions (`Permission` and `Kick`) matching the
/// task card swipe pattern. Tapping `Permission` opens a stacked
/// [TeamMemberPermissionsSheet] on top without closing this sheet.
class TeamMembersSheet extends StatefulWidget {
  final String teamLookupKey;
  final String currentUserName;
  final List<TeamMemberModel> initialMembers;
  final ValueChanged<List<TeamMemberModel>>? onMembersChanged;
  final VoidCallback? onGroupLeft;
  final ScrollController? scrollController;
  final ValueNotifier<bool>? coveredByChildNotifier;

  const TeamMembersSheet({
    super.key,
    required this.teamLookupKey,
    required this.currentUserName,
    required this.initialMembers,
    this.onMembersChanged,
    this.onGroupLeft,
    this.scrollController,
    this.coveredByChildNotifier,
  });

  static Future<void> show(
    BuildContext context, {
    required String teamLookupKey,
    required String currentUserName,
    required List<TeamMemberModel> initialMembers,
    ValueChanged<List<TeamMemberModel>>? onMembersChanged,
    VoidCallback? onGroupLeft,
  }) {
    if (context.isDesktop) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          key: const ValueKey('desktop_team_members_dialog'),
          backgroundColor: AppColors.bgDialog,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.borderSubtle, width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: TeamMembersSheet(
                teamLookupKey: teamLookupKey,
                currentUserName: currentUserName,
                initialMembers: initialMembers,
                onMembersChanged: onMembersChanged,
                onGroupLeft: onGroupLeft,
              ),
            ),
          ),
        ),
      );
    }

    final coveredNotifier = ValueNotifier<bool>(false);
    return showImpalModalBottomSheet<void>(
      context: context,
      sheetKey: const ValueKey('mobile_team_members_sheet'),
      initialChildSize: 0.62,
      maxChildSize: 0.90,
      snapSizes: const [0.46, 0.68, 0.90],
      isCoveredNotifier: coveredNotifier,
      builder: (ctx, scrollController) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: TeamMembersSheet(
          teamLookupKey: teamLookupKey,
          currentUserName: currentUserName,
          initialMembers: initialMembers,
          onMembersChanged: onMembersChanged,
          onGroupLeft: onGroupLeft,
          scrollController: scrollController,
          coveredByChildNotifier: coveredNotifier,
        ),
      ),
    ).whenComplete(coveredNotifier.dispose);
  }

  @override
  State<TeamMembersSheet> createState() => _TeamMembersSheetState();
}

class _TeamMembersSheetState extends State<TeamMembersSheet> {
  late List<TeamMemberModel> _members;
  bool _isFetching = false;
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    _members = _normalizedInitialList(widget.initialMembers);
    if (_members.length <= 1) {
      _refreshMembers();
    }
  }

  List<TeamMemberModel> _normalizedInitialList(List<TeamMemberModel> raw) {
    if (raw.isNotEmpty) return List<TeamMemberModel>.from(raw);
    final fallbackName = widget.currentUserName.trim().isNotEmpty
        ? widget.currentUserName.trim()
        : 'You';
    return [
      TeamMemberModel(
        id: 'member_self',
        name: fallbackName,
        avatarColor: const Color(0xFFF3A683),
        role: 'Team Leader',
        email:
            '${fallbackName.toLowerCase().replaceAll(' ', '.')}@student.telkomuniversity.ac.id',
        permissions: TeamPermissionKeys.defaultLeader,
      ),
    ];
  }

  Future<void> _refreshMembers() async {
    if (_isFetching) return;
    _isFetching = true;
    final fresh = await TeamRepository().fetchGroupMembers(
      widget.teamLookupKey,
      fallbackUserName: widget.currentUserName,
    );
    _isFetching = false;
    if (!mounted || fresh.isEmpty) return;
    setState(() => _members = fresh);
    widget.onMembersChanged?.call(fresh);
  }

  TeamMemberModel? get _currentMember {
    final clean = widget.currentUserName.trim().toLowerCase();
    if (clean.isEmpty) return null;
    return _members
        .where((m) => m.name.trim().toLowerCase() == clean)
        .firstOrNull;
  }

  bool _canManageAnyMember(TeamMemberModel member) {
    return member.hasPermission(TeamPermissionKeys.membersKick) ||
        member.hasPermission(TeamPermissionKeys.membersPermissions);
  }

  bool get _canCurrentUserManageMembers {
    final me = _currentMember;
    if (me != null) {
      return me.isLeader || _canManageAnyMember(me);
    }
    return true;
  }

  bool _canEditPermissionsForCurrentUser() {
    final me = _currentMember;
    if (me == null) return true;
    return me.isLeader ||
        me.hasPermission(TeamPermissionKeys.membersPermissions);
  }

  bool _canKickForCurrentUser() {
    final me = _currentMember;
    if (me == null) return true;
    return me.isLeader || me.hasPermission(TeamPermissionKeys.membersKick);
  }

  bool _canSwipeMember(TeamMemberModel member) {
    if (!_canCurrentUserManageMembers) return false;
    if (member.isLeader) return false;
    final me = _currentMember;
    if (me != null && me.id == member.id) return false;
    return true;
  }

  Future<void> _openPermissionSheet(TeamMemberModel member) async {
    HapticFeedback.selectionClick();
    widget.coveredByChildNotifier?.value = true;
    final updated = await TeamMemberPermissionsSheet.show(
      context,
      teamLookupKey: widget.teamLookupKey,
      member: member,
    );
    widget.coveredByChildNotifier?.value = false;

    if (!mounted || updated == null) return;
    final nextList =
        _members.map((m) => m.id == updated.id ? updated : m).toList();
    setState(() => _members = nextList);
    widget.onMembersChanged?.call(nextList);
  }

  Future<void> _confirmAndKickMember(TeamMemberModel member) async {
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Kick ${member.name}?',
      message:
          'Are you sure you want to remove ${member.name} from this team? Their assigned tasks will be unassigned.',
    );
    if (confirmed != true || !mounted) return;

    final success = await TeamRepository().kickMember(
      teamCodeOrId: widget.teamLookupKey,
      member: member,
    );
    if (!mounted) return;

    if (!success) {
      PopUpPemberitahuan.show(
        context,
        title: 'Kick Failed',
        message: 'Could not remove ${member.name} from the team.',
        icon: Icons.error_outline_rounded,
        iconBgColor: PopUpPemberitahuan.negativeColor,
      );
      return;
    }

    final nextList = _members.where((m) => m.id != member.id).toList();
    setState(() => _members = nextList);
    widget.onMembersChanged?.call(nextList);

    PopUpPemberitahuan.show(
      context,
      title: 'Member Removed',
      message: '${member.name} has been removed from the team.',
      icon: Icons.person_remove_outlined,
      iconBgColor: PopUpPemberitahuan.negativeColor,
    );
  }

  Future<void> _handleLeaveGroup() async {
    if (_isLeaving) return;
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Leave Team?',
      message:
          'You will no longer have access to this team unless invited again.',
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isLeaving = true);

    final res = await TeamRepository().leaveGroupApi(widget.teamLookupKey);
    if (!mounted) return;
    setState(() => _isLeaving = false);

    if (res['status'] == 'success') {
      Navigator.of(context).pop();
      PopUpPemberitahuan.show(
        context,
        title: 'Left Team',
        message: 'You have left the team.',
        icon: Icons.check_circle_rounded,
        iconBgColor: PopUpPemberitahuan.positiveColor,
      );
      widget.onGroupLeft?.call();
    } else {
      PopUpPemberitahuan.show(
        context,
        title: 'Leave Failed',
        message: res['message']?.toString() ?? 'Could not leave team.',
        icon: Icons.error_outline_rounded,
        iconBgColor: PopUpPemberitahuan.negativeColor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSwipeable = _members.any(_canSwipeMember);

    return Column(
      key: const ValueKey('team_members_list_view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Team Members (${_members.length})',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: context.rFont(18, min: 16, max: 20),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('team_members_close_btn'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(
                Icons.close_rounded,
                color: Colors.white70,
                size: context.rIcon(20),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        if (hasSwipeable && !context.isDesktop) ...[
          Text(
            'Swipe left on a member to manage permissions or kick.',
            style: TextStyle(
              color: const Color(0xFF8E95A5),
              fontSize: context.rFont(11.5, min: 10.5, max: 13),
              fontFamily: 'Inter',
            ),
          ),
          SizedBox(height: context.rSpacing(10)),
        ] else
          SizedBox(height: context.rSpacing(6)),
        Flexible(
          fit: FlexFit.loose,
          child: SingleChildScrollView(
            controller: widget.scrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final member in _members) _buildMemberCard(context, member),
              ],
            ),
          ),
        ),
        if (_currentMember != null && !_currentMember!.isLeader) ...[
          SizedBox(height: context.rSpacing(12)),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              key: const ValueKey('team_members_leave_group_btn'),
              onPressed: _isLeaving ? null : _handleLeaveGroup,
              icon: _isLeaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFFA6144),
                      ),
                    )
                  : const Icon(Icons.logout_rounded, size: 18),
              label: const Text(
                'Leave Team',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFA6144),
                side: const BorderSide(color: Color(0xFFFA6144)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMemberCard(BuildContext context, TeamMemberModel member) {
    final displayRole = member.isLeader
        ? 'Team Leader'
        : (member.role.isNotEmpty ? member.role : 'Member');
    final emailText = member.email.isNotEmpty
        ? member.email
        : '${member.name.toLowerCase().replaceAll(' ', '.')}@student.telkomuniversity.ac.id';
    final canSwipe = _canSwipeMember(member);

    final card = Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.rSpacing(14),
        vertical: context.rSpacing(10),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF323846),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3B4150), width: 0.5),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: member.avatarColor,
            child: Text(
              member.initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: context.rFont(14, min: 12, max: 16),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(width: context.rSpacing(12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(14, min: 12.5, max: 16),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  emailText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF8E95A5),
                    fontSize: context.rFont(11, min: 10, max: 12.5),
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: context.rSpacing(8)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: member.isLeader
                  ? const Color(0xFFFF7D65).withValues(alpha: 0.15)
                  : const Color(0xFF5B93FF).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              displayRole,
              style: TextStyle(
                color: member.isLeader
                    ? const Color(0xFFFF7D65)
                    : const Color(0xFF5B93FF),
                fontSize: context.rFont(10, min: 9, max: 11.5),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (context.isDesktop && canSwipe) ...[
            if (_canEditPermissionsForCurrentUser()) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: 'Manage Permissions',
                child: Material(
                  color: const Color(0xFF5B93FF).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    key: ValueKey('desktop_member_permission_${member.id}'),
                    onTap: () => _openPermissionSheet(member),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.tune_rounded,
                        size: 16,
                        color: Color(0xFF70A5FF),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (_canKickForCurrentUser()) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: 'Kick Member',
                child: Material(
                  color: const Color(0xFFFA6144).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    key: ValueKey('desktop_member_kick_${member.id}'),
                    onTap: () => _confirmAndKickMember(member),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.person_remove_rounded,
                        size: 16,
                        color: Color(0xFFFF7D65),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );

    if (!canSwipe || context.isDesktop) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: card,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TaskSwipeRevealAction(
        key: ValueKey('member_swipe_${member.id}'),
        taskTitle: member.name,
        enabled: true,
        borderRadius: 12.0,
        editLabel: 'Permission',
        editIcon: Icons.tune_rounded,
        editBackgroundColor: Color.alphaBlend(
          const Color(0xFF5B93FF).withValues(alpha: 0.18),
          const Color(0xFF232833),
        ),
        editForegroundColor: const Color(0xFF70A5FF),
        onEdit: _canEditPermissionsForCurrentUser()
            ? () => _openPermissionSheet(member)
            : null,
        doneLabel: 'Kick',
        doneIcon: Icons.person_remove_rounded,
        doneBackgroundColor: Color.alphaBlend(
          const Color(0xFFFA6144).withValues(alpha: 0.20),
          const Color(0xFF232833),
        ),
        doneForegroundColor: const Color(0xFFFF7D65),
        immediateDoneAction: true,
        onDone: _canKickForCurrentUser()
            ? () => _confirmAndKickMember(member)
            : null,
        child: card,
      ),
    );
  }
}

/// Stacked bottom sheet (mobile) or dialog (desktop) for editing per-action
/// member permissions with section-keyed snap points (each detent lands flush
/// at the bottom of a permission section).
class TeamMemberPermissionsSheet extends StatefulWidget {
  final String teamLookupKey;
  final TeamMemberModel member;
  final ScrollController? scrollController;
  final List<GlobalKey>? sectionKeys;
  final GlobalKey? stickyFooterKey;
  final ValueNotifier<int?>? snapToSectionNotifier;

  const TeamMemberPermissionsSheet({
    super.key,
    required this.teamLookupKey,
    required this.member,
    this.scrollController,
    this.sectionKeys,
    this.stickyFooterKey,
    this.snapToSectionNotifier,
  });

  static Future<TeamMemberModel?> show(
    BuildContext context, {
    required String teamLookupKey,
    required TeamMemberModel member,
  }) {
    if (context.isDesktop) {
      return showDesktopMobileFormPopup<TeamMemberModel>(
        context,
        width: 560.0,
        height: 620.0,
        maxHeightFactor: 0.90,
        child: Material(
          key: const ValueKey('desktop_member_permissions_dialog'),
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: TeamMemberPermissionsSheet(
              teamLookupKey: teamLookupKey,
              member: member,
            ),
          ),
        ),
      );
    }

    final sectionKeys = List.generate(5, (_) => GlobalKey());
    final stickyFooterKey = GlobalKey();
    final snapToSectionNotifier = ValueNotifier<int?>(null);

    return showImpalModalBottomSheet<TeamMemberModel>(
      context: context,
      sheetKey: const ValueKey('mobile_member_permissions_sheet'),
      initialChildSize: 0.92,
      maxChildSize: 0.92,
      barrierColor: Colors.transparent,
      snapSectionKeys: sectionKeys,
      stickyFooterKey: stickyFooterKey,
      snapToSectionNotifier: snapToSectionNotifier,
      builder: (ctx, scrollController) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: TeamMemberPermissionsSheet(
          teamLookupKey: teamLookupKey,
          member: member,
          scrollController: scrollController,
          sectionKeys: sectionKeys,
          stickyFooterKey: stickyFooterKey,
          snapToSectionNotifier: snapToSectionNotifier,
        ),
      ),
    ).whenComplete(snapToSectionNotifier.dispose);
  }

  @override
  State<TeamMemberPermissionsSheet> createState() =>
      _TeamMemberPermissionsSheetState();
}

class _TeamMemberPermissionsSheetState
    extends State<TeamMemberPermissionsSheet> {
  static const List<_PermissionGroup> _permissionGroups = [
    _PermissionGroup(
      title: 'Manage Tasks',
      icon: Icons.task_alt_rounded,
      actions: [
        _PermissionAction(key: TeamPermissionKeys.tasksCreate, label: 'Create'),
        _PermissionAction(key: TeamPermissionKeys.tasksEdit, label: 'Edit'),
        _PermissionAction(key: TeamPermissionKeys.tasksDelete, label: 'Delete'),
        _PermissionAction(key: TeamPermissionKeys.tasksAssign, label: 'Assign'),
      ],
    ),
    _PermissionGroup(
      title: 'Manage Milestones',
      icon: Icons.flag_outlined,
      actions: [
        _PermissionAction(
          key: TeamPermissionKeys.milestonesCreate,
          label: 'Create',
        ),
        _PermissionAction(
          key: TeamPermissionKeys.milestonesEdit,
          label: 'Edit',
        ),
        _PermissionAction(
          key: TeamPermissionKeys.milestonesDelete,
          label: 'Delete',
        ),
      ],
    ),
    _PermissionGroup(
      title: 'Manage Meetings / Schedule',
      icon: Icons.calendar_month_outlined,
      actions: [
        _PermissionAction(
          key: TeamPermissionKeys.meetingsCreate,
          label: 'Create',
        ),
        _PermissionAction(
          key: TeamPermissionKeys.meetingsEdit,
          label: 'Edit',
        ),
        _PermissionAction(
          key: TeamPermissionKeys.meetingsDelete,
          label: 'Delete',
        ),
      ],
    ),
    _PermissionGroup(
      title: 'Manage Members',
      icon: Icons.manage_accounts_outlined,
      actions: [
        _PermissionAction(
          key: TeamPermissionKeys.membersKick,
          label: 'Kick Member',
        ),
        _PermissionAction(
          key: TeamPermissionKeys.membersPermissions,
          label: 'Edit Permissions',
        ),
      ],
    ),
    _PermissionGroup(
      title: 'Team Settings',
      icon: Icons.tune_rounded,
      actions: [
        _PermissionAction(
          key: TeamPermissionKeys.groupSettings,
          label: 'Edit Team Settings',
        ),
      ],
    ),
  ];

  late Map<String, bool> _initialPermissions;
  late Map<String, bool> _draftPermissions;
  final Set<String> _expandedPermissionGroups = {};
  bool _isSavingPermissions = false;

  static const Map<String, String> _editToDeleteKey = {
    TeamPermissionKeys.tasksEdit: TeamPermissionKeys.tasksDelete,
    TeamPermissionKeys.milestonesEdit: TeamPermissionKeys.milestonesDelete,
    TeamPermissionKeys.meetingsEdit: TeamPermissionKeys.meetingsDelete,
  };

  void _setPermissionValue(String key, bool value) {
    setState(() {
      _draftPermissions[key] = value;
      // Unchecking Edit automatically unchecks Delete in the same group.
      if (!value && _editToDeleteKey.containsKey(key)) {
        _draftPermissions[_editToDeleteKey[key]!] = false;
      }
      // Checking Delete requires Edit access, so enable paired Edit too.
      if (value) {
        for (final entry in _editToDeleteKey.entries) {
          if (entry.value == key) {
            _draftPermissions[entry.key] = true;
            break;
          }
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _initialPermissions = TeamPermissionKeys.normalize(
      widget.member.permissions,
      isLeader: widget.member.isLeader,
    );
    _draftPermissions = Map<String, bool>.from(_initialPermissions);
  }

  bool _permissionsUnchanged() {
    if (_draftPermissions.length != _initialPermissions.length) return false;
    for (final entry in _draftPermissions.entries) {
      if (_initialPermissions[entry.key] != entry.value) return false;
    }
    return true;
  }

  Future<void> _savePermissions() async {
    if (_isSavingPermissions) return;
    if (_permissionsUnchanged()) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isSavingPermissions = true);

    final updated = await TeamRepository().updateMemberPermissions(
      teamCodeOrId: widget.teamLookupKey,
      member: widget.member,
      permissions: _draftPermissions,
    );
    if (!mounted) return;
    setState(() => _isSavingPermissions = false);

    if (updated == null) {
      PopUpPemberitahuan.show(
        context,
        title: 'Failed to Update',
        message: 'Could not save permissions for ${widget.member.name}.',
        icon: Icons.error_outline_rounded,
        iconBgColor: PopUpPemberitahuan.negativeColor,
      );
      return;
    }

    Navigator.of(context).pop(updated);
    PopUpPemberitahuan.show(
      context,
      title: 'Permissions Updated',
      message: 'Updated access permissions for ${widget.member.name}.',
      icon: Icons.verified_user_outlined,
      iconBgColor: PopUpPemberitahuan.positiveColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    final isDesktopPopup = DesktopMobileFormPopupScope.isPopupContext(context);

    return Column(
      key: ValueKey('member_permissions_view_${member.id}'),
      mainAxisSize: isDesktopPopup ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (!isDesktopPopup) ...[
              IconButton(
                key: const ValueKey('member_permissions_back_btn'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: context.rIcon(20),
                ),
                onPressed: _isSavingPermissions
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 4),
            ],
            CircleAvatar(
              radius: 16,
              backgroundColor: member.avatarColor,
              child: Text(
                member.initials,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: context.rFont(13, min: 11.5, max: 15),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Member Permissions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: context.rFont(16, min: 14.5, max: 18),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFF8E95A5),
                      fontSize: context.rFont(12, min: 11, max: 13.5),
                      fontFamily: 'Inter',
                    ),
                  ),
                ],
              ),
            ),
            if (isDesktopPopup) ...[
              const SizedBox(width: 8),
              DesktopPopupCloseButton(
                key: const ValueKey('member_permissions_close_btn'),
                onClose: _isSavingPermissions
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
            ],
          ],
        ),
        SizedBox(height: context.rSpacing(8)),
        Flexible(
          fit: isDesktopPopup ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            controller: widget.scrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < _permissionGroups.length; i++) ...[
                  Container(
                    key: (widget.sectionKeys != null &&
                            i < widget.sectionKeys!.length)
                        ? widget.sectionKeys![i]
                        : null,
                    child: _buildPermissionSection(
                      context,
                      _permissionGroups[i],
                    ),
                  ),
                  if (i < _permissionGroups.length - 1)
                    const Divider(
                      height: 1,
                      thickness: 0.7,
                      color: Color(0xFF3B4150),
                    ),
                ],
              ],
            ),
          ),
        ),
        Column(
          key: widget.stickyFooterKey,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(
              height: 1,
              thickness: 0.8,
              color: Color(0xFF3B4150),
            ),
            SizedBox(height: context.rSpacing(12)),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                key: const ValueKey('save_member_permissions_btn'),
                onPressed: _isSavingPermissions ? null : _savePermissions,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isSavingPermissions) ...[
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      'Save Permissions',
                      style: TextStyle(
                        fontSize: context.rFont(14, min: 12.5, max: 15),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPermissionSection(
    BuildContext context,
    _PermissionGroup group,
  ) {
    final disableMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isExpanded = _expandedPermissionGroups.contains(group.title);
    final enabledCount = group.actions
        .where((a) => _draftPermissions[a.key] ?? false)
        .length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('perm_group_toggle_${group.title}'),
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              HapticFeedback.selectionClick();
              final wasExpanded = isExpanded;
              setState(() {
                if (wasExpanded) {
                  _expandedPermissionGroups.remove(group.title);
                } else {
                  _expandedPermissionGroups.add(group.title);
                }
              });

              // Only trigger snap expansion when opening a section; closing a
              // section already shrinks smoothly via AnimatedCrossFade + min size.
              if (!wasExpanded) {
                int targetIdx = _permissionGroups.length - 1;
                for (int i = _permissionGroups.length - 1; i >= 0; i--) {
                  if (_expandedPermissionGroups
                      .contains(_permissionGroups[i].title)) {
                    targetIdx = i;
                    break;
                  }
                }
                final notifier = widget.snapToSectionNotifier;
                if (notifier != null) {
                  notifier.value = null;
                  notifier.value = targetIdx;
                }
              }
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      group.icon,
                      size: context.rIcon(16),
                      color: isExpanded || enabledCount > 0
                          ? AppColors.primaryAccent
                          : const Color(0xFF8E95A5),
                    ),
                    SizedBox(width: context.rSpacing(8)),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              group.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: context.rFont(13.5, min: 12, max: 15),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(width: context.rSpacing(8)),
                          Text(
                            '$enabledCount/${group.actions.length}',
                            style: TextStyle(
                              color: enabledCount > 0
                                  ? AppColors.primaryAccent
                                  : const Color(0xFF8E95A5),
                              fontSize: context.rFont(11.5, min: 10, max: 13),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: context.rIcon(20),
                        color: isExpanded
                            ? AppColors.primaryAccent
                            : const Color(0xFF8E95A5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: disableMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          crossFadeState: isExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in group.actions)
                  _buildActionCheckboxRow(context, action),
              ],
            ),
          ),
          secondChild: const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }

  Widget _buildActionCheckboxRow(
    BuildContext context,
    _PermissionAction action,
  ) {
    final checked = _draftPermissions[action.key] ?? false;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('perm_checkbox_${action.key}'),
        onTap: _isSavingPermissions
            ? null
            : () {
                HapticFeedback.selectionClick();
                _setPermissionValue(action.key, !checked);
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.only(
              left: context.rSpacing(16),
              right: context.rSpacing(8),
              top: context.rSpacing(4),
              bottom: context.rSpacing(4),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    action.label,
                    style: TextStyle(
                      color: checked ? Colors.white : const Color(0xFFB4BAC8),
                      fontSize: context.rFont(13, min: 11.5, max: 14.5),
                      fontFamily: 'Inter',
                      fontWeight: checked ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                Checkbox(
                  value: checked,
                  activeColor: AppColors.primary,
                  checkColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF6B7280), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: _isSavingPermissions
                      ? null
                      : (val) {
                          HapticFeedback.selectionClick();
                          _setPermissionValue(action.key, val ?? false);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionGroup {
  final String title;
  final IconData icon;
  final List<_PermissionAction> actions;

  const _PermissionGroup({
    required this.title,
    required this.icon,
    required this.actions,
  });
}

class _PermissionAction {
  final String key;
  final String label;

  const _PermissionAction({
    required this.key,
    required this.label,
  });
}
