import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../../core/widgets/task_card_title.dart';
import '../../../../common_widgets/impal_schedule_card.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../profile/models/user_profile_model.dart';
import '../../../schedule/models/schedule_model.dart';
import '../../../schedule/models/schedule_repository.dart';
import '../../../schedule/pop_up_konfirmasi_delete.dart';
import '../../../task/models/tag_model.dart';
import '../../../task/models/tag_repository.dart';
import '../../../task/models/task_item_model.dart';
import '../../../task/widgets/task_tag_picker.dart';
import '../../../team/models/team_member_model.dart';
import '../../../team/models/team_repository.dart';
import '../../models/dashboard_models.dart';

enum _HomeSmartFilter { all, today, next7Days, completed }

enum _HomeSortMode { deadline, priority }

/// TickTick-inspired 3-pane Desktop Home workspace:
/// 1) Left Pane: Smart views, Lists, Tags, & compact Today's Schedule
/// 2) Middle Pane: Quick Add bar & date-grouped task rows
/// 3) Right Pane: Live Task Detail Inspector for the selected task
class DesktopHomeThreePaneView extends StatefulWidget {
  final List<TaskItem> activeTasks;
  final List<TaskItem> completedTasks;
  final String searchQuery;
  final String selectedCategory;
  final List<String> selectedTags;
  final ScheduleItem fallbackSchedule;
  final ValueChanged<String> onCategorySelected;
  final ValueChanged<List<String>> onSelectedTagsChanged;
  final VoidCallback onAddTaskTap;
  final ValueChanged<TaskItem> onEditTask;
  final bool Function(TaskItem)? canEditTask;
  final ValueChanged<TaskItem> onToggleComplete;
  final VoidCallback onScheduleSeeAllTap;
  final VoidCallback onSmartPriorityTap;
  final VoidCallback onClearFilterTap;
  final ValueChanged<TaskItem>? onOpenTeamDashboard;

  const DesktopHomeThreePaneView({
    super.key,
    required this.activeTasks,
    required this.completedTasks,
    required this.searchQuery,
    required this.selectedCategory,
    required this.selectedTags,
    required this.fallbackSchedule,
    required this.onCategorySelected,
    required this.onSelectedTagsChanged,
    required this.onAddTaskTap,
    required this.onEditTask,
    this.canEditTask,
    required this.onToggleComplete,
    required this.onScheduleSeeAllTap,
    required this.onSmartPriorityTap,
    required this.onClearFilterTap,
    this.onOpenTeamDashboard,
  });

  @override
  State<DesktopHomeThreePaneView> createState() =>
      _DesktopHomeThreePaneViewState();
}

class _DesktopHomeThreePaneViewState extends State<DesktopHomeThreePaneView> {
  _HomeSmartFilter _smartFilter = _HomeSmartFilter.all;
  final _HomeSortMode _sortMode = _HomeSortMode.deadline;
  String? _selectedTaskId;
  TaskPriorityLevel? _selectedPriorityFilter;
  bool _isRightPaneCollapsed = false;

  /// Returns approximate days until due from `task.dueBadge`:
  /// `< 0` for Overdue, `0` for Today/hours, `1` for Tomorrow/`1d`, etc.
  int _daysUntilDue(TaskItem task) {
    final badge = task.dueBadge.trim().toLowerCase();
    if (badge.contains('overdue')) return -1;
    if (badge.contains('today') ||
        badge.endsWith('h') ||
        badge.endsWith('m') ||
        badge == 'now') {
      return 0;
    }
    if (badge.contains('tomorrow')) return 1;
    final numMatch = RegExp(r'(\d+)').firstMatch(badge);
    if (numMatch != null) {
      final n = int.tryParse(numMatch.group(1)!) ?? 0;
      if (badge.endsWith('w')) return n * 7;
      return n;
    }
    return 99;
  }

  bool _isDueToday(TaskItem task) => _daysUntilDue(task) == 0;

  bool _isDueNext7Days(TaskItem task) {
    final d = _daysUntilDue(task);
    return d >= 0 && d <= 7;
  }

