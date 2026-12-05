import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/session_logout_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/widgets/desktop_slide_drawer_pane.dart';
import '../../../core/widgets/unfocus_on_tap.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../auth/login_page.dart';
import '../dashboard/home_page.dart';
import '../profile/models/user_profile_model.dart';
import '../dashboard/widgets/desktop/desktop_sidebar.dart';
import '../dashboard/widgets/desktop/desktop_top_header.dart';
import '../dashboard/widgets/home_parallax_scroll.dart';
import '../schedule/models/schedule_model.dart';
import '../schedule/models/schedule_repository.dart';
import '../schedule/pop_up_konfirmasi_delete.dart';
import '../smart_system/models/course_rubric_repository.dart';
import '../smart_system/widgets/course_rubric_modals.dart';
import '../task/models/task_repository.dart';
import '../task/widgets/task_tag_picker.dart';
import 'create_task_team.dart';
import 'pop_up_create_meeting.dart';
import 'widgets/desktop/desktop_group_workspace_view.dart';
import 'widgets/desktop/desktop_team_meeting_modal.dart';
import 'widgets/desktop/desktop_team_task_modal.dart';
import 'widgets/pop_up_create_milestone.dart';
import 'widgets/team_dashboard_header.dart';
import 'widgets/team_members_sheet.dart';
import 'widgets/team_milestones_section.dart';
import 'widgets/team_schedule_section.dart';
import 'widgets/team_settings_sheet.dart';
import 'widgets/team_task_card.dart';
import 'models/team_repository.dart';
import 'models/team_task_repository.dart';

export 'models/team_task_model.dart';

/// Aliases for backward compatibility with Figma export & routes
typedef DashboardKelompok = DashboardTeamPage;
typedef DashboardTeamPageAlias = DashboardTeamPage;

/// Which inline right slide drawer is currently active on Desktop Group Workspace.
enum DesktopTeamDrawerMode { none, createTask, createMeeting }

/// Standalone & embedded Team Dashboard Page
class DashboardTeamPage extends StatefulWidget {
  final String userName;
  final String teamName;
  final String teamCode;
  final String? teamId;
  final String searchQuery;
  final List<Color> memberColors;
  final bool isStandalone;
  final VoidCallback? onBack;
  final DesktopTeamDrawerMode? desktopDrawerMode;
  final ValueChanged<DesktopTeamDrawerMode>? onDesktopDrawerModeChanged;

  const DashboardTeamPage({
    super.key,
    this.userName = 'Jarvis',
    this.teamName = 'Kelompok IMPAL',
    this.teamCode = '7X29',
    this.teamId,
    this.searchQuery = '',
    this.memberColors = const [
      Color(0xFFF3A683),
      Color(0xFF786FA6),
      Color(0xFF63CDDA),
      Color(0xFFE77F67),
      Color(0xFF778BEB),
    ],
    this.isStandalone = true,
    this.onBack,
    this.desktopDrawerMode,
    this.onDesktopDrawerModeChanged,
  });

  @override
  State<DashboardTeamPage> createState() => DashboardTeamPageState();
}

