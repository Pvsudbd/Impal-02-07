import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_categories_section.dart';
import '../dashboard/widgets/home_header.dart';
import '../dashboard/widgets/home_parallax_scroll.dart';
import '../profile/models/user_profile_model.dart';
import '../team/create_task_team.dart' show CreateTaskTeamPage;
import '../team/dashboard_team_page.dart';
import '../team/models/team_member_model.dart';
import '../team/models/team_model.dart';
import '../team/models/team_repository.dart';
import '../team/models/team_task_repository.dart';
import '../team/widgets/desktop/desktop_team_task_modal.dart';
import 'edit_task.dart';
import 'models/tag_repository.dart';
import 'models/task_repository.dart';
import 'widgets/task_expandable_card.dart';
import 'widgets/task_filter_bar.dart';
import 'widgets/task_timeline_summary.dart';

// Re-exports & Aliases for backward compatibility
export 'edit_task.dart';
export 'models/task_item_model.dart';
export 'widgets/task_expandable_card.dart';

typedef Task = TaskPage;

/// Main Task Page in IMPAL Smart Task Manager.
///
/// Can be used as a standalone screen or renders the shared Single Shell
/// HomePage with initialTab: 1 for smooth navbar sliding animations.
class TaskPage extends StatelessWidget {
  final String userName;
  final String userInitials;
  final bool isStandalone;
  final String? initialFocusTaskId;
  final String? initialFocusTitle;

  const TaskPage({
    super.key,
    this.userName = 'Jarvis',
    this.userInitials = 'JS',
    this.isStandalone = false,
    this.initialFocusTaskId,
    this.initialFocusTitle,
  });