  List<TaskItem> _computeVisibleTasks(DateTime now) {
    Iterable<TaskItem> base = _smartFilter == _HomeSmartFilter.completed
        ? widget.completedTasks
        : widget.activeTasks;

    // Category filter (College / Personal / Team)
    final catLower = widget.selectedCategory.trim().toLowerCase();
    if (widget.selectedCategory != 'All' && catLower.isNotEmpty) {
      if (catLower == 'college') {
        base = base.where((t) => t.isCollegeTask);
      } else if (catLower == 'personal') {
        base = base.where((t) => !t.isCollegeTask);
      } else if (catLower == 'team') {
        base = base.where((t) => t.isTeamTask);
      } else {
        base = base.where(
          (t) =>
              t.tags.any((tag) => tag.label.trim().toLowerCase() == catLower) ||
              t.course.toLowerCase().contains(catLower) ||
              t.title.toLowerCase().contains(catLower),
        );
      }
    }

    // Smart date filter (only when viewing All active or date-scoped)
    if (widget.selectedCategory == 'All') {
      switch (_smartFilter) {
        case _HomeSmartFilter.today:
          base = base.where((t) => _isDueToday(t) || t.isUrgent);
        case _HomeSmartFilter.next7Days:
          base = base.where(_isDueNext7Days);
        case _HomeSmartFilter.all:
        case _HomeSmartFilter.completed:
          break;
      }
    }

    // Tag filters
    if (widget.selectedTags.isNotEmpty) {
      final selectedLower =
          widget.selectedTags.map((e) => e.trim().toLowerCase()).toSet();
      base = base.where(
        (t) => t.tags.any(
          (tag) => selectedLower.contains(tag.label.trim().toLowerCase()),
        ),
      );
    }

    // Priority filter
    if (_selectedPriorityFilter != null) {
      base = base.where((t) => t.effectivePriority == _selectedPriorityFilter);
    }

    // Search query
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      base = base.where((t) {
        return t.title.toLowerCase().contains(q) ||
            (t.subtitle?.toLowerCase().contains(q) ?? false) ||
            t.course.toLowerCase().contains(q) ||
            t.tags.any((tag) => tag.label.toLowerCase().contains(q));
      });
    }

