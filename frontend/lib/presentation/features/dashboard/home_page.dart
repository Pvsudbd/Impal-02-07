import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/reminder_notification_service.dart';
import '../notifikasi/models/notification_repository.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/utils/web_back_guard.dart';
import '../../../core/widgets/desktop_slide_drawer_pane.dart';
import '../../../core/widgets/unfocus_on_tap.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../auth/login_page.dart';
import '../profile/models/user_profile_model.dart';
import '../profile/widgets/desktop/desktop_profile_modals.dart';
import '../profile/widgets/desktop/desktop_profile_settings_view.dart';
import '../schedule/models/schedule_model.dart';
import '../schedule/models/schedule_repository.dart';
import '../schedule/schedule_form_page.dart';
import '../schedule/schedule_page.dart';
import '../schedule/widgets/desktop/desktop_schedule_matrix_view.dart';
import '../schedule/widgets/desktop/desktop_schedule_modal.dart';
import '../smart_system/models/course_rubric_repository.dart';
import '../smart_system/smart_priority_page.dart';
import '../smart_system/widgets/course_rubric_modals.dart';
import '../smart_system/widgets/desktop/desktop_smart_priority_view.dart';
import '../task/models/tag_repository.dart';
import '../task/models/task_repository.dart';
import '../task/task_page.dart';
import '../task/widgets/desktop/desktop_personal_task_modal.dart';
import '../task/widgets/desktop/desktop_tasks_management_view.dart';
import '../team/create_task_team.dart' show CreateTaskTeamPage;
import '../team/dashboard_team_page.dart';
import '../team/models/desktop_team_directory_models.dart';
import '../team/models/team_member_model.dart';
import '../team/models/team_task_repository.dart';
import '../team/pop_up_create_meeting.dart';
import '../team/pop_up_create_team.dart';
import '../team/pop_up_join_team.dart';
import '../team/team_list_page.dart';
import '../team/widgets/desktop/desktop_group_directory_view.dart';
import '../team/widgets/desktop/desktop_team_task_modal.dart';
import 'models/dashboard_models.dart';
import 'widgets/desktop/desktop_hero_focus_card.dart';
import 'widgets/desktop/desktop_ongoing_tasks_section.dart';
import 'widgets/desktop/desktop_sidebar.dart';
import 'widgets/desktop/desktop_stats_panel.dart';
import 'widgets/desktop/desktop_top_header.dart';
import 'widgets/home_categories_section.dart';
import 'widgets/home_header.dart';
import 'widgets/home_parallax_scroll.dart';
import 'widgets/home_schedule_section.dart';
import 'widgets/home_task_card.dart';

// Re-export dashboard models for backward compatibility
export 'models/dashboard_models.dart';

/// Aliases for flexibility
typedef Home = HomePage;

class HomePage extends StatefulWidget {
  final String userName;
  final int initialTab;