  @override
  Widget build(BuildContext context) {
    if (!isStandalone || context.isDesktop) {
      return HomePage(userName: userName, initialTab: 1);
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            TaskContentView(
              userName: userName,
              userInitials: userInitials,
              showBackButton: false,
              initialFocusTaskId: initialFocusTaskId,
              initialFocusTitle: initialFocusTitle,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ImpalBottomNavBar(
                currentTab: 1,
                userName: userName,
                onTabSelected: (index) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => HomePage(
                        userName: userName,
                        initialTab: index,
                      ),
                    ),
                    (route) => false,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable Task Content View embeddable into HomePage or standalone views.
///
/// Features:
/// - TaskHeader with greeting and pending counter
/// - Priority Timeline summary (3 High, 1 Medium, 2 Low)
/// - Compact TaskFilterBar (All, Today, Next 7 Days, Overdue)
/// - Add Task button navigating to CreateTaskPage
/// - Today Task list with Expandable Home-style Cards
class TaskContentView extends StatefulWidget {
  final String userName;
  final String userInitials;
  final bool showBackButton;
  final VoidCallback? onBack;
  final String? initialFocusTaskId;
  final String? initialFocusTitle;
  final ScrollController? scrollController;

  const TaskContentView({
    super.key,
    this.userName = 'Jarvis',
    this.userInitials = 'JS',
    this.showBackButton = false,
    this.onBack,
    this.initialFocusTaskId,
    this.initialFocusTitle,
    this.scrollController,
  });

  @override
  State<TaskContentView> createState() => _TaskContentViewState();
}

class _TaskContentViewState extends State<TaskContentView> {
  final TaskRepository _repository = TaskRepository();
  final TeamTaskRepository _teamTaskRepository = TeamTaskRepository();
  ScrollController? _internalScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? (_internalScrollController ??= ScrollController());
  final GlobalKey _focusTaskKey = GlobalKey();
  bool _didScrollToFocus = false;

  bool _isFocusTask(TaskItemModel task) {
    final targetId = widget.initialFocusTaskId?.trim();
    if (targetId != null && targetId.isNotEmpty) {
      if (task.id == targetId || task.id == 'team_task_$targetId') {
        return true;
      }
    }
    final targetTitle = widget.initialFocusTitle?.trim().toLowerCase();
    if (targetTitle != null && targetTitle.isNotEmpty) {
      final t = task.title.trim().toLowerCase();
      if (t == targetTitle ||
          t.contains(targetTitle) ||
          targetTitle.contains(t)) {
        return true;
      }
    }
    return false;
  }
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  String? _currentUserId;
  String _selectedFilter = 'Today';
  String? _selectedPriority;
  String _selectedCategory = 'All';
  List<String> _selectedTagFilters = const [];
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  bool _isCompletedExpanded = false;
  List<TaskItemModel> _cachedMergedTasks = const [];
  int _cachedHighCount = 0;
  int _cachedMediumCount = 0;
  int _cachedLowCount = 0;

  void _rebuildMergedTaskCache() {
    final merged = _teamTaskRepository.mergeVisibleTasksForUser(
      userName: widget.userName,
      userId: _currentUserId,
      baseTasks: _repository.tasks,
      teams: TeamRepository().teams,
    );
    int high = 0;
    int medium = 0;
    int low = 0;
    for (final task in merged) {
      if (task.isCompleted) continue;
      switch (task.priority) {
        case TaskPriorityLevel.high:
          high++;
          break;
        case TaskPriorityLevel.medium:
          medium++;
          break;
        case TaskPriorityLevel.low:
          low++;
          break;
      }
    }
    _cachedMergedTasks = merged;
    _cachedHighCount = high;
    _cachedMediumCount = medium;
    _cachedLowCount = low;
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialFocusTaskId != null || widget.initialFocusTitle != null) {
      _selectedFilter = 'All';
    }
    _repository.init();
    TaskTagRepository().init();
    _repository.fetchTasksFromApi();
    _repository.addListener(_onRepositoryChanged);
    _teamTaskRepository.init();
    _teamTaskRepository.addListener(_onRepositoryChanged);
    TeamRepository().teamsNotifier.addListener(_onTeamsChanged);
    TeamRepository().fetchTeamsFromApi().then((_) async {
      if (!mounted) return;
      await _teamTaskRepository.syncTeamsTasksIfNeeded(TeamRepository().teams);
      await TeamRepository()
          .preloadAllTeamMembers(fallbackUserName: widget.userName);
      if (mounted) {
        setState(() => _rebuildMergedTaskCache());
      }
    });
    _teamTaskRepository.syncTeamsTasksIfNeeded(TeamRepository().teams);
    _teamTaskRepository.resolveCurrentUserId().then((id) {
      if (!mounted || id == null || id.isEmpty) return;
      setState(() {
        _currentUserId = id;
        _rebuildMergedTaskCache();
      });
    });
    _rebuildMergedTaskCache();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    _teamTaskRepository.removeListener(_onRepositoryChanged);
    TeamRepository().teamsNotifier.removeListener(_onTeamsChanged);
    _internalScrollController?.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  static const List<CategoryItem> _categoryRoots = [
    CategoryItem(name: 'College', count: '0', icon: Icons.school_rounded),
    CategoryItem(name: 'Personal', count: '0', icon: Icons.person_rounded),
  ];

  void _onRepositoryChanged() {
    if (mounted) {
      setState(() => _rebuildMergedTaskCache());
    }
  }

  void _onTeamsChanged() {
    _teamTaskRepository.syncTeamsTasksIfNeeded(TeamRepository().teams);
    if (mounted) {
      setState(() => _rebuildMergedTaskCache());
    }
  }

  List<TaskItemModel> _computeScopedTasks(List<TaskItemModel> allTasks) {
    var list = allTasks;
    if (_selectedFilter == 'Today') {
      final now = DateTime.now();
      list = list.where((t) {
        final d = t.deadlineDate;
        final isSameDay =
            d.year == now.year && d.month == now.month && d.day == now.day;
        final badge = t.durationBadge.trim().toLowerCase();
        final isTodayBadge =
            badge.endsWith('h') || badge == '<1h' || badge == '0d';
        return isSameDay || isTodayBadge;
      }).toList();
    } else if (_selectedFilter == 'Next 7 Days') {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final weekEnd = todayStart.add(const Duration(days: 7));
      list = list.where((t) {
        if (t.isOverdue || t.durationBadge.trim().toLowerCase() == 'overdue') {
          return false;
        }
        final d = DateTime(
          t.deadlineDate.year,
          t.deadlineDate.month,
          t.deadlineDate.day,
        );
        return !d.isBefore(todayStart) && !d.isAfter(weekEnd);
      }).toList();
    } else if (_selectedFilter == 'Overdue') {
      list = list
          .where((t) =>
              t.isOverdue || t.durationBadge.toLowerCase() == 'overdue')
          .toList();
    }

    if (_selectedPriority != null) {
      list = list
          .where((t) =>
              t.priorityLabel.toLowerCase() ==
              _selectedPriority!.toLowerCase())
          .toList();
    }

    return list;
  }

  List<TaskItemModel> _applyCategoryAndSearchFilters(List<TaskItemModel> scoped) {
    var list = scoped;

    if (_selectedCategory == 'College') {
      list = list.where((t) => t.isCollegeTask).toList();
    } else if (_selectedCategory == 'Personal') {
      list = list.where((t) => !t.isCollegeTask).toList();
    } else if (_selectedCategory == 'Team') {
      list = list.where((t) => t.isTeamTask).toList();
    }

    if (_selectedTagFilters.isNotEmpty) {
      final selectedLower =
          _selectedTagFilters.map((e) => e.trim().toLowerCase()).toSet();
      list = list
          .where(
            (t) => t.tags.any(
              (tag) => selectedLower.contains(tag.label.trim().toLowerCase()),
            ),
          )
          .toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      list = list
          .where(
            (t) => IconExpandSearchToolbar.matchesQuery(
              query: _searchQuery,
              title: t.title,
              leadingField: t.course,
              prefixTags: t.tags.map((tag) => tag.label).toList(),
              substringFields: [t.teamName],
            ),
          )
          .toList();
    }

    return list;
  }

  void _toggleTaskCompletion(TaskItemModel task) {
    HapticFeedback.lightImpact();
    final willComplete = !task.isCompleted;
    if (task.id.startsWith('team_task_')) {
      final realId = task.id.replaceFirst('team_task_', '');
      _teamTaskRepository.toggleTaskCompletion(teamCode: '', taskId: realId);
    } else {
      _repository.toggleTaskCompletion(task.id);
    }
    if (!willComplete && mounted) {
      PopUpPemberitahuan.taskReopened(context, taskName: task.title);
    }
  }

  bool _canEditTaskItem(TaskItemModel task) {
    if (!task.isTeamTask) return true;
    final team = TeamRepository().resolveTeamForTask(
      teamName: task.effectiveTeamName,
      course: task.course,
      title: task.title,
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

  Future<void> _openEditTask(TaskItemModel task) async {
    if (task.isTeamTask) {
      final team = TeamRepository().resolveTeamForTask(
            teamName: task.effectiveTeamName,
            course: task.course,
            title: task.title,
          ) ??
          const TeamModel(
            id: '1',
            name: 'Kelompok - IMPAL',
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

      final teamTasks = _teamTaskRepository.getTasks(lookupKey);
      if (teamTasks.isEmpty) {
        _teamTaskRepository.fetchTasksFromApi(lookupKey);
      }

      final mappedPriority = task.priority == TaskPriorityLevel.high
          ? TaskPriority.high
          : (task.priority == TaskPriorityLevel.low
              ? TaskPriority.low
              : TaskPriority.medium);
      final rawTaskId = task.id.startsWith('team_task_')
          ? task.id.replaceFirst('team_task_', '')
          : task.id;
      final existingTeamTask = teamTasks
              .where((t) =>
                  (rawTaskId.isNotEmpty && t.id == rawTaskId) ||
                  (task.id.isNotEmpty && t.id == task.id) ||
                  t.title.trim().toLowerCase() ==
                      task.title.trim().toLowerCase())
              .firstOrNull ??
          TeamTaskModel(
            id: rawTaskId.isNotEmpty
                ? rawTaskId
                : 'tt_${DateTime.now().millisecondsSinceEpoch}',
            title: task.title,
            priority: mappedPriority,
            assignedTo: widget.userName,
            assigneeColor: const Color(0xFF63CDDA),
            timeRange: task.formattedDeadline,
            isDone: task.isCompleted,
            description: task.notes,
            deadline: task.deadlineDate,
            tags: task.tags,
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
            _teamTaskRepository.updateTask(lookupKey, updatedTask);
          },
        );
      } else {
        await Navigator.of(context).push<TeamTaskModel>(
          MaterialPageRoute(
            builder: (_) => CreateTaskTeamPage(
              existingTask: existingTeamTask,
              userName: widget.userName,
              userInitials: widget.userInitials,
              teamCode: lookupKey,
              teamName: team.name,
              groupMembers: members,
              canDelete: canDelete,
              onTaskUpdated: (updatedTask) {
                _teamTaskRepository.updateTask(lookupKey, updatedTask);
              },
            ),
          ),
        );
      }
      return;
    }

    final updatedTask = await Navigator.of(context).push<TaskItemModel>(
      MaterialPageRoute(
        builder: (_) => EditTaskPage(
          task: task,
          userInitials: widget.userInitials,
          onTaskUpdated: (updated) {
            _repository.updateTask(updated);
          },
        ),
      ),
    );

    if (updatedTask != null && mounted) {
      _repository.updateTask(updatedTask);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allMergedTasks = _cachedMergedTasks;
    final highCount = _cachedHighCount;
    final mediumCount = _cachedMediumCount;
    final lowCount = _cachedLowCount;

    final scopedTasks = _computeScopedTasks(allMergedTasks);
    int scopedActiveCount = 0;
    int scopedCollegeCount = 0;
    int scopedPersonalCount = 0;
    int scopedTeamCount = 0;
    for (final t in scopedTasks) {
      if (t.isCompleted) continue;
      scopedActiveCount++;
      if (t.isCollegeTask) {
        scopedCollegeCount++;
      } else {
        scopedPersonalCount++;
      }
      if (t.isTeamTask) scopedTeamCount++;
    }

    final filteredTasks = _applyCategoryAndSearchFilters(scopedTasks);
    final activeTasks = filteredTasks.where((t) => !t.isCompleted).toList()
      ..sort(TaskItemModel.compareTaskDeadlines);
    final completedTasks = filteredTasks.where((t) => t.isCompleted).toList()
      ..sort(TaskItemModel.compareTaskDeadlines);
    final hasAnyTasks = activeTasks.isNotEmpty || completedTasks.isNotEmpty;

    return ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          _repository.fetchTasksFromApi(force: true),
          TeamRepository().fetchTeamsFromApi(force: true).then((_) async {
            await _teamTaskRepository.syncTeamsTasksIfNeeded(
              TeamRepository().teams,
              force: true,
            );
          }),
        ]);
        if (mounted) {
          setState(() {});
        }
      },
      child: HomeParallaxScroll(
        scrollViewKey: const ValueKey('task_dashboard_scroll'),
        parallaxLayerKey: const ValueKey('task_overview_parallax_layer'),
        foregroundSheetKey: const ValueKey('task_today_foreground_sheet'),
        foregroundPadding: const EdgeInsets.fromLTRB(20, 7.5, 20, 0),
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        controller: _scrollController,
        header: HomeHeader(
          userName: widget.userName,
          subtitle: 'Task',
        ),
        scheduleSection: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 2. Task Overview Summary Cards
              TaskTimelineSummary(
                highCount: highCount,
                mediumCount: mediumCount,
                lowCount: lowCount,
                selectedPriority: _selectedPriority,
                onPrioritySelected: (p) =>
                    setState(() => _selectedPriority = p),
              ),
              const SizedBox(height: TaskTimelineSummary.filterBarSpacing),

              // 3. Sliding Thumb Day Filter Tabs (All, Today, Next 7 Days, Overdue)
              TaskFilterBar(
                selectedFilter: _selectedFilter,
                onFilterSelected: (f) => setState(() => _selectedFilter = f),
              ),
            ],
          ),
        ),
        ongoingSlivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 4. Standardized Section Heading ('Today Task') + Single Search Icon
                _buildSectionToolbar(context),
                const SizedBox(height: 5.5),

                // 5. Inline Category & Tag Filter Strip matching HomePage
                HomeCategoriesSection(
                  categories: _categoryRoots,
                  selectedCategory: _selectedCategory,
                  selectedTags: _selectedTagFilters,
                  allTabKey: const ValueKey('tag_filter_all'),
                  onCategorySelected: (cat) {
                    setState(() {
                      if (cat == 'All') {
                        _selectedCategory = 'All';
                        _selectedTagFilters = const [];
                      } else {
                        _selectedCategory =
                            _selectedCategory == cat ? 'All' : cat;
                      }
                    });
                  },
                  onSelectedTagsChanged: (tags) {
                    setState(() => _selectedTagFilters = tags);
                  },
                  totalCount: scopedActiveCount,
                  collegeCount: scopedCollegeCount,
                  personalCount: scopedPersonalCount,
                  teamCount: scopedTeamCount,
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),

          // 6. Active Task Cards + Collapsible Completed (N) Drawer
          if (!hasAnyTasks)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: context.rSpacing(20)),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rSpacing(20),
                    vertical: context.rSpacing(28),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.borderSubtle,
                      width: 0.5,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: _searchQuery.trim().isNotEmpty
                              ? AppColors.primaryAccent.withValues(alpha: 0.15)
                              : AppColors.primary.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _searchQuery.trim().isNotEmpty
                              ? Icons.search_off_rounded
                              : Icons.check_circle_outline_rounded,
                          color: _searchQuery.trim().isNotEmpty
                              ? AppColors.primaryAccent
                              : AppColors.primary,
                          size: 28,
                        ),
                      ),
                      SizedBox(height: context.rSpacing(12)),
                      Text(
                        _searchQuery.trim().isNotEmpty
                            ? 'No Matching Tasks'
                            : 'No Tasks Found',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.rFont(16, min: 14, max: 18),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: context.rSpacing(6)),
                      Text(
                        _searchQuery.trim().isNotEmpty
                            ? 'No tasks match "$_searchQuery". Try searching with another keyword.'
                            : 'No tasks match the selected filter criteria.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: context.rFont(12, min: 11, max: 13),
                          fontFamily: 'Inter',
                        ),
                      ),
                      SizedBox(height: context.rSpacing(14)),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            if (_searchQuery.trim().isNotEmpty) {
                              _searchQuery = '';
                              _searchController.clear();
                            } else {
                              _selectedFilter = 'All';
                              _selectedPriority = null;
                              _selectedCategory = 'All';
                              _selectedTagFilters = const [];
                            }
                          });
                        },
                        icon: Icon(
                          _searchQuery.trim().isNotEmpty
                              ? Icons.clear_rounded
                              : Icons.refresh_rounded,
                          size: 16,
                        ),
                        label: Text(
                          _searchQuery.trim().isNotEmpty
                              ? 'Clear Search'
                              : 'Reset Filter',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryAccent,
                          side: const BorderSide(
                            color: AppColors.primaryAccent,
                            width: 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            if (activeTasks.isNotEmpty)
              SliverList.builder(
                itemCount: activeTasks.length,
                itemBuilder: (context, i) {
                  final isFocus = _isFocusTask(activeTasks[i]);
                  if (isFocus && !_didScrollToFocus) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted || _didScrollToFocus) return;
                      final ctx = _focusTaskKey.currentContext;
                      if (ctx != null && _scrollController.hasClients) {
                        _didScrollToFocus = true;
                        final box = ctx.findRenderObject() as RenderBox?;
                        if (box != null) {
                          final pos = box.localToGlobal(Offset.zero);
                          final target = (_scrollController.offset +
                                  pos.dy -
                                  140.0)
                              .clamp(
                            0.0,
                            _scrollController.position.maxScrollExtent,
                          );
                          _scrollController.animateTo(
                            target,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOutCubic,
                          );
                        }
                      }
                    });
                  }
                  return RepaintBoundary(
                    child: TaskExpandableCard(
                      key: isFocus
                          ? _focusTaskKey
                          : ValueKey('task_card_${activeTasks[i].id}'),
                      task: activeTasks[i],
                      isInitiallyExpanded: isFocus,
                      isLast: i == activeTasks.length - 1,
                      enablePeekHint: i == 0,
                      onEdit: _canEditTaskItem(activeTasks[i])
                          ? () => _openEditTask(activeTasks[i])
                          : null,
                      onToggleCompletion: () =>
                          _toggleTaskCompletion(activeTasks[i]),
                    ),
                  );
                },
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    context.rSpacing(8),
                    0,
                    context.rSpacing(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.statusCompleted,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'All active tasks in this view are completed.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: context.rFont(12.5, min: 11, max: 14),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (completedTasks.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _buildCompletedSection(context, completedTasks),
                ),
              ),
          ],

          // Bottom clearance for the floating navigation bar & software keyboard
          SliverToBoxAdapter(
            child: KeyboardBottomSpacer(
              minHeight: context.rSpacing(116),
              extraInsetPadding: context.rSpacing(24),
            ),
          ),
        ],
      ),
    );
}

  Widget _buildSectionToolbar(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => IconExpandSearchToolbar(
        maxWidth: constraints.maxWidth,
        height: 36,
        collapsedSize: 36,
        expandedHeight: 40,
        isExpanded: _isSearchExpanded,
        focusNode: _searchFocusNode,
        controller: _searchController,
        hintText: 'Search tasks...',
        expandButtonKey: const ValueKey('task_search_expand_btn'),
        expandedBoxKey: const ValueKey('task_toolbar_search_expanded'),
        textFieldKey: const ValueKey('task_search_bar'),
        clearButtonKey: const ValueKey('task_search_clear_btn'),
        collapseButtonKey: const ValueKey('task_search_collapse_btn'),
        onExpand: () => setState(() => _isSearchExpanded = true),
        onCollapse: () {
          _searchFocusNode.unfocus();
          _searchController.clear();
          setState(() {
            _searchQuery = '';
            _isSearchExpanded = false;
          });
        },
        onQueryChanged: (q) => setState(() => _searchQuery = q),
        leadingToolbar: Text(
          _selectedFilter == 'Today'
              ? 'Today Task'
              : '$_selectedFilter Tasks',
          key: const ValueKey('task_toolbar_collapsed'),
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
    );
  }

  Widget _buildCompletedSection(
    BuildContext context,
    List<TaskItemModel> completedTasks,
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
            key: const ValueKey('task_completed_section_toggle'),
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
        _FoldDownTagTray(
          isOpen: _isCompletedExpanded,
          child: Padding(
            key: const ValueKey('task_completed_section_list'),
            padding: EdgeInsets.only(top: context.rSpacing(10)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < completedTasks.length; i++)
                  TaskExpandableCard(
                    key: ValueKey('task_card_${completedTasks[i].id}'),
                    task: completedTasks[i],
                    isLast: i == completedTasks.length - 1,
                    enablePeekHint: false,
                    onEdit: _canEditTaskItem(completedTasks[i])
                        ? () => _openEditTask(completedTasks[i])
                        : null,
                    onToggleCompletion: () =>
                        _toggleTaskCompletion(completedTasks[i]),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 3D origami Fold-Down unroll container adapted from `flutter_motion_studio`
/// (`fold_down_menu.dart`).
class _FoldDownTagTray extends StatefulWidget {
  final bool isOpen;
  final Widget child;

  const _FoldDownTagTray({
    required this.isOpen,
    required this.child,
  });

  @override
  State<_FoldDownTagTray> createState() => _FoldDownTagTrayState();
}

class _FoldDownTagTrayState extends State<_FoldDownTagTray>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.isOpen ? 1.0 : 0.0,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.2, 0.9, 0.3, 1.0),
      reverseCurve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _FoldDownTagTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen == oldWidget.isOpen) return;
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableMotion) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
    } else if (widget.isOpen) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final progress =
              disableMotion ? (widget.isOpen ? 1.0 : 0.0) : _animation.value;
          if (progress <= 0.001) return const SizedBox.shrink();

          return ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: progress,
              child: Opacity(
                opacity: progress.clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateX((1.0 - progress) * -0.45),
                  child: child,
                ),
              ),
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}