    final result = base.toList();
    if (_sortMode == _HomeSortMode.priority) {
      int rank(TaskPriorityLevel p) => switch (p) {
            TaskPriorityLevel.high => 0,
            TaskPriorityLevel.medium => 1,
            TaskPriorityLevel.low => 2,
          };
      result.sort((a, b) {
        final cmp = rank(a.effectivePriority)
            .compareTo(rank(b.effectivePriority));
        if (cmp != 0) return cmp;
        return _daysUntilDue(a).compareTo(_daysUntilDue(b));
      });
    }
    return result;
  }

  String _currentPaneTitle() {
    if (widget.selectedCategory != 'All') return widget.selectedCategory;
    return switch (_smartFilter) {
      _HomeSmartFilter.all => 'All Tasks',
      _HomeSmartFilter.today => 'Today',
      _HomeSmartFilter.next7Days => 'Next 7 Days',
      _HomeSmartFilter.completed => 'Completed',
    };
  }

  Future<void> _openAddTagDialog() async {
    final created = await AddCustomTagDialog.show(context);
    if (created != null) {
      widget.onSelectedTagsChanged([...widget.selectedTags, created.label]);
    }
  }

  Future<void> _confirmDeleteTag(CustomTagModel tag) async {
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Tag?',
      message: 'Remove custom tag "${tag.label}" from quick filters?',
    );
    if (confirmed == true) {
      await TaskTagRepository().deleteTag(tag.id);
      final lower = tag.label.trim().toLowerCase();
      if (widget.selectedTags.any((t) => t.trim().toLowerCase() == lower)) {
        widget.onSelectedTagsChanged(
          widget.selectedTags
              .where((t) => t.trim().toLowerCase() != lower)
              .toList(),
        );
      }
      if (mounted) {
        PopUpPemberitahuan.show(
          context,
          title: 'Tag Deleted',
          message: 'Tag "${tag.label}" removed.',
          icon: Icons.delete_outline_rounded,
          iconBgColor: PopUpPemberitahuan.negativeColor,
        );
      }
    }
  }

  bool _shouldShowDeleteRestrictionNotice(TaskItem task) {
    if (!task.isTeamTask || task.warningNotice.trim().isEmpty) return false;
    final team = TeamRepository().resolveTeamForTask(
      teamName: task.effectiveTeamName,
      course: task.course,
      title: task.title,
    );
    if (team == null) return false;
    final profile = UserProfileRepository().profile;
    final canDelete = TeamRepository().hasTeamPermission(
      team,
      TeamPermissionKeys.tasksDelete,
      userName: profile.fullName,
      email: profile.email,
      fullName: profile.fullName,
    );
    return !canDelete;
  }

  String _taskSelectionKey(TaskItem task) {
    final trimmed = task.id.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return '${task.title}|${task.deadline}|${task.dateCreated}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final visibleTasks = _computeVisibleTasks(now);
    final groups = _groupTasksByDate(visibleTasks, now);
    final defaultTask = groups.isNotEmpty && groups.first.items.isNotEmpty
        ? groups.first.items.first
        : (visibleTasks.isNotEmpty ? visibleTasks.first : null);

    TaskItem? selectedTask;
    if (visibleTasks.isNotEmpty && defaultTask != null) {
      selectedTask = visibleTasks.firstWhere(
        (t) => _taskSelectionKey(t) == _selectedTaskId,
        orElse: () => defaultTask,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final showLeftPane = constraints.maxWidth >= 820;
        final showRightPane = constraints.maxWidth >= 1020;
        final rightPaneWidth = (constraints.maxWidth * 0.34).clamp(
          320.0,
          430.0,
        );
        final disableMotion = context.animationsDisabled;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showLeftPane)
              SizedBox(
                width: 240.0,
                child: _buildLeftFilterPane(now),
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _buildMiddleTaskListPane(
                      groups: groups,
                      visibleTasks: visibleTasks,
                      selectedTask: selectedTask,
                    ),
                  ),
                  if (showRightPane && _isRightPaneCollapsed)
                    Positioned(
                      right: 0,
                      top: 20,
                      height: 42,
                      child: _buildRightPaneEdgeHandle(
                        disableMotion: disableMotion,
                        protrudeInwardRightPane: false,
                      ),
                    ),
                ],
              ),
            ),
            if (showRightPane)
              AnimatedContainer(
                duration: disableMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: _isRightPaneCollapsed ? 0 : rightPaneWidth,
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: rightPaneWidth,
                    maxWidth: rightPaneWidth,
                    alignment: Alignment.centerLeft,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _buildRightDetailPane(selectedTask),
                        ),
                        if (!_isRightPaneCollapsed)
                          Positioned(
                            left: 0,
                            top: 20,
                            height: 42,
                            child: _buildRightPaneEdgeHandle(
                              disableMotion: disableMotion,
                              protrudeInwardRightPane: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildRightPaneEdgeHandle({
    required bool disableMotion,
    required bool protrudeInwardRightPane,
  }) {
    final radius = protrudeInwardRightPane
        ? const BorderRadius.only(
            topRight: Radius.circular(6),
            bottomRight: Radius.circular(6),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(6),
            bottomLeft: Radius.circular(6),
          );
    const borderSide = BorderSide(
      color: AppColors.borderSubtle,
      width: 1,
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const ValueKey('desktop_right_detail_toggle'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(
          () => _isRightPaneCollapsed = !_isRightPaneCollapsed,
        ),
        child: Container(
          width: 14,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.bgPrimary,
            borderRadius: radius,
            border: Border(
              top: borderSide,
              bottom: borderSide,
              right: protrudeInwardRightPane ? borderSide : BorderSide.none,
              left: protrudeInwardRightPane ? BorderSide.none : borderSide,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            _isRightPaneCollapsed
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            size: 13,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildLeftFilterPane(DateTime now) {
    final allCount = widget.activeTasks.length;
    final todayCount = widget.activeTasks
        .where((t) => _isDueToday(t) || t.isUrgent)
        .length;
    final next7Count = widget.activeTasks.where(_isDueNext7Days).length;
    final completedCount = widget.completedTasks.length;

    final collegeCount =
        widget.activeTasks.where((t) => t.isCollegeTask).length;
    final personalCount =
        widget.activeTasks.where((t) => !t.isCollegeTask).length;
    final teamCount = widget.activeTasks.where((t) => t.isTeamTask).length;
    final highCount = widget.activeTasks
        .where((t) => t.effectivePriority == TaskPriorityLevel.high)
        .length;
    final mediumCount = widget.activeTasks
        .where((t) => t.effectivePriority == TaskPriorityLevel.medium)
        .length;
    final lowCount = widget.activeTasks
        .where((t) => t.effectivePriority == TaskPriorityLevel.low)
        .length;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          right: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
              children: [
                _LeftNavRow(
                  icon: Icons.all_inbox_rounded,
                  label: 'All',
                  count: allCount,
                  isSelected: widget.selectedCategory == 'All' &&
                      _smartFilter == _HomeSmartFilter.all,
                  onTap: () {
                    widget.onCategorySelected('All');
                    setState(() => _smartFilter = _HomeSmartFilter.all);
                  },
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  icon: Icons.today_rounded,
                  label: 'Today',
                  count: todayCount,
                  isSelected: widget.selectedCategory == 'All' &&
                      _smartFilter == _HomeSmartFilter.today,
                  onTap: () {
                    widget.onCategorySelected('All');
                    setState(() => _smartFilter = _HomeSmartFilter.today);
                  },
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  icon: Icons.date_range_rounded,
                  label: 'Next 7 Days',
                  count: next7Count,
                  isSelected: widget.selectedCategory == 'All' &&
                      _smartFilter == _HomeSmartFilter.next7Days,
                  onTap: () {
                    widget.onCategorySelected('All');
                    setState(() => _smartFilter = _HomeSmartFilter.next7Days);
                  },
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),

                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Lists',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _LeftNavRow(
                  dotColor: const Color(0xFF5B93FF),
                  label: 'College',
                  count: collegeCount,
                  isSelected: widget.selectedCategory == 'College',
                  onTap: () {
                    setState(() => _smartFilter = _HomeSmartFilter.all);
                    widget.onCategorySelected('College');
                  },
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: const Color(0xFF6EE7B7),
                  label: 'Personal',
                  count: personalCount,
                  isSelected: widget.selectedCategory == 'Personal',
                  onTap: () {
                    setState(() => _smartFilter = _HomeSmartFilter.all);
                    widget.onCategorySelected('Personal');
                  },
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: AppColors.primary,
                  label: 'Team',
                  count: teamCount,
                  isSelected: widget.selectedCategory == 'Team',
                  onTap: () {
                    setState(() => _smartFilter = _HomeSmartFilter.all);
                    widget.onCategorySelected('Team');
                  },
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),

                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Priority',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _LeftNavRow(
                  dotColor: AppColors.primary,
                  label: 'High',
                  count: highCount,
                  isSelected:
                      _selectedPriorityFilter == TaskPriorityLevel.high,
                  onTap: () => setState(() {
                    _selectedPriorityFilter =
                        _selectedPriorityFilter == TaskPriorityLevel.high
                            ? null
                            : TaskPriorityLevel.high;
                  }),
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: const Color(0xFFFBBF24),
                  label: 'Medium',
                  count: mediumCount,
                  isSelected:
                      _selectedPriorityFilter == TaskPriorityLevel.medium,
                  onTap: () => setState(() {
                    _selectedPriorityFilter =
                        _selectedPriorityFilter == TaskPriorityLevel.medium
                            ? null
                            : TaskPriorityLevel.medium;
                  }),
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: const Color(0xFF6EE7B7),
                  label: 'Low',
                  count: lowCount,
                  isSelected:
                      _selectedPriorityFilter == TaskPriorityLevel.low,
                  onTap: () => setState(() {
                    _selectedPriorityFilter =
                        _selectedPriorityFilter == TaskPriorityLevel.low
                            ? null
                            : TaskPriorityLevel.low;
                  }),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),

                // Tags Section
                ListenableBuilder(
                  listenable: TaskTagRepository(),
                  builder: (context, _) {
                    final repoTags = TaskTagRepository().tags;
                    final selectedLower = widget.selectedTags
                        .map((e) => e.trim().toLowerCase())
                        .toSet();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Tags',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              InkWell(
                                key: const ValueKey('desktop_add_category_btn'),
                                onTap: _openAddTagDialog,
                                borderRadius: BorderRadius.circular(6),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 16,
                                    color: AppColors.primaryAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (repoTags.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'Tap + to create a custom tag filter.',
                              style: TextStyle(
                                color: AppColors.textSubtle,
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final tag in repoTags)
                                  _TagFilterChip(
                                    tag: tag,
                                    isSelected: selectedLower.contains(
                                      tag.label.trim().toLowerCase(),
                                    ),
                                    onTap: () {
                                      final lower =
                                          tag.label.trim().toLowerCase();
                                      final next = [...widget.selectedTags];
                                      if (selectedLower.contains(lower)) {
                                        next.removeWhere(
                                          (e) =>
                                              e.trim().toLowerCase() == lower,
                                        );
                                      } else {
                                        next.add(tag.label);
                                      }
                                      widget.onSelectedTagsChanged(next);
                                    },
                                    onDelete: () => _confirmDeleteTag(tag),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 10),
                _LeftNavRow(
                  icon: Icons.check_box_outlined,
                  label: 'Completed',
                  count: completedCount,
                  isSelected: _smartFilter == _HomeSmartFilter.completed &&
                      widget.selectedCategory == 'All',
                  onTap: () {
                    widget.onCategorySelected('All');
                    setState(() => _smartFilter = _HomeSmartFilter.completed);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiddleTaskListPane({
    required List<({String label, bool isUrgent, List<TaskItem> items})> groups,
    required List<TaskItem> visibleTasks,
    required TaskItem? selectedTask,
  }) {
    return Container(
      color: AppColors.bgPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Middle Pane Header + Quick Add
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            _currentPaneTitle(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: context.rFont(20, min: 17, max: 22),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Text(
                              '${visibleTasks.length}',
                              style: const TextStyle(
                                color: AppColors.primaryAccent,
                                fontSize: 11.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: widget.onAddTaskTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text(
                        'Create Task',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Task List
          Expanded(
            child: visibleTasks.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                    itemCount: groups.length,
                    itemBuilder: (context, groupIndex) {
                      final group = groups[groupIndex];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (groupIndex > 0) const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Text(
                                  group.label,
                                  style: TextStyle(
                                    color: group.isUrgent
                                        ? AppColors.primaryAccent
                                        : Colors.white,
                                    fontSize: 12.5,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${group.items.length}',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11.5,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (int i = 0; i < group.items.length; i++) ...[
                            _ThreePaneTaskRow(
                              task: group.items[i],
                              isSelected: selectedTask != null &&
                                  _taskSelectionKey(selectedTask) ==
                                      _taskSelectionKey(group.items[i]),
                              onSelect: () {
                                final key = _taskSelectionKey(group.items[i]);
                                if (_selectedTaskId != key) {
                                  setState(() => _selectedTaskId = key);
                                }
                              },
                              onToggleComplete: () =>
                                  widget.onToggleComplete(group.items[i]),
                            ),
                            if (i < group.items.length - 1)
                              const SizedBox(height: 6),
                          ],
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.task_alt_rounded,
              size: 36,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 10),
            const Text(
              'No tasks match your current filter',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Adjust the list, tag, or search query to view your tasks.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _smartFilter = _HomeSmartFilter.all;
                  _selectedPriorityFilter = null;
                });
                widget.onClearFilterTap();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryAccent,
                side: const BorderSide(color: AppColors.primaryAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Reset Filter',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightDetailPane(TaskItem? task) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RightPaneTodayScheduleStrip(
            fallbackSchedule: widget.fallbackSchedule,
            onSeeAllTap: widget.onScheduleSeeAllTap,
          ),
          Expanded(
            child: task == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.touch_app_outlined,
                            size: 32,
                            color: AppColors.textMuted,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Select a task to inspect details',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : _RightDetailContent(
                    key: ValueKey(_taskSelectionKey(task)),
                    task: task,
                    canEdit: widget.canEditTask?.call(task) ?? true,
                    showDeleteRestrictionNotice:
                        _shouldShowDeleteRestrictionNotice(task),
                    onEditTap: () => widget.onEditTask(task),
                    onSmartPriorityTap: widget.onSmartPriorityTap,
                    onOpenTeamDashboard: widget.onOpenTeamDashboard != null
                        ? () => widget.onOpenTeamDashboard!(task)
                        : null,
                  ),
          ),
        ],
      ),
    );
  }

  List<({String label, bool isUrgent, List<TaskItem> items})>
      _groupTasksByDate(List<TaskItem> tasks, DateTime now) {
    if (_smartFilter == _HomeSmartFilter.completed) {
      return [(label: 'Completed', isUrgent: false, items: tasks)];
    }

    final overdue = <TaskItem>[];
    final today = <TaskItem>[];
    final tmrw = <TaskItem>[];
    final upcoming = <TaskItem>[];
    final later = <TaskItem>[];

    for (final t in tasks) {
      final d = _daysUntilDue(t);
      if (d < 0) {
        overdue.add(t);
      } else if (d == 0) {
        today.add(t);
      } else if (d == 1) {
        tmrw.add(t);
      } else if (d <= 7) {
        upcoming.add(t);
      } else {
        later.add(t);
      }
    }

    return [
      if (overdue.isNotEmpty)
        (label: 'Overdue', isUrgent: true, items: overdue),
      if (today.isNotEmpty) (label: 'Today', isUrgent: false, items: today),
      if (tmrw.isNotEmpty) (label: 'Tomorrow', isUrgent: false, items: tmrw),
      if (upcoming.isNotEmpty)
        (label: 'Next 7 Days', isUrgent: false, items: upcoming),
      if (later.isNotEmpty) (label: 'Later', isUrgent: false, items: later),
    ];
  }
}

class _LeftNavRow extends StatelessWidget {
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _LeftNavRow({
    this.icon,
    this.dotColor,
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.bgCard : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                )
              else if (dotColor != null)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textBody,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                  fontSize: 12,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagFilterChip extends StatelessWidget {
  final CustomTagModel tag;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _TagFilterChip({
    required this.tag,
    required this.isSelected,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onDelete,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? tag.backgroundColor.withValues(alpha: 0.25)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? tag.backgroundColor : AppColors.borderSubtle,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: tag.backgroundColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              tag.label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textBody,
                fontSize: 11,
                fontFamily: 'Inter',
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RightPaneTodayScheduleStrip extends StatelessWidget {
  final ScheduleItem fallbackSchedule;
  final VoidCallback onSeeAllTap;

  const _RightPaneTodayScheduleStrip({
    required this.fallbackSchedule,
    required this.onSeeAllTap,
  });

  void _handleToggleScheduleAlert(BuildContext context, ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
    ScheduleRepository().updateSchedule(updated);
    PopUpPemberitahuan.show(
      context,
      title: updated.isAlertEnabled
          ? 'Schedule Alert Active'
          : 'Schedule Alert Muted',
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 12),
      child: ValueListenableBuilder<List<ScheduleModel>>(
        valueListenable: ScheduleRepository().schedulesNotifier,
        builder: (context, schedules, _) {
          final now = DateTime.now();
          final todayItems = schedules.where((s) {
            return s.date.year == now.year &&
                s.date.month == now.month &&
                s.date.day == now.day;
          }).toList();

          final displaySchedules = todayItems.isNotEmpty
              ? todayItems
              : [
                  ScheduleModel(
                    id: 'fallback_today',
                    title: fallbackSchedule.courseCode,
                    type: 'Lecture',
                    date: now,
                    timeStart: '09:00',
                    timeEnd: '11:00',
                    location: fallbackSchedule.location,
                  ),
                ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 20, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        "Today's Schedule",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onSeeAllTap,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'See all →',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  const outerPadding = 22.0;
                  final contentWidth =
                      (constraints.maxWidth - (outerPadding * 2))
                          .clamp(220.0, 420.0);

                  if (displaySchedules.length == 1) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: outerPadding,
                      ),
                      child: ImpalScheduleCard(
                        schedule: displaySchedules.first,
                        isHorizontal: false,
                        isLast: true,
                        enforceStandardHeight: true,
                        width: contentWidth,
                        onTap: onSeeAllTap,
                        onToggleAlert: () => _handleToggleScheduleAlert(
                          context,
                          displaySchedules.first,
                        ),
                      ),
                    );
                  }

                  return ImpalHorizontalScheduleList(
                    schedules: displaySchedules,
                    cardWidth: contentWidth,
                    cardSpacing: 10.0,
                    outerHorizontalPadding: outerPadding,
                    onCardTap: (_) => onSeeAllTap(),
                    onToggleAlert: (s) =>
                        _handleToggleScheduleAlert(context, s),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ThreePaneTaskRow extends StatelessWidget {
  final TaskItem task;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onToggleComplete;

  const _ThreePaneTaskRow({
    required this.task,
    required this.isSelected,
    required this.onSelect,
    required this.onToggleComplete,
  });

  ({String label, Color bg, Color text}) get _priorityTokens =>
      switch (task.effectivePriority) {
        TaskPriorityLevel.high => (
            label: 'High',
            bg: AppColors.primary,
            text: Colors.white,
          ),
        TaskPriorityLevel.medium => (
            label: 'Medium',
            bg: const Color(0xFFFBBF24),
            text: const Color(0xFF1F2937),
          ),
        TaskPriorityLevel.low => (
            label: 'Low',
            bg: const Color(0xFF6EE7B7),
            text: const Color(0xFF064E3B),
          ),
      };

  Color get _priorityColor => _priorityTokens.bg;

  Widget _buildTagPill(TaskTag tag) {
    final accent = tag.bg.computeLuminance() < 0.15
        ? (tag.text.computeLuminance() >= 0.15
            ? tag.text
            : Color.lerp(tag.bg, Colors.white, 0.35)!)
        : tag.bg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = task.isTeamTask;
    final isParentTeamProject = isGroup && !task.id.startsWith('team_task_');
    final rawCourseLabel = task.course.trim();
    final courseLabel = (isGroup && rawCourseLabel.contains('•'))
        ? rawCourseLabel.split('•').first.trim()
        : rawCourseLabel;
    final visibleTags = task.tags.take(3).toList();
    final extraTagCount = task.tags.length - visibleTags.length;

    return Material(
      color: isSelected ? const Color(0xFF383F4F) : AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTapDown: (_) => onSelect(),
        onTap: onSelect,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryAccent.withValues(alpha: 0.65)
                  : AppColors.borderSubtle,
              width: 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left Priority Strip
              Container(
                width: 3.5,
                height: 36,
                decoration: BoxDecoration(
                  color: _priorityColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),

              // Completion Checkbox
              InkWell(
                onTap: () {
                  if (isParentTeamProject && !task.isCompleted) {
                    PopUpPemberitahuan.teamProjectWarning(context);
                    return;
                  }
                  onToggleComplete();
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: task.isCompleted
                        ? AppColors.statusCompleted
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: task.isCompleted
                          ? AppColors.statusCompleted
                          : _priorityColor,
                      width: 1.6,
                    ),
                  ),
                  child: task.isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 12),

              // Two-Line Content: Top Row (Title + Priority/Due Badges) & Meta Row (Course + Deadline + Tags)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: TaskCardTitle(
                            title: task.title,
                            teamName: task.effectiveTeamName,
                            isTeamTask: isGroup,
                            isCompleted: task.isCompleted,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _priorityTokens.bg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _priorityTokens.label,
                                style: TextStyle(
                                  color: _priorityTokens.text,
                                  fontSize: 10,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: task.dueColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                task.dueBadge,
                                style: TextStyle(
                                  color: task.dueTextColor,
                                  fontSize: 10,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (courseLabel.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 190),
                            child: Text(
                              courseLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        if (task.deadline.trim().isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 13,
                                height: 13,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFF826E),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.access_time_filled_rounded,
                                  size: 8.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                task.deadline,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11.5,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        for (final tag in visibleTags) _buildTagPill(tag),
                        if (extraTagCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.borderSubtle.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+$extraTagCount',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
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
}

class _RightDetailContent extends StatelessWidget {
  final TaskItem task;
  final bool canEdit;
  final bool showDeleteRestrictionNotice;
  final VoidCallback onEditTap;
  final VoidCallback onSmartPriorityTap;
  final VoidCallback? onOpenTeamDashboard;

  const _RightDetailContent({
    super.key,
    required this.task,
    required this.canEdit,
    required this.showDeleteRestrictionNotice,
    required this.onEditTap,
    required this.onSmartPriorityTap,
    this.onOpenTeamDashboard,
  });

  ({String label, Color bg, Color text}) get _priorityTokens =>
      switch (task.effectivePriority) {
        TaskPriorityLevel.high => (
            label: 'High',
            bg: AppColors.primary,
            text: Colors.white,
          ),
        TaskPriorityLevel.medium => (
            label: 'Medium',
            bg: const Color(0xFFFBBF24),
            text: const Color(0xFF1F2937),
          ),
        TaskPriorityLevel.low => (
            label: 'Low',
            bg: const Color(0xFF6EE7B7),
            text: const Color(0xFF064E3B),
          ),
      };

  Widget _sectionLabel(String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _metaRow(String label, String value, {bool tabular = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: const Color(0xFFCBD5E1),
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              height: 1.35,
              fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTagPill(TaskTag tag) {
    final accent = tag.bg.computeLuminance() < 0.15
        ? (tag.text.computeLuminance() >= 0.15
            ? tag.text
            : Color.lerp(tag.bg, Colors.white, 0.35)!)
        : tag.bg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = task.isTeamTask;
    final prio = _priorityTokens;
    final courseLabel = task.course.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Header: Title vertically centered with Edit button on top-right
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 20, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: task.isCompleted
                        ? const Color(0xFF7E8696)
                        : Colors.white,
                    decoration:
                        task.isCompleted ? TextDecoration.lineThrough : null,
                    decorationColor: const Color(0xFF7E8696),
                    fontSize: 16,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              if (canEdit) ...[
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: onEditTap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 14),
                  label: const Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Scrollable Flat Detail Body (directly on panel background)
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 20, 20),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _sectionLabel('Task Details')),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: prio.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      prio.label,
                      style: TextStyle(
                        color: prio.text,
                        fontSize: 10.5,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: task.dueColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      task.dueBadge,
                      style: TextStyle(
                        color: task.dueTextColor,
                        fontSize: 10.5,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (isGroup) ...[
                _metaRow('Team', task.effectiveTeamName),
                const SizedBox(height: 8),
              ],
              if (courseLabel.isNotEmpty) ...[
                _metaRow('Course', courseLabel),
                const SizedBox(height: 8),
              ],
              if (task.deadline.trim().isNotEmpty) ...[
                _metaRow('Deadline', task.deadline, tabular: true),
                const SizedBox(height: 8),
              ],
              if (!isGroup && task.dateCreated.trim().isNotEmpty) ...[
                _metaRow('Date Created', task.dateCreated, tabular: true),
                const SizedBox(height: 8),
              ],
              if (task.tags.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in task.tags) _buildTagPill(tag),
                  ],
                ),

              if (task.isCollegeTask && !isGroup) ...[
                const SizedBox(height: 18),
                _sectionLabel('Smart Priority'),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onSmartPriorityTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Mamdani Fuzzy Score',
                          style: TextStyle(
                            color: Color(0xFF93C5FD),
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          task.centroidDefuzzification,
                          style: const TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              if (isGroup && task.groupMembers.isNotEmpty) ...[
                const SizedBox(height: 18),
                _sectionLabel('Assigned To'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final m in task.groupMembers)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.borderSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          m,
                          style: const TextStyle(
                            color: Color(0xFFF8FAFC),
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              if (task.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 18),
                _sectionLabel('Notes & Instructions'),
                const SizedBox(height: 8),
                Text(
                  task.notes.trim(),
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                    height: 1.45,
                  ),
                ),
              ],

              if (showDeleteRestrictionNotice) ...[
                const SizedBox(height: 14),
                Text(
                  task.warningNotice,
                  style: const TextStyle(
                    color: Color(0xFFEB6161),
                    fontSize: 11,
                    fontFamily: 'Inter',
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Bottom Action Footer: Only Team Task has "Go to Team Dashboard"
        if (isGroup && onOpenTeamDashboard != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 20, 18),
            child: SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: onOpenTeamDashboard,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Go to Team Dashboard',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
