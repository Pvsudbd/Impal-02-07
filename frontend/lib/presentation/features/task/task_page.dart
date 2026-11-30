import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_search_bar.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_header.dart';
import '../smart_system/models/smart_priority_repository.dart';
import '../smart_system/smart_priority_page.dart';
import '../team/dashboard_team_page.dart';
import '../team/models/team_model.dart';
import '../team/models/team_repository.dart';
import '../team/models/team_task_repository.dart';
import 'create_task.dart';
import 'models/tag_repository.dart';
import 'models/task_repository.dart';
import 'widgets/task_expandable_card.dart';
import 'widgets/task_filter_bar.dart';
import 'widgets/task_tag_picker.dart';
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

  const TaskPage({
    super.key,
    this.userName = 'Jarvis',
    this.userInitials = 'JS',
    this.isStandalone = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isStandalone || context.isDesktop) {
      return HomePage(userName: userName, initialTab: 1);
    }

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            TaskContentView(
              userName: userName,
              userInitials: userInitials,
              showBackButton: false,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ImpalBottomNavBar(
                currentTab: 1,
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

  const TaskContentView({
    super.key,
    this.userName = 'Jarvis',
    this.userInitials = 'JS',
    this.showBackButton = false,
    this.onBack,
  });

  @override
  State<TaskContentView> createState() => _TaskContentViewState();
}

class _TaskContentViewState extends State<TaskContentView> {
  final TaskRepository _repository = TaskRepository();
  final TeamTaskRepository _teamTaskRepository = TeamTaskRepository();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();
  final OverlayPortalController _tagOverlayController =
      OverlayPortalController();
  final LayerLink _tagMenuLink = LayerLink();
  String _selectedFilter = 'Today';
  String? _selectedPriority;
  List<String> _selectedTagFilters = const [];
  String _searchQuery = '';
  bool _isTagTrayOpen = false;
  bool _isSearchExpanded = false;
  bool _isCompletedExpanded = false;

  @override
  void initState() {
    super.initState();
    _repository.init();
    TaskTagRepository().init();
    _repository.fetchTasksFromApi();
    _repository.addListener(_onRepositoryChanged);
    _teamTaskRepository.init();
    _teamTaskRepository.addListener(_onRepositoryChanged);
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    _teamTaskRepository.removeListener(_onRepositoryChanged);
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onRepositoryChanged() {
    if (mounted) setState(() {});
  }

  void _toggleTagMenu() {
    if (_isTagTrayOpen) {
      _closeTagMenu();
    } else {
      setState(() => _isTagTrayOpen = true);
      if (!_tagOverlayController.isShowing) {
        _tagOverlayController.show();
      }
    }
  }

  void _closeTagMenu({bool immediate = false}) {
    if (!_isTagTrayOpen && !_tagOverlayController.isShowing) return;
    setState(() => _isTagTrayOpen = false);
    if (immediate && _tagOverlayController.isShowing) {
      _tagOverlayController.hide();
    }
  }

  List<TaskItemModel> get _filteredTasks {
    // 1. Personal & College tasks, plus Team projects in TaskRepository assigned to user
    final repoTasks = _repository.tasks.where((t) {
      if (!t.isTeamTask) return true;
      return t.isAssignedToUser;
    }).toList();

    // 2. Team tasks from TeamTaskRepository assigned to current user
    final teamTasks = _teamTaskRepository.getAssignedTaskItemsForUser(
      widget.userName,
      repoTasks,
    );

    var list = [...repoTasks, ...teamTasks];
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
      list = list.where((t) => t.priority != TaskPriorityLevel.low).toList();
    } else if (_selectedFilter == 'Overdue') {
      list = list.where((t) => t.isOverdue || t.durationBadge.toLowerCase() == 'overdue').toList();
    }

    if (_selectedPriority != null) {
      list = list
          .where((t) =>
              t.priorityLabel.toLowerCase() ==
              _selectedPriority!.toLowerCase())
          .toList();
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
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((t) {
        final titleMatch = t.title.toLowerCase().contains(q);
        final courseMatch = t.course.toLowerCase().contains(q);
        final notesMatch = t.notes.toLowerCase().contains(q);
        final subtitleMatch = t.subtitle?.toLowerCase().contains(q) ?? false;
        final teamMatch = t.teamName?.toLowerCase().contains(q) ?? false;
        final tagsMatch =
            t.tags.any((tag) => tag.label.toLowerCase().contains(q));
        return titleMatch ||
            courseMatch ||
            notesMatch ||
            subtitleMatch ||
            teamMatch ||
            tagsMatch;
      }).toList();
    }

    return list;
  }

  List<TaskItemModel> get _activeTasks {
    final active = _filteredTasks.where((t) => !t.isCompleted).toList();
    active.sort(TaskItemModel.compareTaskDeadlines);
    return active;
  }

  List<TaskItemModel> get _completedTasks {
    final completed = _filteredTasks.where((t) => t.isCompleted).toList();
    completed.sort(TaskItemModel.compareTaskDeadlines);
    return completed;
  }

  void _toggleTaskCompletion(TaskItemModel task) {
    HapticFeedback.lightImpact();
    final willComplete = !task.isCompleted;
    if (task.id.startsWith('team_task_')) {
      final realId = task.id.replaceFirst('team_task_', '');
      _teamTaskRepository.toggleTaskDone('7X29', realId);
    } else {
      _repository.toggleTaskCompletion(task.id);
    }
    if (!willComplete && mounted) {
      PopUpPemberitahuan.taskReopened(context, taskName: task.title);
    }
  }

  Future<void> _openCreateTask() async {
    final newTask = await Navigator.of(context).push<TaskItemModel>(
      MaterialPageRoute(
        builder: (_) => CreateTaskPage(
          userInitials: widget.userInitials,
          onTaskCreated: (task) {
            _repository.addTask(task);
          },
        ),
      ),
    );

    if (newTask != null && mounted) {
      if (!_repository.tasks.any((t) => t.id == newTask.id)) {
        _repository.addTask(newTask);
      }
    }
  }

  Future<void> _openEditTask(TaskItemModel task) async {
    if (task.isTeamTask) {
      final team = TeamRepository().teams.firstWhere(
        (t) => task.title.toLowerCase().contains(t.name.toLowerCase().replaceAll('kelompok - ', '').trim()),
        orElse: () => TeamRepository().teams.isNotEmpty
            ? TeamRepository().teams.first
            : const TeamModel(
                id: '1',
                name: 'Kelompok - IMPAL',
                memberColors: [
                  Color(0xFFF3A683),
                  Color(0xFF786FA6),
                  Color(0xFF63CDDA),
                ],
              ),
      );

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DashboardTeamPage(
            userName: widget.userName,
            teamName: team.name,
            teamId: team.id,
            teamCode: (team.inviteCode != null && team.inviteCode!.isNotEmpty)
                ? team.inviteCode!
                : team.id,
            memberColors: team.memberColors,
            isStandalone: true,
          ),
        ),
      );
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
    int highCount = 0;
    int mediumCount = 0;
    int lowCount = 0;

    final allPersonalAndAssigned = _repository.tasks.where((t) {
      if (!t.isTeamTask) return true;
      return t.isAssignedToUser;
    }).toList();

    final teamTasks = _teamTaskRepository.getAssignedTaskItemsForUser(
      widget.userName,
      allPersonalAndAssigned,
    );

    for (final task in [...allPersonalAndAssigned, ...teamTasks]) {
      switch (task.priority) {
        case TaskPriorityLevel.high:
          highCount++;
          break;
        case TaskPriorityLevel.medium:
          mediumCount++;
          break;
        case TaskPriorityLevel.low:
          lowCount++;
          break;
      }
    }

    final activeTasks = _activeTasks;
    final completedTasks = _completedTasks;
    final hasAnyTasks = activeTasks.isNotEmpty || completedTasks.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () async {
        await _repository.fetchTasksFromApi();
      },
      color: AppColors.primary,
      backgroundColor: AppColors.bgCard,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(20),
            context.rSpacing(14),
            context.rSpacing(20),
            0,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // 1. Unified Home Header
              HomeHeader(
                userName: widget.userName,
                subtitle: 'Task',
              ),
              SizedBox(height: context.rSpacing(18)),

              // 2. Timeline Summary Cards with circular AI Priority icon + "+ Add Task" on header row
              TaskTimelineSummary(
                highCount: highCount,
                mediumCount: mediumCount,
                lowCount: lowCount,
                selectedPriority: _selectedPriority,
                onPrioritySelected: (p) => setState(() => _selectedPriority = p),
                trailingHeader: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildAiPriorityIconButton(context),
                    const SizedBox(width: 4),
                    _buildAddTaskPill(context),
                  ],
                ),
              ),
              SizedBox(height: context.rSpacing(14)),

              // 3. Sliding Thumb Day Filter Tabs (All, Today, Next 7 Days, Overdue)
              TaskFilterBar(
                selectedFilter: _selectedFilter,
                onFilterSelected: (f) => setState(() => _selectedFilter = f),
              ),
              SizedBox(height: context.rSpacing(12)),

              // 4. Unified Section Header + Floating Staggered Tags Dropdown + IconExpand Search
              _buildSectionToolbar(context),
              SizedBox(height: context.rSpacing(12)),
            ]),
          ),
        ),

        // 6. Active Task Cards + Collapsible Completed (N) Drawer
        if (!hasAnyTasks)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.rSpacing(20),
                vertical: context.rSpacing(20),
              ),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: context.rSpacing(20),
                  vertical: context.rSpacing(28),
                ),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderSubtle, width: 0.5),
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
                          } else {
                            _selectedFilter = 'All';
                            _selectedPriority = null;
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
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: context.rSpacing(20),
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final task = activeTasks[index];
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: context.rSpacing(10),
                      ),
                      child: TaskExpandableCard(
                        key: ValueKey('task_card_${task.id}'),
                        task: task,
                        isLast: index == activeTasks.length - 1,
                        enablePeekHint: index == 0,
                        onEdit: () => _openEditTask(task),
                        onToggleCompletion: () => _toggleTaskCompletion(task),
                      ),
                    );
                  },
                  childCount: activeTasks.length,
                ),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  context.rSpacing(20),
                  context.rSpacing(8),
                  context.rSpacing(20),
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
                padding: EdgeInsets.fromLTRB(
                  context.rSpacing(20),
                  context.rSpacing(4),
                  context.rSpacing(20),
                  0,
                ),
                child: _buildCompletedSection(context, completedTasks),
              ),
            ),
        ],

        // Bottom clearance for the scooped navigation bar
        SliverToBoxAdapter(
          child: SizedBox(height: context.rSpacing(100)),
        ),
      ],
    ),
  );
}

  Widget _buildAddTaskPill(BuildContext context) {
    return _TactileScaleTap(
      key: const ValueKey('add_task_button'),
      onTap: _openCreateTask,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.primaryGradientStart,
              AppColors.primaryGradientEnd,
            ],
          ),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.add_rounded,
              size: 16,
              color: Colors.white,
            ),
            const SizedBox(width: 4),
            Text(
              'Add Task',
              style: TextStyle(
                color: Colors.white,
                fontSize: context.rFont(12, min: 11, max: 13.5),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiPriorityIconButton(BuildContext context) {
    return ListenableBuilder(
      listenable: SmartPriorityRepository.instance,
      builder: (context, _) {
        final isEngineActive = SmartPriorityRepository.instance.isEngineActive;

        return Semantics(
          button: true,
          label: 'AI Smart Priority',
          child: Tooltip(
            message: isEngineActive
                ? 'AI Smart Priority (Mamdani CoG)'
                : 'AI Smart Priority',
            child: _TactileScaleTap(
              key: const ValueKey('mobile_ai_smart_priority_pill'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SmartPriorityPage(userName: widget.userName),
                  ),
                );
              },
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.borderSubtle,
                            width: 0.75,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          isEngineActive
                              ? Icons.psychology_rounded
                              : Icons.psychology_outlined,
                          size: 18,
                          color: isEngineActive
                              ? AppColors.primaryAccent
                              : AppColors.textMuted,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: isEngineActive
                                ? const Color(0xFF10B981)
                                : const Color(0xFF64748B),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.bgPrimary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionToolbar(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final int selectedTagCount = _selectedTagFilters.length;
    final activeTagModel = selectedTagCount == 1
        ? TaskTagRepository().findByLabel(_selectedTagFilters.first)
        : null;
    final String tagButtonLabel = selectedTagCount == 0
        ? 'Tags'
        : selectedTagCount == 1
            ? (activeTagModel?.label ?? _selectedTagFilters.first)
            : '$selectedTagCount';

    return LayoutBuilder(
      builder: (context, constraints) => OverlayPortal(
        controller: _tagOverlayController,
        overlayChildBuilder: (overlayContext) => _FloatingStaggeredTagPopover(
          link: _tagMenuLink,
          trayWidth: constraints.maxWidth,
          isOpen: _isTagTrayOpen,
          selectedTags: _selectedTagFilters,
          onSelectedTagsChanged: (tags) {
            setState(() => _selectedTagFilters = tags);
          },
          onAllTagsCleared: _closeTagMenu,
          onDismissRequested: _closeTagMenu,
          onDismissAnimationComplete: () {
            if (mounted &&
                !_isTagTrayOpen &&
                _tagOverlayController.isShowing) {
              _tagOverlayController.hide();
            }
          },
        ),
        child: AnimatedSwitcher(
        duration:
            disableMotion ? Duration.zero : const Duration(milliseconds: 280),
        switchInCurve: const Cubic(0.16, 1.0, 0.3, 1.0),
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) {
          return FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              alignment: Alignment.centerRight,
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
              child: child,
            ),
          );
        },
        child: _isSearchExpanded
            ? Row(
                key: const ValueKey('task_toolbar_search_expanded'),
                children: [
                  Expanded(
                    child: ImpalSearchBar(
                      key: const ValueKey('task_search_bar'),
                      focusNode: _searchFocusNode,
                      hintText: 'Search tasks by title, course, or tag...',
                      initialValue: _searchQuery,
                      onChanged: (q) => setState(() => _searchQuery = q),
                      onClear: () => setState(() => _searchQuery = ''),
                    ),
                  ),
                  SizedBox(width: context.rSpacing(4)),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: InkWell(
                      key: const ValueKey('task_search_collapse_btn'),
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        _searchFocusNode.unfocus();
                        setState(() {
                          _searchQuery = '';
                          _isSearchExpanded = false;
                        });
                      },
                      child: const Center(
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : CompositedTransformTarget(
                key: const ValueKey('task_toolbar_collapsed'),
                link: _tagMenuLink,
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _selectedFilter == 'Today'
                              ? 'Today Task'
                              : '$_selectedFilter Tasks',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(17, min: 14.5, max: 20),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 1. Floating Wrapped Tag Tray Trigger Pill
                      _TactileScaleTap(
                        key: const ValueKey('task_tags_toggle_btn'),
                        onTap: _toggleTagMenu,
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _isTagTrayOpen || selectedTagCount > 0
                                ? Color.alphaBlend(
                                    AppColors.primary.withValues(alpha: 0.20),
                                    AppColors.bgCard,
                                  )
                                : AppColors.bgCard,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: (!_isTagTrayOpen && selectedTagCount > 0)
                                  ? AppColors.primary
                                  : AppColors.borderSubtle,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selectedTagCount == 1 &&
                                  activeTagModel != null)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: activeTagModel.backgroundColor,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.local_offer_outlined,
                                  size: 13,
                                  color: _isTagTrayOpen || selectedTagCount > 0
                                      ? AppColors.primaryAccent
                                      : AppColors.textMuted,
                                ),
                              const SizedBox(width: 5),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 64),
                                child: Text(
                                  tagButtonLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color:
                                        _isTagTrayOpen || selectedTagCount > 0
                                            ? AppColors.textWhite
                                            : AppColors.textBody,
                                    fontSize:
                                        context.rFont(11, min: 10, max: 12),
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: selectedTagCount >= 2
                                        ? const [FontFeature.tabularFigures()]
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              AnimatedRotation(
                                turns: _isTagTrayOpen ? 0.5 : 0.0,
                                duration: disableMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 380),
                                curve: const Cubic(0.16, 1.0, 0.3, 1.0),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: _isTagTrayOpen || selectedTagCount > 0
                                      ? AppColors.primaryAccent
                                      : AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // 2. IconExpand Search Trigger (48x48 hit target)
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: InkWell(
                          key: const ValueKey('task_search_expand_btn'),
                          borderRadius: BorderRadius.circular(24),
                          onTap: () {
                            _closeTagMenu(immediate: true);
                            setState(() => _isSearchExpanded = true);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) _searchFocusNode.requestFocus();
                            });
                          },
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.bgCard,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                  width: 0.75,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: AppColors.textBody,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: context.rSpacing(10),
                    ),
                    child: TaskExpandableCard(
                      key: ValueKey('task_card_${completedTasks[i].id}'),
                      task: completedTasks[i],
                      isLast: i == completedTasks.length - 1,
                      enablePeekHint: false,
                      onEdit: () => _openEditTask(completedTasks[i]),
                      onToggleCompletion: () =>
                          _toggleTaskCompletion(completedTasks[i]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Micro-interaction press bounce adapted from `flutter_motion_studio`
/// (`TactileBounceButton`).
class _TactileScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _TactileScaleTap({
    super.key,
    required this.child,
    required this.onTap,
  });

  @override
  State<_TactileScaleTap> createState() => _TactileScaleTapState();
}

class _TactileScaleTapState extends State<_TactileScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          if (_pressed) {
            setState(() => _pressed = false);
            widget.onTap();
          }
        },
        onTapCancel: () {
          if (_pressed) setState(() => _pressed = false);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1.0,
            child: AnimatedScale(
              scale: (!disableMotion && _pressed) ? 0.94 : 1.0,
              duration: disableMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 140),
              curve: const Cubic(0.16, 1.0, 0.3, 1.0),
              child: widget.child,
            ),
          ),
        ),
      ),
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

/// Floating Wrapped Tag Overlay adapted from `flutter_motion_studio`
/// (`fold_down_menu.dart`).
/// Renders the familiar horizontal wrapped pill strip inside an `AppColors.bgCard`
/// (`#323846`) container floating directly in front of the task cards underneath,
/// with zero screen dimming and zero layout shift.
class _FloatingStaggeredTagPopover extends StatefulWidget {
  final LayerLink link;
  final double trayWidth;
  final bool isOpen;
  final List<String> selectedTags;
  final ValueChanged<List<String>> onSelectedTagsChanged;
  final VoidCallback onAllTagsCleared;
  final VoidCallback onDismissRequested;
  final VoidCallback onDismissAnimationComplete;

  const _FloatingStaggeredTagPopover({
    required this.link,
    required this.trayWidth,
    required this.isOpen,
    required this.selectedTags,
    required this.onSelectedTagsChanged,
    required this.onAllTagsCleared,
    required this.onDismissRequested,
    required this.onDismissAnimationComplete,
  });

  @override
  State<_FloatingStaggeredTagPopover> createState() =>
      _FloatingStaggeredTagPopoverState();
}

class _FloatingStaggeredTagPopoverState
    extends State<_FloatingStaggeredTagPopover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expandCurve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _expandCurve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.16, 1.0, 0.3, 1.0),
      reverseCurve: Curves.easeInCubic,
    );
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableMotion) {
      _controller.duration = Duration.zero;
      if (widget.isOpen) {
        _controller.value = 1.0;
      }
    } else if (_controller.duration == Duration.zero) {
      _controller.duration = const Duration(milliseconds: 360);
    }
  }

  @override
  void didUpdateWidget(covariant _FloatingStaggeredTagPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen == oldWidget.isOpen) return;
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.isOpen) {
      if (disableMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    } else {
      if (disableMotion) {
        _controller.value = 0.0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !widget.isOpen) widget.onDismissAnimationComplete();
        });
      } else {
        _controller.reverse().whenComplete(() {
          if (mounted && !widget.isOpen) widget.onDismissAnimationComplete();
        });
      }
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
    final screenSize = MediaQuery.sizeOf(context);
    final double trayWidth = widget.trayWidth;
    final double maxTrayHeight = math.min(260.0, screenSize.height * 0.40);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final double t =
              disableMotion ? (widget.isOpen ? 1.0 : 0.0) : _expandCurve.value;
          if (t <= 0.001 && !widget.isOpen) {
            return const SizedBox.shrink();
          }

          return Stack(
            children: [
              // Completely transparent tap-outside barrier (no screen darkening)
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('task_tags_popover_barrier'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onDismissRequested,
                  child: const SizedBox.expand(),
                ),
              ),
              CompositedTransformFollower(
                link: widget.link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomLeft,
                followerAnchor: Alignment.topLeft,
                offset: const Offset(-16, 0),
                child: Material(
                  type: MaterialType.transparency,
                  child: ClipRect(
                    clipBehavior: t < 0.999 ? Clip.hardEdge : Clip.none,
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: t.clamp(0.0, 1.0),
                      widthFactor: 1.0,
                      child: Opacity(
                        opacity: t.clamp(0.0, 1.0),
                        child: Transform(
                          alignment: Alignment.topCenter,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..rotateX((1.0 - t) * -0.35),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            child: Container(
                              key: const ValueKey('task_tags_popover_card'),
                              width: trayWidth,
                              constraints:
                                  BoxConstraints(maxHeight: maxTrayHeight),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.bgCard,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        Colors.black.withValues(alpha: 0.45 * t),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: TagFilterStrip(
            selectedTags: widget.selectedTags,
            onSelectedTagsChanged: widget.onSelectedTagsChanged,
            onAllTagsCleared: widget.onAllTagsCleared,
            includeAllOption: true,
            showAddButton: true,
            scrollable: false,
            chipSurfaceColor: AppColors.bgPrimary,
          ),
        ),
      ),
    );
  }
}