  const HomePage({
    super.key,
    this.userName = 'Jarvis',
    this.initialTab = 0,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late int _currentTab;
  String _selectedCategory = 'All';
  List<String> _selectedTagFilters = const [];
  TeamModel? _selectedTeam;
  final Set<int> _visitedMobileTabs = <int>{};
  late final List<ScrollController> _tabScrollControllers =
      List<ScrollController>.generate(5, (_) => ScrollController());
  final GlobalKey<DashboardTeamPageState> _teamDashboardKey =
      GlobalKey<DashboardTeamPageState>();
  String _selectedTeamCode = '7X29';
  String? _currentUserId;
  bool _isSidebarCollapsed = false;
  bool _isDesktopAddTaskPanelOpen = false;
  bool _isDesktopSchedulePanelOpen = false;
  bool _isDesktopAddCoursePanelOpen = false;
  DesktopTeamDrawerMode _desktopTeamDrawerMode = DesktopTeamDrawerMode.none;
  String _desktopSearchQuery = '';
  late final List<DesktopTeamCardData> _desktopTeams =
      List<DesktopTeamCardData>.of(DesktopTeamDirectoryFixtures.defaultTeams);

  List<TaskItem> _tasks = [];

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
    ScheduleRepository().init();
    TaskRepository().init();
    CourseRubricRepository().init();
    TaskTagRepository().init();
    UserProfileRepository().init(userName: widget.userName);
    NotificationRepository.instance.init();
    ReminderNotificationService().init();
    TeamRepository().fetchTeamsFromApi().then((_) {
      if (mounted) _syncAssignedTeamTasksFromApi();
    });
    TeamRepository().teamsNotifier.addListener(_syncTeamsFromRepo);
    _applyTeamsFromRepo(notify: false);
    TeamTaskRepository().init();
    TaskRepository().fetchTasksFromApi();
    TaskRepository().addListener(_syncTasksFromRepo);
    TeamTaskRepository().addListener(_syncTasksFromRepo);
    TeamTaskRepository().resolveCurrentUserId().then((id) {
      if (!mounted || id == null || id.isEmpty) return;
      _currentUserId = id;
      _syncTasksFromRepo();
    });
    _tasks = _computeMergedTasks();
    SharedPreferences.getInstance().then((prefs) {
      prefs.setBool('is_logged_in', true);
      prefs.setString('auth_user', widget.userName);
    });
  }

  Future<void> _syncAssignedTeamTasksFromApi() async {
    await TeamTaskRepository().syncTeamsTasksIfNeeded(TeamRepository().teams);
    await TeamRepository().preloadAllTeamMembers(fallbackUserName: widget.userName);
    if (mounted) setState(() {});
  }

  List<TaskItem> _computeMergedTasks() {
    final merged = TeamTaskRepository().mergeVisibleTasksForUser(
      userName: widget.userName,
      userId: _currentUserId,
      teams: TeamRepository().teams,
    )..sort(TaskItemModel.compareTaskDeadlines);
    return merged.map(TaskItem.fromTaskItemModel).toList();
  }

  void _syncTasksFromRepo() {
    if (!mounted) return;
    final nextTasks = _computeMergedTasks();
    setState(() {
      _tasks = nextTasks;
    });
  }

  void _syncTeamsFromRepo() => _applyTeamsFromRepo(notify: true);

  void _applyTeamsFromRepo({bool notify = true}) {
    if (!mounted) return;
    final apiTeams = TeamRepository().teams;
    if (apiTeams.isEmpty) return;

    final List<DesktopTeamCardData> updated = [];
    for (final t in apiTeams) {
      final existingIndex = _desktopTeams.indexWhere(
        (d) => d.id == t.id || (t.inviteCode != null && d.inviteCode == t.inviteCode),
      );
      if (existingIndex != -1) {
        updated.add(_desktopTeams[existingIndex]);
      } else {
        updated.add(
          DesktopTeamCardData(
            id: t.id,
            name: t.name,
            subtitle: 'Kelompok kolaborasi',
            badgeLabel: 'Mata Kuliah',
            badgeBgColor: const Color(0xFF47373B),
            badgeTextColor: AppColors.primaryAccent,
            category: TeamDirectoryCategory.mataKuliah,
            members: t.memberColors
                .map((c) => TeamMemberAvatar(
                      initials: t.name.isNotEmpty ? t.name[0].toUpperCase() : 'M',
                      bgColor: c,
                    ))
                .toList(),
            completedTasks: 0,
            totalTasks: 0,
            progressColor: AppColors.primaryAccent,
            percentTextColor: AppColors.primaryAccent,
            inviteCode: t.inviteCode ?? t.id,
          ),
        );
      }
    }
    for (final d in _desktopTeams) {
      if (!updated.any((u) => u.id == d.id || u.inviteCode == d.inviteCode)) {
        updated.add(d);
      }
    }
    final nextTasks = _computeMergedTasks();
    if (!notify) {
      _desktopTeams
        ..clear()
        ..addAll(updated);
      _tasks = nextTasks;
      return;
    }
    setState(() {
      _desktopTeams
        ..clear()
        ..addAll(updated);
      _tasks = nextTasks;
    });
  }

  @override
  void dispose() {
    TaskRepository().removeListener(_syncTasksFromRepo);
    TeamTaskRepository().removeListener(_syncTasksFromRepo);
    TeamRepository().teamsNotifier.removeListener(_syncTeamsFromRepo);
    for (final ctrl in _tabScrollControllers) {
      ctrl.dispose();
    }
    super.dispose();
  }

  final List<ScheduleItem> _schedules = const [
    ScheduleItem(
      courseCode: 'UBXCCB2 - BAHASA INDONESIA',
      status: 'Ongoing',
      location: 'KTT B-106 • SSIF-04-REG-GAB02',
      time: '09:30 - 11:30 WIB',
    ),
  ];

  final List<CategoryItem> _categories = const [
    CategoryItem(name: 'College', count: '05 Tasks', icon: Icons.school_rounded),
    CategoryItem(name: 'Personal', count: '05 Tasks', icon: Icons.person_rounded),
  ];

  void _onCategorySelected(String name) {
    setState(() {
      if (name == 'All') {
        _selectedCategory = 'All';
        _selectedTagFilters = const [];
      } else {
        _selectedCategory = _selectedCategory == name ? 'All' : name;
      }
    });
  }

  void _onTabSelected(int index) {
    if (index == _currentTab && _selectedTeam == null) return;
    final targetMobileIdx =
        index == 5 ? 4 : ((index >= 0 && index <= 3) ? index : 0);
    final targetCtrl = _tabScrollControllers[targetMobileIdx];
    if (targetCtrl.hasClients && targetCtrl.offset != 0.0) {
      targetCtrl.jumpTo(0.0);
    }
    setState(() {
      if (index != 2 || _selectedTeam != null) {
        _selectedTeam = null;
      }
      if (index != _currentTab) {
        _isDesktopAddTaskPanelOpen = false;
        _isDesktopSchedulePanelOpen = false;
        _isDesktopAddCoursePanelOpen = false;
        _desktopTeamDrawerMode = DesktopTeamDrawerMode.none;
      }
      _currentTab = index;
    });
    ScheduleRepository().requestCarouselFocus();
  }

  void _openEditSchedule(ScheduleModel item) async {
    if (item.type.trim().toLowerCase() == 'meeting') {
      await PopUpCreateMeeting.showEdit(context, existingSchedule: item);
    } else if (context.isDesktop) {
      await DesktopScheduleModal.show(context, schedule: item);
    } else {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => ScheduleFormPage(schedule: item)),
      );
    }
  }

  void _toggleScheduleAlert(ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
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

  bool _canEditHomeTask(TaskItem item) {
    if (!item.isTeamTask) return true;
    final team = TeamRepository().resolveTeamForTask(
      course: item.course,
      subtitle: item.subtitle,
      title: item.title,
    );
    if (team == null) return true;
    final profile = UserProfileRepository().profile;
    return TeamRepository().hasTeamPermission(
      team,
      TeamPermissionKeys.tasksEdit,
      userName: widget.userName,
      email: profile.email,
      fullName: profile.fullName,
    );
  }

  Future<void> _openEditTask(TaskItem item) async {
    if (item.isTeamTask) {
      final team = TeamRepository().resolveTeamForTask(
            course: item.course,
            subtitle: item.subtitle,
            title: item.title,
          ) ??
          const TeamModel(
            id: '1',
            name: 'IMPAL Team',
            memberColors: [
              Color(0xFFF3A683),
              Color(0xFF786FA6),
              Color(0xFF63CDDA),
            ],
          );
      final lookupKey = TeamRepository().lookupKeyForTeam(team);
      final members = TeamRepository().getCachedMembers(
        lookupKey,
        fallbackUserName: widget.userName,
      );
      // Refresh members in background so navigation is instant (0ms).
      TeamRepository()
          .fetchGroupMembers(lookupKey, fallbackUserName: widget.userName);

      final profile = UserProfileRepository().profile;
      final canEdit = TeamRepository().hasTeamPermission(
        team,
        TeamPermissionKeys.tasksEdit,
        userName: widget.userName,
        email: profile.email,
        fullName: profile.fullName,
        membersOverride: members,
      );
      if (!canEdit) {
        setState(() {});
        PopUpPemberitahuan.warning(
          context,
          title: 'Permission Denied',
          message: 'You do not have permission to edit team tasks.',
        );
        return;
      }
      final canDelete = TeamRepository().hasTeamPermission(
        team,
        TeamPermissionKeys.tasksDelete,
        userName: widget.userName,
        email: profile.email,
        fullName: profile.fullName,
        membersOverride: members,
      );

      final teamTasks = TeamTaskRepository().getTasks(lookupKey);
      if (teamTasks.isEmpty) {
        TeamTaskRepository().fetchTasksFromApi(lookupKey);
      }

      final itemModel = item.toTaskItemModel();
      final mappedPriority = itemModel.priority == TaskPriorityLevel.high
          ? TaskPriority.high
          : (itemModel.priority == TaskPriorityLevel.low
              ? TaskPriority.low
              : TaskPriority.medium);
      final existingTeamTask = teamTasks
              .where((t) =>
                  (item.id.isNotEmpty && t.id == item.id) ||
                  t.title.trim().toLowerCase() ==
                      item.title.trim().toLowerCase())
              .firstOrNull ??
          TeamTaskModel(
            id: item.id.isNotEmpty
                ? item.id
                : 'tt_${DateTime.now().millisecondsSinceEpoch}',
            title: item.title,
            priority: mappedPriority,
            assignedTo: widget.userName,
            assigneeColor: const Color(0xFF63CDDA),
            timeRange: itemModel.formattedDeadline,
            isDone: item.isCompleted,
            description: itemModel.notes,
            deadline: itemModel.deadlineDate,
            tags: itemModel.tags,
          );

      if (context.isDesktop) {
        await DesktopTeamTaskModal.show(
          context,
          existingTask: existingTeamTask,
          teamCode: lookupKey,
          teamName: team.name,
          userName: widget.userName,
          groupMembers: members,
          canDelete: canDelete,
          onTaskUpdated: (updatedTask) {
            TeamTaskRepository().updateTask(lookupKey, updatedTask);
          },
        );
      } else {
        final result = await Navigator.of(context).push<TeamTaskModel>(
          MaterialPageRoute(
            builder: (_) => CreateTaskTeamPage(
              existingTask: existingTeamTask,
              userName: widget.userName,
              userInitials: _userInitials,
              teamCode: lookupKey,
              teamName: team.name,
              groupMembers: members,
              canDelete: canDelete,
              onTaskUpdated: (updatedTask) {
                TeamTaskRepository().updateTask(lookupKey, updatedTask);
              },
            ),
          ),
        );
        if (result != null && mounted) {
          TeamTaskRepository().updateTask(lookupKey, result);
        }
      }
      return;
    }

    final updatedModel = context.isDesktop
        ? await DesktopPersonalTaskModal.show(
            context,
            task: item.toTaskItemModel(),
            userInitials: _userInitials,
            onTaskDeleted: () {
              if (!mounted) return;
              setState(() {
                _tasks.removeWhere(
                  (t) =>
                      (t.id.isNotEmpty && t.id == item.id) ||
                      t.title == item.title,
                );
              });
            },
          )
        : await Navigator.of(context).push<TaskItemModel>(
            MaterialPageRoute(
              builder: (_) => EditTaskPage(
                task: item.toTaskItemModel(),
                userInitials: _userInitials,
              ),
            ),
          );

    if (updatedModel != null && mounted) {
      setState(() {
        final index = _tasks.indexWhere(
          (t) => (t.id.isNotEmpty && t.id == updatedModel.id) || t.title == item.title,
        );
        if (index != -1) {
          _tasks[index] = TaskItem.fromTaskItemModel(updatedModel);
        }
      });
      PopUpPemberitahuan.taskUpdated(context, taskName: updatedModel.title);
    }
  }

  Widget _buildMobileDashboardContent() {
    return ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          ScheduleRepository().fetchSchedulesFromApi(force: true),
          TaskRepository().fetchTasksFromApi(force: true),
          CourseRubricRepository().fetchCoursesFromApi(force: true),
          TeamRepository()
              .fetchTeamsFromApi(force: true)
              .then((_) => _syncAssignedTeamTasksFromApi()),
        ]);
        if (mounted) {
          _applyTeamsFromRepo(notify: false);
          final nextTasks = _computeMergedTasks();
          setState(() {
            _tasks = nextTasks;
          });
        }
      },
      child: HomeParallaxScroll(
        scrollViewKey: const ValueKey('home_dashboard_scroll'),
        controller: _tabScrollControllers[0],
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        header: HomeHeader(userName: widget.userName),
        scheduleSection: HomeScheduleSection(
          horizontalPadding: 20.0,
          fallbackSchedules: _schedules,
          onSeeAll: () => _onTabSelected(3),
          onEditSchedule: _openEditSchedule,
          onToggleAlert: _toggleScheduleAlert,
        ),
        ongoingSlivers: _buildOngoingTaskSlivers(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = _currentTab == 0 && _selectedTeam == null;
    WebBackGuard.syncHomeSubState(!canPop);

    if (context.isDesktop) {
      return _buildDesktopShell(context, canPop);
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final mobileTabIndex = _currentTab == 5
        ? 4
        : ((_currentTab >= 0 && _currentTab <= 3) ? _currentTab : 0);
    _visitedMobileTabs.add(mobileTabIndex);

    final homeContent = Stack(
      children: [
        IndexedStack(
          index: mobileTabIndex,
          children: [
            _visitedMobileTabs.contains(0)
                ? _buildMobileDashboardContent()
                : const SizedBox.shrink(),
            _visitedMobileTabs.contains(1)
                ? TaskContentView(
                    key: const ValueKey('task_tab_content'),
                    userName: widget.userName,
                    showBackButton: false,
                    scrollController: _tabScrollControllers[1],
                  )
                : const SizedBox.shrink(),
            _visitedMobileTabs.contains(2)
                ? (_selectedTeam != null
                    ? DashboardTeamPage(
                        key: _teamDashboardKey,
                        userName: widget.userName,
                        teamName: _selectedTeam!.name,
                        teamId: _selectedTeam!.id,
                        teamCode: (_selectedTeam!.inviteCode != null &&
                                _selectedTeam!.inviteCode!.isNotEmpty)
                            ? _selectedTeam!.inviteCode!
                            : _selectedTeam!.id,
                        memberColors: _selectedTeam!.memberColors,
                        isStandalone: false,
                        onBack: () => setState(() => _selectedTeam = null),
                      )
                    : TeamListContentView(
                        key: const ValueKey('team_tab_content'),
                        userName: widget.userName,
                        showBackButton: false,
                        scrollController: _tabScrollControllers[2],
                        onOpenSchedule: () => setState(() => _currentTab = 3),
                        onTeamSelected: (team) =>
                            setState(() => _selectedTeam = team),
                      ))
                : const SizedBox.shrink(),
            _visitedMobileTabs.contains(3)
                ? ScheduleContentView(
                    key: const ValueKey('schedule_tab_content'),
                    userName: widget.userName,
                    showBackButton: false,
                    scrollController: _tabScrollControllers[3],
                  )
                : const SizedBox.shrink(),
            _visitedMobileTabs.contains(4)
                ? SmartPriorityPage(
                    key: const ValueKey('smart_priority_tab_content'),
                    userName: widget.userName,
                    isEmbedded: true,
                    scrollController: _tabScrollControllers[4],
                  )
                : const SizedBox.shrink(),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ImpalBottomNavBar(
            currentTab: mobileTabIndex,
            userName: widget.userName,
            onTabSelected: _onTabSelected,
            onSmartPriorityTap: () => _onTabSelected(5),
            onTeamDashboardAddTaskTap:
                (mobileTabIndex == 2 && _selectedTeam != null)
                    ? () => _teamDashboardKey.currentState?.openCreateTask()
                    : null,
            onTeamDashboardCreateMeetingTap:
                (mobileTabIndex == 2 && _selectedTeam != null)
                    ? () => _teamDashboardKey.currentState?.openCreateMeeting()
                    : null,
            onTeamDashboardCreateMilestoneTap:
                (mobileTabIndex == 2 && _selectedTeam != null)
                    ? () => _teamDashboardKey.currentState?.openCreateMilestone()
                    : null,
          ),
        ),
      ],
    );

    final wrappedHomeContent = PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_selectedTeam != null) {
          setState(() => _selectedTeam = null);
        } else if (_currentTab != 0) {
          _onTabSelected(0);
        }
      },
      child: homeContent,
    );

    if (isMobile) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xFF282D37),
        body: SafeArea(
          top: true,
          bottom: false,
          child: wrappedHomeContent,
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFF1E222B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 410,
                maxHeight: 844,
              ),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF282D37),
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 40,
                      offset: Offset(0, 20),
                      spreadRadius: -6,
                    ),
                  ],
                ),
                child: wrappedHomeContent,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleTaskCompleted(TaskItem task, {bool showPopup = true}) {
    HapticFeedback.lightImpact();
    if (task.id.startsWith('team_task_')) {
      final realId = task.id.replaceFirst('team_task_', '');
      TeamTaskRepository().toggleTaskCompletion(teamCode: '', taskId: realId);
    } else {
      TaskRepository().completeTaskFromHome(task.toTaskItemModel());
    }
    if (!mounted) return;
    setState(() {
      _tasks.removeWhere((t) => t.id == task.id || (t.id.isEmpty && t.title == task.title));
    });
    if (showPopup) {
      PopUpPemberitahuan.taskCompleted(context, taskName: task.title);
    }
  }

  List<TaskItem> _applyCategoryFilter(
    List<TaskItem> activeTasks,
    String category, [
    List<String> selectedTags = const [],
  ]) {
    List<TaskItem> list = activeTasks;
    final lower = category.trim().toLowerCase();
    if (category != 'All' && lower.isNotEmpty) {
      if (lower == 'college') {
        list = list.where((t) => t.isCollegeTask).toList();
      } else if (lower == 'personal') {
        list = list.where((t) => !t.isCollegeTask).toList();
      } else if (lower == 'team') {
        list = list.where((t) => t.isTeamTask).toList();
      } else {
        list = list.where((t) {
          return t.tags.any((tag) => tag.label.trim().toLowerCase() == lower) ||
              t.course.toLowerCase().contains(lower) ||
              t.title.toLowerCase().contains(lower);
        }).toList();
      }
    }

    if (selectedTags.isNotEmpty) {
      final selectedLower =
          selectedTags.map((e) => e.trim().toLowerCase()).toSet();
      list = list
          .where(
            (t) => t.tags.any(
              (tag) => selectedLower.contains(tag.label.trim().toLowerCase()),
            ),
          )
          .toList();
    }

    return list;
  }

  List<Widget> _buildOngoingTaskSlivers() {
    final activeTasks = _tasks.where((t) => !t.isCompleted).toList();
    final displayedTasks = _applyCategoryFilter(
      activeTasks,
      _selectedCategory,
      _selectedTagFilters,
    );
    final filterSummary = <String>[
      if (_selectedCategory != 'All') _selectedCategory,
      ..._selectedTagFilters,
    ].join(', ');

    int collegeCount = 0;
    int personalCount = 0;
    int teamCount = 0;
    final usedTagLabels = <String>{};
    for (final t in activeTasks) {
      if (t.isCollegeTask) {
        collegeCount++;
      } else {
        personalCount++;
      }
      if (t.isTeamTask) teamCount++;
      for (final tag in t.tags) {
        usedTagLabels.add(tag.label.trim().toLowerCase());
      }
    }

    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Ongoing Task',
                  style: TextStyle(
                    color: AppColors.textWhite,
                    fontSize: context.rFont(18, min: 16, max: 20),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 1.25,
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    _onTabSelected(1);
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      'See all',
                      style: TextStyle(
                        color: Color(0xFFFF7D65),
                        fontSize: 13,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            HomeCategoriesSection(
              categories: _categories,
              selectedCategory: _selectedCategory,
              selectedTags: _selectedTagFilters,
              onCategorySelected: _onCategorySelected,
              onSelectedTagsChanged: (tags) {
                setState(() => _selectedTagFilters = tags);
              },
              totalCount: activeTasks.length,
              collegeCount: collegeCount,
              personalCount: personalCount,
              teamCount: teamCount,
              usedTagLabels: usedTagLabels,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      if (displayedTasks.isEmpty)
        SliverToBoxAdapter(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: AppColors.textMuted,
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  filterSummary.isEmpty
                      ? 'No ongoing tasks'
                      : 'No ongoing tasks in $filterSummary',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
        )
      else
        SliverList.builder(
          itemCount: displayedTasks.length,
          itemBuilder: (context, i) => RepaintBoundary(
            child: HomeTaskCard(
              key: ValueKey(
                'home_task_${displayedTasks[i].id.isNotEmpty ? displayedTasks[i].id : displayedTasks[i].title}',
              ),
              task: displayedTasks[i],
              isLast: i == displayedTasks.length - 1,
              enablePeekHint: i == 0,
              onEdit: _canEditHomeTask(displayedTasks[i])
                  ? () => _openEditTask(displayedTasks[i])
                  : null,
              onDismissed: () => _handleTaskCompleted(
                displayedTasks[i],
                showPopup: false,
              ),
            ),
          ),
        ),
    ];
  }

  String get _userInitials => widget.userName.trim().length >= 2
      ? widget.userName.trim().substring(0, 2).toUpperCase()
      : 'JS';

  Future<void> _openCreateTask() async {
    if (context.isDesktop && (_currentTab == 0 || _currentTab == 1)) {
      setState(() => _isDesktopAddTaskPanelOpen = !_isDesktopAddTaskPanelOpen);
      return;
    }

    final newTask = context.isDesktop
        ? await DesktopPersonalTaskModal.show(
            context,
            userInitials: _userInitials,
            onTaskCreated: (task) {
              TaskRepository().addTask(task);
            },
          )
        : await Navigator.of(context).push<TaskItemModel>(
            MaterialPageRoute(
              builder: (_) => CreateTaskPage(
                userInitials: _userInitials,
                onTaskCreated: (task) {
                  TaskRepository().addTask(task);
                },
              ),
            ),
          );

    if (newTask != null && mounted) {
      if (!TaskRepository().tasks.any((t) => newTask.id.isNotEmpty && t.id == newTask.id)) {
        TaskRepository().addTask(newTask);
      }
      if (!_tasks.any((t) => newTask.id.isNotEmpty && t.id == newTask.id)) {
        setState(() {
          _tasks.insert(0, TaskItem.fromTaskItemModel(newTask));
        });
      }
    }
  }

  Future<void> _openCreateSchedule() async {
    if (context.isDesktop) {
      if (_currentTab == 3) {
        setState(
          () => _isDesktopSchedulePanelOpen = !_isDesktopSchedulePanelOpen,
        );
        return;
      }
      await DesktopScheduleModal.show(context);
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const ScheduleFormPage(),
      ),
    );
  }

  Future<void> _handleJoinTeamByCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.length < 4) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Invalid Invite Code',
        message: 'Please enter a valid 4-character team invite code.',
      );
      return;
    }

    final res = await TeamRepository().joinTeamApi(code);
    if (!mounted) return;

    if (res['status'] == 'success') {
      _syncTeamsFromRepo();
      final teamName = res['data']?['group_name']?.toString() ?? 'Team $code';
      PopUpPemberitahuan.teamJoined(
        context,
        teamName: teamName,
        inviteCode: code,
      );
    } else {
      final errorMsg = res['message']?.toString() ?? 'Failed to join team.';
      if (errorMsg.toLowerCase().contains('already a member') ||
          errorMsg.toLowerCase().contains('already join')) {
        PopUpPemberitahuan.teamWarning(
          context,
          title: 'Already Joined',
          message: 'You have already joined this team.',
        );
      } else {
        PopUpPemberitahuan.teamWarning(
          context,
          title: 'Join Team Failed',
          message: errorMsg,
        );
      }
    }
  }

  Future<void> _openJoinTeamDialog() async {
    final code = await PopUpJoinTeam.show(context);
    if (!mounted || code == null) return;
    await _handleJoinTeamByCode(code);
  }

  Future<void> _openCreateTeamDialog() async {
    final result = await PopUpCreateTeam.show(context);
    if (!mounted || result == null) return;

    final newCard = DesktopTeamCardData(
      id: 'team_created_${DateTime.now().millisecondsSinceEpoch}',
      name: result.name,
      subtitle: result.description.isNotEmpty
          ? result.description
          : 'Kelompok kolaborasi baru',
      badgeLabel: 'Mata Kuliah',
      badgeBgColor: const Color(0xFF47373B),
      badgeTextColor: AppColors.primaryAccent,
      category: TeamDirectoryCategory.mataKuliah,
      members: [
        TeamMemberAvatar(
          initials: widget.userName.isNotEmpty
              ? widget.userName[0].toUpperCase()
              : 'R',
          bgColor: AppColors.primaryAccent,
        ),
      ],
      completedTasks: 0,
      totalTasks: 5,
      progressColor: AppColors.primaryAccent,
      percentTextColor: AppColors.primaryAccent,
      inviteCode: result.inviteCode,
      isPrimaryAction: true,
    );

    setState(() {
      _desktopTeams.add(newCard);
    });
    TeamRepository().addTeam(newCard.toTeamModel());

    PopUpPemberitahuan.teamCreated(
      context,
      teamName: result.name,
      inviteCode: result.inviteCode,
    );
  }

  void _showDesktopLogoutDialog() {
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
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('is_logged_in', false);
              await prefs.remove('auth_token');
              await prefs.remove('jwt_token');
              await prefs.remove('auth_user');
              await prefs.remove('saved_task_tags_v1');
              TeamRepository().clear();
              TaskRepository().clear();
              TeamTaskRepository().clear();
              TaskTagRepository().clear();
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

  DesktopNavDestination? get _activeDesktopDestination {
    switch (_currentTab) {
      case 1:
        return DesktopNavDestination.tasks;
      case 2:
        return DesktopNavDestination.teamMembers;
      case 3:
        return DesktopNavDestination.schedule;
      case 4:
        return null;
      case 5:
        return DesktopNavDestination.smartPriority;
      default:
        return DesktopNavDestination.dashboard;
    }
  }

  (String, String) get _desktopHeaderCopy {
    switch (_currentTab) {
      case 1:
        return (
          'Tasks Management',
          'Organize, prioritize, and track your academic assignments',
        );
      case 2:
        if (_selectedTeam != null) {
          return (
            _selectedTeam!.name,
            'Implementasi & Pengujian Perangkat Lunak • SIF-45-02',
          );
        }
        return (
          'Study Teams & Groups',
          'Manage course study teams, team meetings, and collaboration progress',
        );
      case 3:
        return (
          'Weekly Schedule Matrix',
          'Track your weekly lectures, lab sessions, and group study meetings',
        );
      case 4:
        return (
          'Profile & Settings',
          'Manage your student identity, reminders, AI preferences, and account security',
        );
      case 5:
        return (
          'Smart Priority & Course Rubrics',
          'Configure course grading weights and inspect Mamdani Fuzzy priority rankings',
        );
      default:
        return (
          'Dashboard Overview',
          'Stay productive and keep track of your ongoing courses & tasks',
        );
    }
  }

  void _onDesktopDestinationSelected(DesktopNavDestination destination) {
    switch (destination) {
      case DesktopNavDestination.dashboard:
        _onTabSelected(0);
      case DesktopNavDestination.schedule:
        _onTabSelected(3);
      case DesktopNavDestination.tasks:
        _onTabSelected(1);
      case DesktopNavDestination.teamMembers:
        _onTabSelected(2);
      case DesktopNavDestination.smartPriority:
        _onTabSelected(5);
    }
  }

  Widget _buildDesktopShell(BuildContext context, bool canPop) {
    final activeTasks = _tasks.where((t) => !t.isCompleted).toList();
    final completedCount = _tasks.where((t) => t.isCompleted).length;
    final repoTasks = TaskRepository().tasks;
    final totalPendingCount = repoTasks.isNotEmpty
        ? repoTasks.where((t) => !t.isCompleted).length
        : activeTasks.length;

    final scheduleCount = ScheduleRepository().schedulesNotifier.value.isNotEmpty
        ? ScheduleRepository().schedulesNotifier.value.length
        : _schedules.length;

    final (headerTitle, headerSubtitle) = _desktopHeaderCopy;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_selectedTeam != null) {
          setState(() => _selectedTeam = null);
        } else if (_currentTab != 0) {
          _onTabSelected(0);
        }
      },
      child: UnfocusOnTap(
        child: Scaffold(
          backgroundColor: AppColors.bgPrimary,
          body: Row(
            children: [
              DesktopSidebar(
                activeDestination: _activeDesktopDestination,
                isCollapsed: _isSidebarCollapsed,
                onToggleCollapse: () {
                  setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
                },
                onDestinationSelected: _onDesktopDestinationSelected,
                userName: widget.userName,
                scheduleCount: scheduleCount,
                pendingTaskCount: totalPendingCount,
                teamCount: _desktopTeams.length,
                onProfileTap: () => _onTabSelected(4),
                onLogoutTap: _showDesktopLogoutDialog,
              ),
              Expanded(
                child: Column(
                  children: [
                    Builder(
                      builder: (_) {
                        final isGroupDirectoryRoot =
                            _currentTab == 2 && _selectedTeam == null;
                        final isGroupWorkspace =
                            _currentTab == 2 && _selectedTeam != null;
                        final isProfileSettings = _currentTab == 4;
                        final isSmartPriority = _currentTab == 5;
                        return DesktopTopHeader(
                          title: headerTitle,
                          subtitle: headerSubtitle,
                          breadcrumbParent:
                              isGroupWorkspace ? 'Team Members' : null,
                          onBreadcrumbParentTap: isGroupWorkspace
                              ? () => setState(() {
                                    _selectedTeam = null;
                                    _desktopSearchQuery = '';
                                  })
                              : null,
                          searchQuery: _desktopSearchQuery,
                          searchHint: isProfileSettings
                              ? 'Search settings...'
                              : (isSmartPriority
                                  ? 'Search ranked tasks or courses...'
                                  : (isGroupDirectoryRoot
                                      ? 'Search study teams or courses...'
                                      : (isGroupWorkspace
                                          ? 'Search tasks in workspace...'
                                          : (_currentTab == 3
                                              ? 'Search schedule or class...'
                                              : 'Search tasks or courses...')))),
                          searchBgColor: (isGroupDirectoryRoot ||
                                  isGroupWorkspace ||
                                  isProfileSettings)
                              ? AppColors.bgSidebar
                              : AppColors.bgCard,
                          showLeadingSearchIcon: isGroupDirectoryRoot ||
                              isGroupWorkspace ||
                              isProfileSettings,
                          showShortcutHint:
                              !isGroupDirectoryRoot && !isGroupWorkspace,
                          addButtonLabel: isProfileSettings
                              ? 'Edit Profile'
                              : (isSmartPriority
                                  ? '+ Add Course'
                                  : (isGroupDirectoryRoot
                                      ? '+ Create Team'
                                      : (isGroupWorkspace
                                          ? '+ Create Task'
                                          : (_currentTab == 3
                                              ? '+ Add Schedule'
                                              : (_currentTab == 1
                                                  ? '+ Add New Task'
                                                  : '+ Add Task'))))),
                          addButtonColor: (isGroupDirectoryRoot ||
                                  isGroupWorkspace ||
                                  isProfileSettings)
                              ? AppColors.primaryAccent
                              : AppColors.primary,
                          addButtonKey: isGroupWorkspace
                              ? const ValueKey('dashboard_create_task_button')
                              : null,
                          secondaryButtonLabel:
                              isGroupDirectoryRoot ? 'Join Team' : null,
                          secondaryButtonIcon: isGroupDirectoryRoot
                              ? Icons.group_add_outlined
                              : null,
                          onSecondaryButtonTap: isGroupDirectoryRoot
                              ? _openJoinTeamDialog
                              : null,
                          showNotificationBell: _currentTab != 3,
                          titleFontSize: isGroupDirectoryRoot ? 18 : 22,
                          horizontalPadding: (isGroupDirectoryRoot ||
                                  isGroupWorkspace ||
                                  isProfileSettings)
                              ? (context.screenWidth < 1200 ? 24 : 32)
                              : 28,
                          onSearchChanged: (value) {
                            setState(() => _desktopSearchQuery = value);
                          },
                          onAddTaskTap: isProfileSettings
                              ? () => DesktopEditProfileModal.show(
                                    context,
                                    profile: UserProfileRepository().profile,
                                  )
                              : (isSmartPriority
                                  ? () => setState(
                                        () => _isDesktopAddCoursePanelOpen =
                                            !_isDesktopAddCoursePanelOpen,
                                      )
                                  : (isGroupDirectoryRoot
                                      ? _openCreateTeamDialog
                                      : (isGroupWorkspace
                                          ? () => setState(
                                                () => _desktopTeamDrawerMode =
                                                    _desktopTeamDrawerMode ==
                                                            DesktopTeamDrawerMode
                                                                .createTask
                                                        ? DesktopTeamDrawerMode
                                                            .none
                                                        : DesktopTeamDrawerMode
                                                            .createTask,
                                              )
                                          : (_currentTab == 3
                                              ? _openCreateSchedule
                                              : _openCreateTask)))),
                        );
                      },
                    ),
                    Expanded(
                      child: _buildDesktopBody(
                        context,
                        activeTasks: activeTasks,
                        completedCount: completedCount,
                        totalPendingCount: totalPendingCount,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wrapWithPersonalTaskSlideDrawer(Widget content) {
    return DesktopSlideDrawerPane(
      isOpen: _isDesktopAddTaskPanelOpen,
      content: content,
      drawer: DesktopPersonalTaskModal(
        key: const ValueKey('desktop_task_slide_drawer'),
        userInitials: _userInitials,
        embeddedPanel: true,
        onClose: () {
          if (mounted) {
            setState(() => _isDesktopAddTaskPanelOpen = false);
          }
        },
        onTaskCreated: (task) {
          if (!TaskRepository().tasks.any((t) => t.id == task.id)) {
            TaskRepository().addTask(task);
          }
          if (mounted) {
            setState(() {
              _tasks.insert(
                0,
                TaskItem.fromTaskItemModel(task),
              );
              _isDesktopAddTaskPanelOpen = false;
            });
          }
        },
      ),
    );
  }

  Widget _buildDesktopBody(
    BuildContext context, {
    required List<TaskItem> activeTasks,
    required int completedCount,
    required int totalPendingCount,
  }) {
    if (_currentTab == 1) {
      return _wrapWithPersonalTaskSlideDrawer(
        DesktopTasksManagementView(
          key: const ValueKey('desktop_tasks_management_view'),
          userName: widget.userName,
          searchQuery: _desktopSearchQuery,
          onOpenScheduleTimeline: () => _onTabSelected(3),
          onOpenSmartPriority: () => _onTabSelected(5),
          onOpenTeamDashboard: (team) {
            setState(() {
              _selectedTeam = team;
              _desktopSearchQuery = '';
              _isDesktopAddTaskPanelOpen = false;
              _currentTab = 2;
            });
          },
          onResetSearch: () => setState(() => _desktopSearchQuery = ''),
        ),
      );
    }

    if (_currentTab == 4) {
      return DesktopProfileSettingsView(
        key: const ValueKey('desktop_profile_settings_view'),
        searchQuery: _desktopSearchQuery,
        fallbackUserName: widget.userName,
        onOpenSmartPriority: () => _onTabSelected(5),
      );
    }

    if (_currentTab == 5) {
      return DesktopSlideDrawerPane(
        isOpen: _isDesktopAddCoursePanelOpen,
        content: DesktopSmartPriorityView(
          key: const ValueKey('desktop_smart_priority_view'),
          searchQuery: _desktopSearchQuery,
          isDrawerOpen: _isDesktopAddCoursePanelOpen,
          onOpenAddCourse: () {
            if (mounted) {
              setState(
                () => _isDesktopAddCoursePanelOpen =
                    !_isDesktopAddCoursePanelOpen,
              );
            }
          },
        ),
        drawer: CourseEditorDialog(
          key: const ValueKey('desktop_add_course_slide_drawer'),
          embeddedPanel: true,
          onClose: () {
            if (mounted) {
              setState(() => _isDesktopAddCoursePanelOpen = false);
            }
          },
        ),
      );
    }

    if (_currentTab == 3) {
      return DesktopSlideDrawerPane(
        isOpen: _isDesktopSchedulePanelOpen,
        content: DesktopScheduleMatrixView(
          key: const ValueKey('desktop_schedule_matrix_view'),
          searchQuery: _desktopSearchQuery,
          onResetSearch: () => setState(() => _desktopSearchQuery = ''),
        ),
        drawer: DesktopScheduleModal(
          key: const ValueKey('desktop_schedule_slide_drawer'),
          embeddedPanel: true,
          onClose: () {
            if (mounted) {
              setState(() => _isDesktopSchedulePanelOpen = false);
            }
          },
        ),
      );
    }

    if (_currentTab != 0) {
      if (_selectedTeam == null) {
        return DesktopGroupDirectoryView(
          key: const ValueKey('desktop_team_tab'),
          searchQuery: _desktopSearchQuery,
          teams: _desktopTeams,
          onJoinByCode: _handleJoinTeamByCode,
          onOpenScheduleTap: () => _onTabSelected(3),
          onTeamSelected: (team) {
            final match = _desktopTeams
                .where((item) => item.id == team.id)
                .toList();
            setState(() {
              _selectedTeam = team;
              _desktopSearchQuery = '';
              _isDesktopAddTaskPanelOpen = false;
              _desktopTeamDrawerMode = DesktopTeamDrawerMode.none;
              _selectedTeamCode = (team.inviteCode != null &&
                      team.inviteCode!.isNotEmpty)
                  ? team.inviteCode!
                  : (match.isNotEmpty && match.first.inviteCode.isNotEmpty
                      ? match.first.inviteCode
                      : team.id);
            });
          },
        );
      }

      return DashboardTeamPage(
        key: ValueKey('desktop_team_dashboard_${_selectedTeam!.id}'),
        userName: widget.userName,
        teamName: _selectedTeam!.name,
        teamId: _selectedTeam!.id,
        teamCode: (_selectedTeam!.inviteCode != null &&
                _selectedTeam!.inviteCode!.isNotEmpty)
            ? _selectedTeam!.inviteCode!
            : (_selectedTeamCode.isNotEmpty ? _selectedTeamCode : _selectedTeam!.id),
        searchQuery: _desktopSearchQuery,
        memberColors: _selectedTeam!.memberColors,
        isStandalone: false,
        desktopDrawerMode: _desktopTeamDrawerMode,
        onDesktopDrawerModeChanged: (mode) {
          if (mounted) {
            setState(() => _desktopTeamDrawerMode = mode);
          }
        },
        onBack: () => setState(() {
          _selectedTeam = null;
          _desktopSearchQuery = '';
          _isDesktopAddTaskPanelOpen = false;
          _desktopTeamDrawerMode = DesktopTeamDrawerMode.none;
        }),
      );
    }

    // Apply category / custom tag + desktop search filters
    var filteredTasks = _applyCategoryFilter(
      activeTasks,
      _selectedCategory,
      _selectedTagFilters,
    );

    final query = _desktopSearchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      filteredTasks = filteredTasks.where((t) {
        return t.title.toLowerCase().contains(query) ||
            (t.subtitle?.toLowerCase().contains(query) ?? false) ||
            t.course.toLowerCase().contains(query) ||
            t.tags.any((tag) => tag.label.toLowerCase().contains(query));
      }).toList();
    }

    final featuredTask = activeTasks.isNotEmpty ? activeTasks.first : null;

    // Compute live KPI metrics
    final progressItems = activeTasks.where((t) => t.progress != null).toList();
    final avgProgress = progressItems.isEmpty
        ? 57
        : ((progressItems.fold<double>(0, (sum, t) => sum + t.progress!) /
                    progressItems.length) *
                100)
            .round();
    final urgentCount = activeTasks.where((t) {
      if (t.isUrgent) return true;
      final days = int.tryParse(t.dueBadge.replaceAll(RegExp(r'[^0-9]'), ''));
      return days != null && days < 6;
    }).length;
    final collegeCount = activeTasks.where((t) => t.isCollegeTask).length;
    final personalCount = activeTasks.where((t) => !t.isCollegeTask).length;
    final teamCount = activeTasks.where((t) => t.isTeamTask).length;

    final leftOverviewColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (featuredTask != null) ...[
          DesktopHeroFocusCard(
            featuredTask: featuredTask,
            onContinueTap: () => _openEditTask(featuredTask),
          ),
          const SizedBox(height: 24),
        ],
        DesktopOngoingTasksSection(
          tasks: filteredTasks,
          totalPendingCount: totalPendingCount,
          collegeCount: collegeCount,
          personalCount: personalCount,
          teamCount: teamCount,
          usedTagLabels: activeTasks
              .expand((t) => t.tags.map((tag) => tag.label.trim().toLowerCase()))
              .toSet(),
          selectedCategory: _selectedCategory,
          selectedTags: _selectedTagFilters,
          onCategorySelected: _onCategorySelected,
          onSelectedTagsChanged: (tags) {
            setState(() => _selectedTagFilters = tags);
          },
          onSeeAllTap: () => _onTabSelected(1),
          onTaskTap: _openEditTask,
          onTaskToggleComplete: _handleTaskCompleted,
          onClearFilterTap: () {
            setState(() {
              _selectedCategory = 'All';
              _selectedTagFilters = const [];
              _desktopSearchQuery = '';
            });
          },
        ),
      ],
    );

    final statsPanel = DesktopStatsPanel(
      fallbackSchedule: _schedules.first,
      avgProgressPercent: avgProgress,
      pendingCount: totalPendingCount,
      completedCount: completedCount,
      urgentDeadlineCount: urgentCount,
      collegeTaskCount: collegeCount,
      personalTaskCount: personalCount,
      onScheduleSeeAllTap: () => _onTabSelected(3),
      onEditSchedule: _openEditSchedule,
      onToggleScheduleAlert: _toggleScheduleAlert,
      onSmartPriorityTap: () => _onTabSelected(5),
    );

    final dashboardOverviewContent = LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth >= 900.0;
        final statsWidth = constraints.maxWidth >= 1120 ? 350.0 : 310.0;

        return SingleChildScrollView(
          key: const ValueKey('desktop_homepage_scroll'),
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(28),
            context.rSpacing(22),
            context.rSpacing(28),
            context.rSpacing(28),
          ),
          child: sideBySide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: leftOverviewColumn),
                    const SizedBox(width: 24),
                    SizedBox(width: statsWidth, child: statsPanel),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftOverviewColumn,
                    const SizedBox(height: 24),
                    statsPanel,
                  ],
                ),
        );
      },
    );

    return _wrapWithPersonalTaskSlideDrawer(dashboardOverviewContent);
  }
}