class DashboardTeamPageState extends State<DashboardTeamPage>
    with WidgetsBindingObserver {
  Future<void> openCreateTask() => _openCreateTaskPage();

  Future<void> openCreateMeeting() => _openCreateMeeting();

  Future<void> openCreateMilestone() => _openCreateMilestone();
  final int _currentTab = 2; // Team tab active by default
  final TeamTaskRepository _teamTaskRepository = TeamTaskRepository();
  final ScrollController _scrollController = ScrollController();
  final ScrollController _milestonesScrollController = ScrollController();
  bool _assignedToMeOnly = false;
  bool _isCompletedExpanded = false;
  List<String> _selectedTags = [];
  final TextEditingController _taskSearchController = TextEditingController();
  final FocusNode _taskSearchFocusNode = FocusNode();
  String _taskSearchQuery = '';
  bool _isTaskSearchExpanded = false;
  bool _isSidebarCollapsed = false;
  DesktopTeamDrawerMode _desktopDrawerMode = DesktopTeamDrawerMode.none;
  String _standaloneSearchQuery = '';
  String? _selectedMilestoneId;
  List<TeamMemberModel> _teamMembers = [];
  final GlobalKey _firstActiveMilestoneKey = GlobalKey();
  final GlobalKey _desktopFirstActiveMilestoneKey = GlobalKey();
  bool _hasAutoScrolled = false;
  Timer? _autoScrollTimer;
  bool _isSyncingMembers = false;
  late String _currentTeamName;
  String _currentTeamDescription = '';

  String get _teamLookupKey =>
      (widget.teamId != null && widget.teamId!.isNotEmpty)
          ? widget.teamId!
          : (widget.teamCode.isNotEmpty ? widget.teamCode : widget.teamName);

  void _toggleMilestoneSelection(String milestoneId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedMilestoneId == milestoneId) {
        _selectedMilestoneId = null; // Toggle off: show all tasks!
      } else {
        _selectedMilestoneId = milestoneId; // Filter to this milestone!
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _currentTeamName = widget.teamName;
    final matchedTeam = TeamRepository()
        .teams
        .where((t) =>
            t.id == _teamLookupKey ||
            (t.inviteCode != null &&
                t.inviteCode!.toLowerCase() == _teamLookupKey.toLowerCase()) ||
            t.name.toLowerCase() == widget.teamName.toLowerCase())
        .firstOrNull;
    _currentTeamDescription = matchedTeam?.description ?? '';
    WidgetsBinding.instance.addObserver(this);
    ScheduleRepository().init();
    _teamTaskRepository.init();
    _teamTaskRepository.addListener(_onRepositoryChanged);
    _teamTaskRepository.permissionErrorNotifier
        .addListener(_onPermissionError);
    _teamTaskRepository.fetchMeetingsFromApi(_teamLookupKey, targetTeamName: widget.teamName);
    _teamTaskRepository.fetchMilestonesFromApi(_teamLookupKey);
    _teamTaskRepository.fetchTasksFromApi(_teamLookupKey);
    _teamMembers = TeamRepository().getCachedMembers(
      _teamLookupKey,
      fallbackUserName: widget.userName,
    );
    _syncTeamMembers();
    _triggerAutoScroll();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncTeamMembers();
    }
  }

  Future<void> _syncTeamMembers() async {
    if (_isSyncingMembers) return;
    _isSyncingMembers = true;
    try {
      final members = await TeamRepository()
          .fetchGroupMembers(
            _teamLookupKey,
            fallbackUserName: widget.userName,
          )
          .timeout(const Duration(seconds: 3));
      if (mounted) {
        final matchedTeam = TeamRepository()
            .teams
            .where((t) =>
                t.id == _teamLookupKey ||
                (t.inviteCode != null &&
                    t.inviteCode!.toLowerCase() ==
                        _teamLookupKey.toLowerCase()) ||
                t.name.toLowerCase() == _currentTeamName.toLowerCase())
            .firstOrNull;
        setState(() {
          if (members.isNotEmpty) {
            _teamMembers = members;
          }
          if (matchedTeam != null) {
            _currentTeamName = matchedTeam.name;
            _currentTeamDescription = matchedTeam.description ?? '';
          }
        });
      }
    } catch (_) {
      // Keep cached members on timeout/offline.
    } finally {
      _isSyncingMembers = false;
    }
  }

  void _onPermissionError() {
    final msg = _teamTaskRepository.permissionErrorNotifier.value;
    if (msg == null || !mounted) return;
    _teamTaskRepository.permissionErrorNotifier.value = null;
    _syncTeamMembers();
    PopUpPemberitahuan.warning(
      context,
      title: 'Permission Denied',
      message: msg,
    );
  }

  @override
  void didUpdateWidget(covariant DashboardTeamPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teamCode != widget.teamCode || oldWidget.teamId != widget.teamId) {
      _desktopDrawerMode = DesktopTeamDrawerMode.none;
      _teamTaskRepository.fetchMeetingsFromApi(_teamLookupKey, targetTeamName: widget.teamName);
      _teamTaskRepository.fetchMilestonesFromApi(_teamLookupKey);
      _teamTaskRepository.fetchTasksFromApi(_teamLookupKey);
      _teamMembers = TeamRepository().getCachedMembers(
        _teamLookupKey,
        fallbackUserName: widget.userName,
      );
      TeamRepository().fetchGroupMembers(
        _teamLookupKey,
        fallbackUserName: widget.userName,
      ).then((members) {
        if (mounted && members.isNotEmpty) {
          setState(() => _teamMembers = members);
        }
      });
    }
  }

  void _onRepositoryChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _teamTaskRepository.permissionErrorNotifier
        .removeListener(_onPermissionError);
    _teamTaskRepository.removeListener(_onRepositoryChanged);
    _scrollController.dispose();
    _milestonesScrollController.dispose();
    _taskSearchController.dispose();
    _taskSearchFocusNode.dispose();
    super.dispose();
  }

  void _triggerAutoScroll() {
    if (_hasAutoScrolled) return;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer(const Duration(milliseconds: 240), () {
      if (!mounted || _hasAutoScrolled || context.isDesktop) return;
      _hasAutoScrolled = true;
      // Auto-scroll horizontal milestone bar to first active milestone
      // so completed milestones remain to the left and user scrolls left to see them
      if (_firstActiveMilestoneKey.currentContext != null) {
        final milestones = _teamTaskRepository.getMilestones(_teamLookupKey);
        final allTasks = _teamTaskRepository.getTasks(_teamLookupKey);
        final hasCompleted = milestones.any((m) => m.isAllCompleted(allTasks));
        if (hasCompleted) {
          Scrollable.ensureVisible(
            _firstActiveMilestoneKey.currentContext!,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            alignment: 0.0,
          );
        }
      }
    });
  }

  TeamMemberModel? get _currentMember {
    if (_teamMembers.isEmpty) return null;
    final profile = UserProfileRepository().profile;
    final myEmail = profile.email.trim().toLowerCase();
    final myName = (widget.userName.trim().isNotEmpty
            ? widget.userName
            : profile.fullName)
        .trim()
        .toLowerCase();

    for (final m in _teamMembers) {
      if (myEmail.isNotEmpty && m.email.trim().toLowerCase() == myEmail) {
        return m;
      }
      if (myName.isNotEmpty && m.name.trim().toLowerCase() == myName) {
        return m;
      }
    }
    return null;
  }

  bool get _isCurrentUserLeader => _currentMember?.isLeader ?? false;

  bool _hasPermission(String key) {
    final me = _currentMember;
    if (me == null) return true;
    return me.hasPermission(key);
  }

  bool _requireUiPermission(String key, String actionLabel) {
    if (_hasPermission(key)) return true;
    PopUpPemberitahuan.warning(
      context,
      title: 'Permission Denied',
      message: 'You do not have permission to $actionLabel.',
    );
    return false;
  }

  Future<bool> _ensureFreshPermission(String key, String actionLabel) async {
    // Check cached permission synchronously for instant (0ms) navigation,
    // and refresh member permissions in the background.
    final allowed = _requireUiPermission(key, actionLabel);
    unawaited(_syncTeamMembers());
    return allowed;
  }

  bool _isAssignedToCurrentUser(TeamTaskModel task) {
    final userLower = widget.userName.toLowerCase();
    final assignedLower = task.assignedTo.toLowerCase();
    if (assignedLower.contains(userLower)) return true;
    if (userLower == 'jarvis' &&
        (assignedLower.contains('yoga') || assignedLower.contains('jarvis'))) {
      return true;
    }
    final parts = userLower.split(' ').where((s) => s.length > 2);
    for (final p in parts) {
      if (assignedLower.contains(p)) return true;
    }
    return false;
  }

  DesktopTeamDrawerMode get _effectiveDrawerMode =>
      widget.desktopDrawerMode ?? _desktopDrawerMode;

  void _setDrawerMode(DesktopTeamDrawerMode next) {
    if (widget.onDesktopDrawerModeChanged != null) {
      widget.onDesktopDrawerModeChanged!(next);
      return;
    }
    if (mounted) {
      setState(() => _desktopDrawerMode = next);
    }
  }

  Future<void> _openCreateMeeting() async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.meetingsCreate, 'create team meetings')) {
      return;
    }
    if (!mounted) return;
    final result = await PopUpCreateMeeting.show(
      context,
      teamName: widget.teamName,
      showTeamMeetingOption: false,
    );
    if (result != null && mounted) {
      _teamTaskRepository.fetchMeetingsFromApi(_teamLookupKey, targetTeamName: widget.teamName);
    }
  }

  Future<void> _openEditSchedule(ScheduleModel schedule) async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.meetingsEdit, 'edit team meetings')) {
      return;
    }
    if (!mounted) return;
    final result = await PopUpCreateMeeting.showEdit(
      context,
      schedule: schedule,
      teamName: widget.teamName,
      showTeamMeetingOption: false,
      canDelete: _hasPermission(TeamPermissionKeys.meetingsDelete),
    );
    if (result != null && mounted) {
      _teamTaskRepository.fetchMeetingsFromApi(_teamLookupKey, targetTeamName: widget.teamName);
    }
  }

  Future<void> _deleteSchedule(ScheduleModel item) async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.meetingsDelete, 'delete team meetings')) {
      return;
    }
    if (!mounted) return;
    final isMeeting = item.type.toLowerCase() == 'meeting';
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: isMeeting ? 'Delete Meeting?' : 'Delete Schedule?',
      message: isMeeting
          ? 'Are you sure you want to delete this meeting? This action cannot be undone.'
          : 'Are you sure you want to delete this schedule? This action cannot be undone.',
    );
    if (confirmed == true) {
      if (isMeeting) {
        await _teamTaskRepository.deleteMeeting(_teamLookupKey, item.id);
      } else {
        await ScheduleRepository().deleteSchedule(item.id);
      }
      if (mounted) {
        if (isMeeting) {
          PopUpPemberitahuan.meetingDeleted(context);
        } else {
          PopUpPemberitahuan.scheduleDeleted(context);
        }
      }
    }
  }

  void _toggleScheduleAlert(ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
    final isMeeting = updated.type.toLowerCase() == 'meeting';
    if (isMeeting) {
      _teamTaskRepository.updateMeeting(_teamLookupKey, updated);
    }
    ScheduleRepository().updateSchedule(updated);
    PopUpPemberitahuan.show(
      context,
      title: updated.isAlertEnabled ? 'Schedule Alert Active' : 'Schedule Alert Muted',
      message: updated.isAlertEnabled
          ? 'Reminders enabled for "${updated.title}".'
          : 'Reminders muted for "${updated.title}".',
      icon: updated.isAlertEnabled
          ? Icons.notifications_active_rounded
          : Icons.notifications_off_outlined,
      iconBgColor: updated.isAlertEnabled
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.neutralColor,
    );
  }

  Future<void> _openCreateTaskPage() async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.tasksCreate, 'create team tasks')) {
      return;
    }
    if (!mounted) return;
    if (context.isDesktop) {
      final result = await DesktopTeamTaskModal.show(
        context,
        teamCode: _teamLookupKey,
        teamName: widget.teamName,
        userName: widget.userName,
        groupMembers: _teamMembers,
        onTaskCreated: (task) {
          _teamTaskRepository.addTask(_teamLookupKey, task);
        },
      );
      if (result != null && mounted) {
        if (!_teamTaskRepository
            .getTasks(_teamLookupKey)
            .any((t) => t.id == result.id)) {
          _teamTaskRepository.addTask(_teamLookupKey, result);
        }
      }
      return;
    }
    final result = await Navigator.of(context).push<TeamTaskModel>(
      MaterialPageRoute(
        builder: (_) => CreateTaskTeamPage(
          userName: widget.userName,
          teamCode: _teamLookupKey,
          teamName: widget.teamName,
          groupMembers: _teamMembers,
          onTaskCreated: (task) {
            _teamTaskRepository.addTask(_teamLookupKey, task);
          },
        ),
      ),
    );
    if (result != null && mounted) {
      if (!_teamTaskRepository
          .getTasks(_teamLookupKey)
          .any((t) => t.id == result.id)) {
        _teamTaskRepository.addTask(_teamLookupKey, result);
      }
    }
  }

  Future<void> _openEditTaskPage(TeamTaskModel task) async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.tasksEdit, 'edit team tasks')) {
      return;
    }
    if (!mounted) return;
    if (context.isDesktop) {
      await DesktopTeamTaskModal.show(
        context,
        existingTask: task,
        teamCode: _teamLookupKey,
        teamName: widget.teamName,
        userName: widget.userName,
        groupMembers: _teamMembers,
        canDelete: _hasPermission(TeamPermissionKeys.tasksDelete),
        onTaskUpdated: (updatedTask) {
          _teamTaskRepository.updateTask(_teamLookupKey, updatedTask);
        },
      );
      return;
    }
    final result = await Navigator.of(context).push<TeamTaskModel>(
      MaterialPageRoute(
        builder: (_) => CreateTaskTeamPage(
          existingTask: task,
          userName: widget.userName,
          teamCode: _teamLookupKey,
          teamName: widget.teamName,
          groupMembers: _teamMembers,
          canDelete: _hasPermission(TeamPermissionKeys.tasksDelete),
          onTaskUpdated: (updatedTask) {
            _teamTaskRepository.updateTask(_teamLookupKey, updatedTask);
          },
        ),
      ),
    );
    if (result != null && mounted) {
      _teamTaskRepository.updateTask(_teamLookupKey, result);
    }
  }

  Future<void> _openCreateMilestone() async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.milestonesCreate, 'create milestones')) {
      return;
    }
    if (!mounted) return;
    await PopUpCreateMilestone.show(
      context,
      teamCode: _teamLookupKey,
    );
  }

  Future<void> _openEditMilestone(TeamMilestoneModel milestone) async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.milestonesEdit, 'edit milestones')) {
      return;
    }
    if (!mounted) return;
    await PopUpCreateMilestone.show(
      context,
      teamCode: _teamLookupKey,
      existingMilestone: milestone,
      canDelete: _hasPermission(TeamPermissionKeys.milestonesDelete),
    );
  }

  Future<void> _deleteMilestone(TeamMilestoneModel milestone) async {
    if (!await _ensureFreshPermission(
        TeamPermissionKeys.milestonesDelete, 'delete milestones')) {
      return;
    }
    if (!mounted) return;
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Milestone?',
      message:
          'Are you sure you want to delete "${milestone.title}"? Member tasks will remain in the dashboard.',
    );
    if (confirmed == true && mounted) {
      _teamTaskRepository.deleteMilestone(_teamLookupKey, milestone.id);
      if (widget.teamCode.isNotEmpty && widget.teamCode != _teamLookupKey) {
        _teamTaskRepository.deleteMilestone(widget.teamCode, milestone.id);
      }
      PopUpPemberitahuan.milestoneDeleted(context, title: milestone.title);
    }
  }

  Future<void> _showGroupSettingsSheet() async {
    final matchedTeam = TeamRepository()
        .teams
        .where((t) =>
            t.id == _teamLookupKey ||
            (t.inviteCode != null &&
                t.inviteCode!.toLowerCase() == _teamLookupKey.toLowerCase()) ||
            t.name.toLowerCase() == _currentTeamName.toLowerCase())
        .firstOrNull;
    final inviteCode = matchedTeam?.inviteCode ??
        (widget.teamCode.isNotEmpty ? widget.teamCode : '');
    final description =
        _currentTeamDescription.isNotEmpty
            ? _currentTeamDescription
            : (matchedTeam?.description ?? '');

    await TeamSettingsBottomSheet.show(
      context,
      teamLookupKey: _teamLookupKey,
      teamName: _currentTeamName,
      inviteCode: inviteCode,
      initialDescription: description,
      isLeader: _isCurrentUserLeader,
      memberCount: _teamMembers.length,
      onGroupUpdated: (updated) {
        if (!mounted) return;
        setState(() {
          _currentTeamName = updated.name;
          _currentTeamDescription = updated.description;
        });
      },
      onOpenMembers: _showTeamMembersModal,
      onGroupExited: () {
        if (!mounted) return;
        if (widget.onBack != null) {
          widget.onBack!();
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    if (context.isDesktop) {
      final matchedInviteTeam = TeamRepository()
          .teams
          .where((t) =>
              t.id == _teamLookupKey ||
              (t.inviteCode != null &&
                  t.inviteCode!.toLowerCase() == _teamLookupKey.toLowerCase()) ||
              t.name.toLowerCase() == widget.teamName.toLowerCase())
          .firstOrNull;
      final resolvedInviteCode = (matchedInviteTeam?.inviteCode != null &&
              matchedInviteTeam!.inviteCode!.trim().isNotEmpty)
          ? matchedInviteTeam.inviteCode!.trim()
          : (widget.teamCode.trim().isNotEmpty &&
                  widget.teamCode.trim() != widget.teamId?.trim()
              ? widget.teamCode.trim()
              : '');

      final desktopWorkspaceBody = DesktopGroupWorkspaceView(
        userName: widget.userName,
        teamName: _currentTeamName,
        teamCode: _teamLookupKey,
        inviteCode: resolvedInviteCode,
        groupMembers: _teamMembers,
        searchQuery: widget.isStandalone
            ? _standaloneSearchQuery
            : widget.searchQuery,
        memberColors: _teamMembers.length > 1
            ? _teamMembers.map((m) => m.avatarColor).toList()
            : (widget.memberColors.length > 1
                ? widget.memberColors
                : (_teamMembers.isNotEmpty
                    ? _teamMembers.map((m) => m.avatarColor).toList()
                    : widget.memberColors)),
        milestones: _teamTaskRepository.getMilestones(_teamLookupKey),
        allTasks: _teamTaskRepository.getTasks(_teamLookupKey),
        selectedMilestoneId: _selectedMilestoneId,
        assignedToMeOnly: _assignedToMeOnly,
        scrollController: _scrollController,
        milestonesScrollController: _milestonesScrollController,
        firstActiveMilestoneKey: _desktopFirstActiveMilestoneKey,
        onMilestoneSelected: _toggleMilestoneSelection,
        onAddMilestone: _openCreateMilestone,
        onEditMilestone: _openEditMilestone,
        onDeleteMilestone: _deleteMilestone,
        onAssignedToMeChanged: (val) =>
            setState(() => _assignedToMeOnly = val),
        onCreateMeeting: _openCreateMeeting,
        onCreateTask: _openCreateTaskPage,
        onEditTask: _openEditTaskPage,
        onToggleTaskCompletion: _handleTaskToggleCompletion,
        onEditSchedule: _openEditSchedule,
        onDeleteSchedule: _deleteSchedule,
        onMembersTap: _showTeamMembersModal,
        onSettingsTap: _hasPermission(TeamPermissionKeys.groupSettings)
            ? _showGroupSettingsSheet
            : null,
        isAssignedToCurrentUser: _isAssignedToCurrentUser,
        meetings: _teamTaskRepository.getMeetings(_teamLookupKey),
        isCurrentUserLeader: _isCurrentUserLeader,
        onBackToTeamList: widget.onBack,
      );

      final drawerMode = _effectiveDrawerMode;
      final Widget? activeDrawer = switch (drawerMode) {
        DesktopTeamDrawerMode.createTask => DesktopTeamTaskModal(
            key: const ValueKey('desktop_team_task_slide_drawer'),
            teamCode: _teamLookupKey,
            teamName: widget.teamName,
            userName: widget.userName,
            groupMembers: _teamMembers,
            embeddedPanel: true,
            onClose: () => _setDrawerMode(DesktopTeamDrawerMode.none),
            onTaskCreated: (task) {
              _teamTaskRepository.addTask(_teamLookupKey, task);
              _setDrawerMode(DesktopTeamDrawerMode.none);
            },
          ),
        DesktopTeamDrawerMode.createMeeting => DesktopTeamMeetingModal(
            key: const ValueKey('desktop_team_meeting_slide_drawer'),
            teamName: widget.teamName,
            showTeamMeetingOption: false,
            embeddedPanel: true,
            onClose: () => _setDrawerMode(DesktopTeamDrawerMode.none),
            onCreated: (_) {
              _setDrawerMode(DesktopTeamDrawerMode.none);
              _teamTaskRepository.fetchMeetingsFromApi(_teamLookupKey, targetTeamName: widget.teamName);
            },
          ),
        DesktopTeamDrawerMode.none => null,
      };

      final workspaceWithDrawer = DesktopSlideDrawerPane(
        isOpen: drawerMode != DesktopTeamDrawerMode.none,
        content: desktopWorkspaceBody,
        drawer: activeDrawer,
      );

      if (!widget.isStandalone) {
        return workspaceWithDrawer;
      }

      return _buildStandaloneDesktopShell(context, workspaceWithDrawer);
    }

    final dashboardScrollContent = ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          _syncTeamMembers(),
          _teamTaskRepository.fetchMeetingsFromApi(
            _teamLookupKey,
            targetTeamName: _currentTeamName,
          ),
          _teamTaskRepository.fetchMilestonesFromApi(_teamLookupKey),
          _teamTaskRepository.fetchTasksFromApi(_teamLookupKey),
        ]);
        if (mounted) setState(() {});
      },
      child: HomeParallaxScroll(
        scrollViewKey: const ValueKey('team_dashboard_scroll_view'),
      parallaxLayerKey: const ValueKey('team_dashboard_schedule_parallax_layer'),
      foregroundSheetKey: const ValueKey('team_dashboard_foreground_sheet'),
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      header: TeamDashboardHeader(
        userName: widget.userName,
        teamName: _currentTeamName,
        teamCode: widget.teamCode,
        members: _teamMembers,
        memberColors: _teamMembers.length > 1
            ? _teamMembers.map((m) => m.avatarColor).toList()
            : (widget.memberColors.length > 1
                ? widget.memberColors
                : (_teamMembers.isNotEmpty
                    ? _teamMembers.map((m) => m.avatarColor).toList()
                    : widget.memberColors)),
        showBackButton: Navigator.of(context).canPop() || widget.onBack != null,
        onBack: widget.onBack,
        onMembersTap: _showTeamMembersModal,
        onGroupTap: _hasPermission(TeamPermissionKeys.groupSettings)
            ? _showGroupSettingsSheet
            : null,
      ),
      scheduleSection: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMobileTeamRubricSyncBanner(context),
          TeamScheduleSection(
            isDashboard: true,
            horizontalPadding: 20.0,
            teamName: widget.teamName,
            teamCode: _teamLookupKey,
            meetings: _teamTaskRepository.getMeetings(_teamLookupKey),
            dashboardTrailing: _buildTeamCodeBadge(context),
            onActionTap: _openCreateMeeting,
            onEditSchedule: _openEditSchedule,
            onDeleteSchedule: _deleteSchedule,
            onToggleAlert: _toggleScheduleAlert,
          ),
        ],
      ),
      ongoingSlivers: _buildOngoingSlivers(context),
    ),
    );

    // If embedded inside HomePage shell, return scroll content directly
    // to prevent duplicate Scaffolds, SafeAreas, and BottomNavBars
    if (!widget.isStandalone) {
      return dashboardScrollContent;
    }

    final scaffoldContent = Stack(
      children: [
        dashboardScrollContent,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ImpalBottomNavBar(
            currentTab: _currentTab,
            userName: widget.userName,
            onTabSelected: _onTabSelected,
            onTeamDashboardAddTaskTap: _openCreateTaskPage,
            onTeamDashboardCreateMeetingTap: _openCreateMeeting,
            onTeamDashboardCreateMilestoneTap: _openCreateMilestone,
          ),
        ),
      ],
    );

    if (isMobile) {
      return Scaffold(
        backgroundColor: const Color(0xFF282D37),
        body: SafeArea(top: true, bottom: false, child: scaffoldContent),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E222B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410, maxHeight: 844),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF282D37),
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 50,
                      offset: Offset(0, 25),
                      spreadRadius: -12,
                    ),
                  ],
                ),
                child: scaffoldContent,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _navigateStandaloneToTab(int tabIndex) {
    if (tabIndex == 2 && widget.onBack != null) {
      widget.onBack!();
      return;
    }
    if (tabIndex == 2 && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomePage(
          userName: widget.userName,
          initialTab: tabIndex,
        ),
      ),
      (route) => false,
    );
  }

  void _showStandaloneLogoutDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Sign Out',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: 'Inter',
          ),
        ),
        content: const Text(
          'Are you sure you want to log out of your account?',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 14,
            fontFamily: 'Inter',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await SessionLogoutService.logout();
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  AuthFadeRoute(page: const Login()),
                );
              }
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandaloneDesktopShell(
    BuildContext context,
    Widget workspaceBody,
  ) {
    final pendingTaskCount =
        TaskRepository().tasks.where((t) => !t.isCompleted).length;
    final scheduleCount = ScheduleRepository().schedulesNotifier.value.length;

    return UnfocusOnTap(
      child: Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: Row(
          children: [
            DesktopSidebar(
              activeDestination: DesktopNavDestination.teamMembers,
              isCollapsed: _isSidebarCollapsed,
              onToggleCollapse: () {
                setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
              },
              onDestinationSelected: (destination) {
                switch (destination) {
                  case DesktopNavDestination.dashboard:
                    _navigateStandaloneToTab(0);
                  case DesktopNavDestination.tasks:
                    _navigateStandaloneToTab(1);
                  case DesktopNavDestination.teamMembers:
                    _navigateStandaloneToTab(2);
                  case DesktopNavDestination.schedule:
                    _navigateStandaloneToTab(3);
                  case DesktopNavDestination.smartPriority:
                    _navigateStandaloneToTab(5);
                  case DesktopNavDestination.notifications:
                    _navigateStandaloneToTab(6);
                }
              },
              userName: widget.userName,
              scheduleCount: scheduleCount,
              pendingTaskCount: pendingTaskCount,
              onProfileTap: () => _navigateStandaloneToTab(4),
              onLogoutTap: _showStandaloneLogoutDialog,
            ),
            Expanded(
              child: Column(
                children: [
                  DesktopTopHeader(
                    breadcrumbParent: 'Team Members',
                    onBreadcrumbParentTap: () => _navigateStandaloneToTab(2),
                    title: _currentTeamName,
                    subtitle:
                        'Implementasi & Pengujian Perangkat Lunak • SIF-45-02',
                    searchQuery: _standaloneSearchQuery,
                    searchHint: 'Search tasks in workspace...',
                    searchBgColor: AppColors.bgSidebar,
                    showLeadingSearchIcon: true,
                    showShortcutHint: false,
                    showNotificationBell: true,
                    horizontalPadding:
                        context.screenWidth < 1200 ? 24 : 32,
                    addButtonLabel: '+ Create Task',
                    addButtonColor: AppColors.primaryAccent,
                    addButtonKey: const ValueKey('dashboard_create_task_button'),
                    onSearchChanged: (value) {
                      setState(() => _standaloneSearchQuery = value);
                    },
                    onAddTaskTap: _openCreateTaskPage,
                  ),
                  Expanded(child: workspaceBody),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTeamMembersModal() {
    final currentModalMembers = _teamMembers.isNotEmpty
        ? _teamMembers
        : TeamRepository().getCachedMembers(
            _teamLookupKey,
            fallbackUserName: widget.userName,
          );

    TeamMembersSheet.show(
      context,
      teamLookupKey: _teamLookupKey,
      currentUserName: widget.userName,
      initialMembers: currentModalMembers,
      onMembersChanged: (updated) {
        if (!mounted) return;
        setState(() => _teamMembers = updated);
      },
      onGroupLeft: () {
        if (!mounted) return;
        if (widget.onBack != null) {
          widget.onBack!();
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
    );
  }

  Future<void> _copyTeamCode(BuildContext context) async {
    HapticFeedback.lightImpact();
    PopUpPemberitahuan.codeCopied(context, code: widget.teamCode);
    try {
      await Clipboard.setData(ClipboardData(text: widget.teamCode));
    } catch (_) {}
  }

  Widget _buildTeamCodeBadge(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('team_dashboard_copy_code_button'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _copyTeamCode(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.bgPrimary,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppColors.primary,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.copy_rounded,
              color: AppColors.primary,
              size: 12,
            ),
            const SizedBox(width: 5),
            Text(
              widget.teamCode,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 11.5,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileTeamRubricSyncBanner(BuildContext context) {
    if (!_isCurrentUserLeader) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: CourseRubricRepository(),
      builder: (context, _) {
        final linked = CourseRubricRepository().getLinkedRubricForTeam(
          teamId: _teamLookupKey,
          teamName: widget.teamName,
        );
        if (linked != null) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Material(
            color: const Color(0xFF323846),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const ValueKey('mobile_team_sync_rubric_btn'),
              onTap: () => AssignRubricToTeamDialog.showForTeam(
                context,
                teamId: _teamLookupKey,
                teamName: widget.teamName,
              ),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF3B4150)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.grading_rounded,
                      size: 18,
                      color: AppColors.primaryAccent,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Link Course Grading Rubric',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Assign',
                      style: TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAssigneeFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.16)
                : AppColors.bgCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? AppColors.primaryAccent : AppColors.textMuted,
              fontSize: context.rFont(12, min: 11, max: 13),
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  void _handleTaskToggleCompletion(
    TeamTaskModel task, {
    bool suppressSingleCompletionPopup = false,
  }) {
    HapticFeedback.lightImpact();
    final willComplete = !task.isDone;
    _teamTaskRepository.toggleTaskCompletion(
      teamCode: _teamLookupKey,
      taskId: task.id,
    );
    if (!mounted) return;
    if (willComplete) {
      final allDone =
          _teamTaskRepository.areAllTasksCompleted(_teamLookupKey);
      if (allDone) {
        PopUpPemberitahuan.show(
          context,
          title: 'All Team Tasks Completed! 🎉',
          message:
              'All tasks in this dashboard are finished. Team Project is now marked completed!',
          icon: Icons.celebration_rounded,
          iconBgColor: const Color(0xFF10B981),
        );
      } else if (!suppressSingleCompletionPopup) {
        PopUpPemberitahuan.taskCompleted(context, taskName: task.title);
      }
    } else {
      PopUpPemberitahuan.taskReopened(context, taskName: task.title);
    }
  }

  List<Widget> _buildOngoingSlivers(BuildContext context) {
    final allTasks = _teamTaskRepository.getTasks(_teamLookupKey);
    final milestones = _teamTaskRepository.getMilestones(_teamLookupKey);

    final selectedMilestone = _selectedMilestoneId != null
        ? milestones.where((m) => m.id == _selectedMilestoneId).firstOrNull
        : null;

    final targetTasks = selectedMilestone != null
        ? selectedMilestone.getMemberTasks(allTasks)
        : allTasks;

    final usedTagLabels = <String>{
      for (final t in targetTasks)
        for (final tag in t.tags)
          if (tag.label.trim().isNotEmpty) tag.label.trim().toLowerCase(),
    };

    var filtered = _assignedToMeOnly
        ? targetTasks.where(_isAssignedToCurrentUser).toList()
        : targetTasks;

    if (_selectedTags.isNotEmpty) {
      final selectedLower =
          _selectedTags.map((e) => e.trim().toLowerCase()).toSet();
      filtered = filtered
          .where(
            (t) => t.tags.any(
              (tag) => selectedLower.contains(tag.label.trim().toLowerCase()),
            ),
          )
          .toList();
    }

    if (_taskSearchQuery.trim().isNotEmpty) {
      filtered = filtered
          .where(
            (t) => IconExpandSearchToolbar.matchesQuery(
              query: _taskSearchQuery,
              title: t.title,
              leadingField: t.assignedTo,
              prefixTags: t.tags.map((tag) => tag.label).toList(),
              substringFields: [t.description ?? ''],
            ),
          )
          .toList();
    }

    final completed = filtered.where((t) => t.isDone).toList();
    final active = filtered.where((t) => !t.isDone).toList();
    active.sort(TeamTaskModel.compareTeamTaskDeadlines);
    final firstActiveId = active.map((t) => t.id).firstOrNull;
    final hasTagFilter = _selectedTags.isNotEmpty;

    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamMilestonesSection(
              milestones: milestones,
              allTasks: allTasks,
              selectedMilestoneId: _selectedMilestoneId,
              onMilestoneSelected: _toggleMilestoneSelection,
              onAddMilestone: _openCreateMilestone,
              onEditMilestone: _openEditMilestone,
              onDeleteMilestone: _deleteMilestone,
              scrollController: _milestonesScrollController,
              firstActiveMilestoneKey: _firstActiveMilestoneKey,
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) => IconExpandSearchToolbar(
                maxWidth: constraints.maxWidth,
                height: 36,
                collapsedSize: 36,
                expandedHeight: 40,
                isExpanded: _isTaskSearchExpanded,
                focusNode: _taskSearchFocusNode,
                controller: _taskSearchController,
                hintText: 'Search team tasks...',
                expandButtonKey: const ValueKey('team_task_search_expand_btn'),
                expandedBoxKey:
                    const ValueKey('team_task_toolbar_search_expanded'),
                textFieldKey: const ValueKey('team_task_search_bar'),
                clearButtonKey: const ValueKey('team_task_search_clear_btn'),
                collapseButtonKey:
                    const ValueKey('team_task_search_collapse_btn'),
                onExpand: () => setState(() => _isTaskSearchExpanded = true),
                onCollapse: () {
                  _taskSearchFocusNode.unfocus();
                  _taskSearchController.clear();
                  setState(() {
                    _taskSearchQuery = '';
                    _isTaskSearchExpanded = false;
                  });
                },
                onQueryChanged: (q) => setState(() => _taskSearchQuery = q),
                leadingToolbar: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 26),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Team Task',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textWhite,
                        fontSize: context.rFont(18, min: 16, max: 20),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TagFilterStrip(
              selectedTags: _selectedTags,
              onSelectedTagsChanged: (tags) {
                setState(() => _selectedTags = tags);
              },
              scrollable: true,
              visibleTagLabels: usedTagLabels,
              leadingChips: [
                _buildAssigneeFilterChip(
                  'All',
                  !_assignedToMeOnly && !hasTagFilter,
                  () => setState(() {
                    _assignedToMeOnly = false;
                    _selectedTags = [];
                  }),
                ),
                _buildAssigneeFilterChip(
                  'Assigned to me',
                  _assignedToMeOnly,
                  () => setState(() => _assignedToMeOnly = !_assignedToMeOnly),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      if (active.isEmpty && completed.isEmpty)
        SliverToBoxAdapter(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF323846),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                _taskSearchQuery.trim().isNotEmpty
                    ? 'No team tasks match "$_taskSearchQuery".'
                    : selectedMilestone != null
                        ? (_assignedToMeOnly
                            ? 'No tasks assigned to you in "${selectedMilestone.title}".'
                            : 'No tasks added to "${selectedMilestone.title}" yet.')
                        : (_assignedToMeOnly
                            ? 'No tasks assigned to you in this team.'
                            : 'No team tasks found in this dashboard.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E95A5),
                  fontSize: 13,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
        )
      else ...[
        if (active.isNotEmpty)
          SliverList.builder(
            itemCount: active.length,
            itemBuilder: (context, i) => RepaintBoundary(
              child: Padding(
                padding: EdgeInsets.only(bottom: i < active.length - 1 ? 10 : 0),
                child: TeamTaskCard(
                  key: ValueKey('team_task_${active[i].id}'),
                  task: active[i],
                  isAssignedToCurrentUser: _isAssignedToCurrentUser(active[i]),
                  enablePeekHint: active[i].id == firstActiveId,
                  onTap: _hasPermission(TeamPermissionKeys.tasksEdit)
                      ? () => _openEditTaskPage(active[i])
                      : null,
                  onEdit: _hasPermission(TeamPermissionKeys.tasksEdit)
                      ? () => _openEditTaskPage(active[i])
                      : null,
                  onToggleCompletion: () => _handleTaskToggleCompletion(
                    active[i],
                    suppressSingleCompletionPopup: true,
                  ),
                ),
              ),
            ),
          )
        else
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'All active tasks in this view are completed.',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: context.rFont(12.5, min: 11, max: 14),
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ),
          ),
        if (completed.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _buildCompletedTeamTasksSection(context, completed),
            ),
          ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 116)),
    ];
  }

  Widget _buildCompletedTeamTasksSection(
    BuildContext context,
    List<TeamTaskModel> completedTasks,
  ) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(
          height: 1,
          thickness: 0.75,
          color: AppColors.borderSubtle.withValues(alpha: 0.6),
        ),
        Semantics(
          button: true,
          expanded: _isCompletedExpanded,
          label: 'Completed (${completedTasks.length})',
          child: InkWell(
            key: const ValueKey('team_task_completed_section_toggle'),
            onTap: () =>
                setState(() => _isCompletedExpanded = !_isCompletedExpanded),
            borderRadius: BorderRadius.circular(8),
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rSpacing(4),
                  vertical: context.rSpacing(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: _isCompletedExpanded
                          ? AppColors.statusCompleted
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Completed (${completedTasks.length})',
                        style: TextStyle(
                          color: _isCompletedExpanded
                              ? AppColors.textBody
                              : AppColors.textMuted,
                          fontSize: context.rFont(12.5, min: 11.5, max: 14),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _isCompletedExpanded ? 0.5 : 0.0,
                      duration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: const Cubic(0.2, 0.9, 0.3, 1.0),
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: disableMotion
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: const Cubic(0.2, 0.9, 0.3, 1.0),
          alignment: Alignment.topCenter,
          child: _isCompletedExpanded
              ? Padding(
                  key: const ValueKey('team_task_completed_section_list'),
                  padding: EdgeInsets.only(top: context.rSpacing(10)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < completedTasks.length; i++) ...[
                        TeamTaskCard(
                          key: ValueKey('team_task_${completedTasks[i].id}'),
                          task: completedTasks[i],
                          isAssignedToCurrentUser:
                              _isAssignedToCurrentUser(completedTasks[i]),
                          enablePeekHint: false,
                          onTap: _hasPermission(TeamPermissionKeys.tasksEdit)
                              ? () => _openEditTaskPage(completedTasks[i])
                              : null,
                          onEdit: _hasPermission(TeamPermissionKeys.tasksEdit)
                              ? () => _openEditTaskPage(completedTasks[i])
                              : null,
                          onToggleCompletion: () =>
                              _handleTaskToggleCompletion(
                            completedTasks[i],
                            suppressSingleCompletionPopup: true,
                          ),
                        ),
                        if (i < completedTasks.length - 1)
                          const SizedBox(height: 10),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  void _onTabSelected(int index) {
    if (index == _currentTab) {
      if (index == 2 && widget.onBack != null) {
        widget.onBack!();
      }
      return;
    }
    if (index == 2 && widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomePage(
          userName: widget.userName,
          initialTab: index,
        ),
      ),
      (route) => false,
    );
  }
}
