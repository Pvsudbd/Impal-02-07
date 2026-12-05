import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../schedule/pop_up_konfirmasi_delete.dart';
import '../../detail_card_smart_priority.dart';
import '../../models/course_rubric_model.dart';
import '../../models/course_rubric_repository.dart';
import '../../models/smart_priority_model.dart';
import '../../models/smart_priority_repository.dart';
import '../course_rubric_modals.dart';

enum _SmartPriorityViewTab { ranking, courses }

/// Desktop 3-pane workspace for Mamdani Smart Priority Ranking & Course Grading
/// Rubrics, following the TickTick-inspired 3-pane style of Desktop Home:
/// 1) Left Pane: Mamdani Engine status, Views, & Priority filters
/// 2) Middle Pane: Header + ranked task rows or course rubric rows
/// 3) Right Pane: Live Mamdani XAI / Course Rubric Detail Inspector
class DesktopSmartPriorityView extends StatefulWidget {
  final String searchQuery;
  final bool isDrawerOpen;
  final VoidCallback? onOpenAddCourse;

  const DesktopSmartPriorityView({
    super.key,
    this.searchQuery = '',
    this.isDrawerOpen = false,
    this.onOpenAddCourse,
  });

  @override
  State<DesktopSmartPriorityView> createState() =>
      _DesktopSmartPriorityViewState();
}

class _DesktopSmartPriorityViewState extends State<DesktopSmartPriorityView> {
  final SmartPriorityRepository _repo = SmartPriorityRepository.instance;
  final CourseRubricRepository _rubricRepo = CourseRubricRepository();

  _SmartPriorityViewTab _activeView = _SmartPriorityViewTab.ranking;
  SmartPriorityLevel? _selectedFilter;
  String? _selectedTaskId;
  String? _selectedCourseId;
  bool _isRightPaneCollapsed = false;

  @override
  void initState() {
    super.initState();
    _rubricRepo.init();
    _repo.addListener(_onChanged);
    _rubricRepo.addListener(_onChanged);
  }

  @override
  void dispose() {
    _repo.removeListener(_onChanged);
    _rubricRepo.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _toggleEngine() {
    _repo.toggleEngineActive();
    PopUpPemberitahuan.show(
      context,
      title: _repo.isEngineActive
          ? 'Mamdani Engine Active'
          : 'Mamdani Engine Inactive',
      message: _repo.isEngineActive
          ? 'Mamdani Fuzzy Logic Inference is now active across all tasks.'
          : 'Mamdani Fuzzy Logic Inference has been paused.',
      icon: _repo.isEngineActive
          ? Icons.psychology_rounded
          : Icons.pause_circle_outline_rounded,
      iconBgColor: _repo.isEngineActive
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.negativeColor,
    );
  }

  void _openAddCourse() {
    if (widget.onOpenAddCourse != null) {
      widget.onOpenAddCourse!();
      return;
    }
    CourseEditorDialog.show(context);
  }

  Future<void> _deleteCourse(CourseRubricModel course) async {
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Course Rubric?',
      message:
          'Remove "${course.courseName}" and all its grading components? This action cannot be undone.',
    );
    if (confirmed == true && mounted) {
      await _rubricRepo.deleteCourse(course.id);
      if (mounted) {
        PopUpPemberitahuan.show(
          context,
          title: 'Course Deleted',
          message: '"${course.courseName}" removed from Course Rubrics.',
          icon: Icons.delete_outline_rounded,
          iconBgColor: PopUpPemberitahuan.negativeColor,
        );
      }
    }
  }

  List<SmartPriorityModel> _computeFilteredTasks() {
    final q = widget.searchQuery.trim().toLowerCase();
    return _repo.getFiltered(_selectedFilter).where((item) {
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.categoryTag.toLowerCase().contains(q) ||
          item.courseWeightText.toLowerCase().contains(q);
    }).toList();
  }

  List<CourseRubricModel> _computeFilteredCourses() {
    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<CourseRubricModel>.from(_rubricRepo.courses)
        : _rubricRepo.courses.where((c) {
            if (c.courseName.toLowerCase().contains(q)) return true;
            if (c.courseCode.toLowerCase().contains(q)) return true;
            return c.components
                .any((comp) => comp.name.toLowerCase().contains(q));
          }).toList();
    filtered.sort((a, b) {
      final byPercent =
          a.totalAssignedPercent.compareTo(b.totalAssignedPercent);
      if (byPercent != 0) return byPercent;
      return a.courseName.toLowerCase().compareTo(b.courseName.toLowerCase());
    });
    return filtered;
  }

  String _currentMiddleTitle() {
    if (_activeView == _SmartPriorityViewTab.courses) {
      return 'Course Rubrics';
    }
    return switch (_selectedFilter) {
      null => 'Priority Ranking',
      SmartPriorityLevel.high => 'High Priority',
      SmartPriorityLevel.medium => 'Medium Priority',
      SmartPriorityLevel.low => 'Low Priority',
    };
  }

  @override
  Widget build(BuildContext context) {
    final filteredTasks = _computeFilteredTasks();
    final filteredCourses = _computeFilteredCourses();

    SmartPriorityModel? selectedTask;
    if (filteredTasks.isNotEmpty) {
      selectedTask = filteredTasks.firstWhere(
        (t) => t.id == _selectedTaskId,
        orElse: () => filteredTasks.first,
      );
    }

    CourseRubricModel? selectedCourse;
    if (filteredCourses.isNotEmpty) {
      selectedCourse = filteredCourses.firstWhere(
        (c) => c.id == _selectedCourseId,
        orElse: () => filteredCourses.first,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final showLeftPane = !widget.isDrawerOpen && constraints.maxWidth >= 820;
        final showRightPane =
            !widget.isDrawerOpen && constraints.maxWidth >= 1020;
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
                child: _buildLeftFilterPane(
                  totalTasks: _repo.getCount(null),
                  totalCourses: _rubricRepo.courses.length,
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _buildMiddleListPane(
                      filteredTasks: filteredTasks,
                      filteredCourses: filteredCourses,
                      selectedTask: selectedTask,
                      selectedCourse: selectedCourse,
                    ),
                  ),
                  if (showRightPane && _isRightPaneCollapsed)
                    Positioned(
                      right: 0,
                      top: 20,
                      height: 42,
                      child: _buildRightPaneEdgeHandle(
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
                          child: _buildRightDetailPane(
                            selectedTask: selectedTask,
                            selectedCourse: selectedCourse,
                          ),
                        ),
                        if (!_isRightPaneCollapsed)
                          Positioned(
                            left: 0,
                            top: 20,
                            height: 42,
                            child: _buildRightPaneEdgeHandle(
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
        key: const ValueKey('desktop_sp_right_detail_toggle'),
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

  Widget _buildLeftFilterPane({
    required int totalTasks,
    required int totalCourses,
  }) {
    final highCount = _repo.getCount(SmartPriorityLevel.high);
    final mediumCount = _repo.getCount(SmartPriorityLevel.medium);
    final lowCount = _repo.getCount(SmartPriorityLevel.low);
    final active = _repo.isEngineActive;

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
                // Compact Mamdani Engine Toggle Card
                Material(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: _toggleEngine,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF10B981).withValues(alpha: 0.35)
                              : AppColors.borderSubtle,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primary
                                  : const Color(0xFF475569),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              active
                                  ? Icons.psychology_rounded
                                  : Icons.psychology_outlined,
                              color: Colors.white,
                              size: 17,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Mamdani Engine',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  active ? 'Active • Tap to pause' : 'Paused',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: active
                                        ? const Color(0xFF10B981)
                                        : AppColors.textMuted,
                                    fontSize: 10.5,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),

                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Views',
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
                  icon: Icons.auto_awesome_rounded,
                  label: 'Priority Ranking',
                  count: totalTasks,
                  isSelected: _activeView == _SmartPriorityViewTab.ranking &&
                      _selectedFilter == null,
                  onTap: () => setState(() {
                    _activeView = _SmartPriorityViewTab.ranking;
                    _selectedFilter = null;
                  }),
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  icon: Icons.school_outlined,
                  label: 'Course Rubrics',
                  count: totalCourses,
                  isSelected: _activeView == _SmartPriorityViewTab.courses,
                  onTap: () => setState(() {
                    _activeView = _SmartPriorityViewTab.courses;
                  }),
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
                  isSelected: _activeView == _SmartPriorityViewTab.ranking &&
                      _selectedFilter == SmartPriorityLevel.high,
                  onTap: () => setState(() {
                    _activeView = _SmartPriorityViewTab.ranking;
                    _selectedFilter =
                        _selectedFilter == SmartPriorityLevel.high
                            ? null
                            : SmartPriorityLevel.high;
                  }),
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: const Color(0xFFFBBF24),
                  label: 'Medium',
                  count: mediumCount,
                  isSelected: _activeView == _SmartPriorityViewTab.ranking &&
                      _selectedFilter == SmartPriorityLevel.medium,
                  onTap: () => setState(() {
                    _activeView = _SmartPriorityViewTab.ranking;
                    _selectedFilter =
                        _selectedFilter == SmartPriorityLevel.medium
                            ? null
                            : SmartPriorityLevel.medium;
                  }),
                ),
                const SizedBox(height: 2),
                _LeftNavRow(
                  dotColor: const Color(0xFF6EE7B7),
                  label: 'Low',
                  count: lowCount,
                  isSelected: _activeView == _SmartPriorityViewTab.ranking &&
                      _selectedFilter == SmartPriorityLevel.low,
                  onTap: () => setState(() {
                    _activeView = _SmartPriorityViewTab.ranking;
                    _selectedFilter =
                        _selectedFilter == SmartPriorityLevel.low
                            ? null
                            : SmartPriorityLevel.low;
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiddleListPane({
    required List<SmartPriorityModel> filteredTasks,
    required List<CourseRubricModel> filteredCourses,
    required SmartPriorityModel? selectedTask,
    required CourseRubricModel? selectedCourse,
  }) {
    final isRanking = _activeView == _SmartPriorityViewTab.ranking;
    final itemCount = isRanking ? filteredTasks.length : filteredCourses.length;

    return Container(
      color: AppColors.bgPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Middle Pane Header (matching Desktop Home)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          _currentMiddleTitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: context.rFont(20, min: 17, max: 22),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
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
                          '$itemCount',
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
                  onPressed: _openAddCourse,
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
                    'Add Course',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main List
          Expanded(
            child: itemCount == 0
                ? _buildEmptyState(isRanking: isRanking)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                    itemCount: itemCount,
                    itemBuilder: (context, index) {
                      if (isRanking) {
                        final item = filteredTasks[index];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index < itemCount - 1 ? 6 : 0,
                          ),
                          child: _SmartPriorityThreePaneRow(
                            key: ValueKey('desktop_sp_${item.id}'),
                            item: item,
                            isSelected: selectedTask?.id == item.id,
                            onSelect: () {
                              if (_selectedTaskId != item.id) {
                                setState(() => _selectedTaskId = item.id);
                              }
                            },
                          ),
                        );
                      }

                      final course = filteredCourses[index];
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: index < itemCount - 1 ? 6 : 0,
                        ),
                        child: _CourseRubricThreePaneRow(
                          key: ValueKey('desktop_course_${course.id}'),
                          course: course,
                          isSelected: selectedCourse?.id == course.id,
                          onSelect: () {
                            if (_selectedCourseId != course.id) {
                              setState(() => _selectedCourseId = course.id);
                            }
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({required bool isRanking}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isRanking ? Icons.psychology_outlined : Icons.school_outlined,
              size: 36,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              isRanking
                  ? 'No ranked tasks match your filter'
                  : 'No course rubrics found',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isRanking
                  ? 'Adjust the priority filter or search query to view ranked tasks.'
                  : 'Add a course to configure grading weights for Mamdani Fuzzy inference.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 14),
            if (isRanking && _selectedFilter != null)
              OutlinedButton(
                onPressed: () => setState(() => _selectedFilter = null),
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
              )
            else if (!isRanking)
              ElevatedButton.icon(
                onPressed: _openAddCourse,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text(
                  'Add Course',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightDetailPane({
    required SmartPriorityModel? selectedTask,
    required CourseRubricModel? selectedCourse,
  }) {
    final isRanking = _activeView == _SmartPriorityViewTab.ranking;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: isRanking
          ? _buildTaskInspector(selectedTask)
          : _buildCourseInspector(selectedCourse),
    );
  }

  Widget _buildTaskInspector(SmartPriorityModel? item) {
    if (item == null) {
      return const Center(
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
                'Select a ranked task to inspect Mamdani XAI breakdown',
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
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 20, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '#${item.rank}',
                          style: TextStyle(
                            color: item.levelColor,
                            fontSize: 15,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: item.levelColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.levelLabel,
                            style: TextStyle(
                              color: item.levelTextColor,
                              fontSize: 10,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.categoryTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.score.toStringAsFixed(1),
                    style: TextStyle(
                      color: item.levelColor,
                      fontSize: 24,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Text(
                    'Mamdani Score',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _repo.isScoreExplainabilityActive
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(24, 10, 20, 24),
                  children: [
                    SmartPriorityExplainabilityDetails(item: item),
                  ],
                )
              : const Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 32,
                        color: AppColors.textMuted,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Score Explainability (XAI) Disabled',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Enable Score Explainability (XAI) in Profile & Settings to view mathematical fuzzification and centroid calculations.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontFamily: 'Inter',
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCourseInspector(CourseRubricModel? course) {
    if (course == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.school_outlined,
                size: 32,
                color: AppColors.textMuted,
              ),
              SizedBox(height: 10),
              Text(
                'Select a course to inspect grading rubrics',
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
      );
    }

    final total = course.totalAssignedPercent;
    final isComplete = total == 100;
    final statusColor = isComplete
        ? const Color(0xFF10B981)
        : (total >= 50 ? const Color(0xFFFBBF24) : const Color(0xFFFA6144));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      course.courseName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${course.courseCode.isNotEmpty ? '${course.courseCode} • ' : ''}${course.credits} SKS',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    CourseEditorDialog.show(context, existingCourse: course),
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
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Delete Course',
                onPressed: () => _deleteCourse(course),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: Color(0xFFFA6144),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 20, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Total Weight Allocated',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$total% / 100%',
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (total / 100.0).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.bgCard,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Grading Components',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              if (course.components.isEmpty)
                const Text(
                  'No grading components added yet.',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                )
              else
                for (final comp in course.components)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                comp.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (comp.isAssignedToTeam) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Team: ${comp.assignedTeamName ?? comp.assignedTeamId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryAccent,
                                    fontSize: 11,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bgPrimary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            '${comp.weightPercent}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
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

class _SmartPriorityThreePaneRow extends StatelessWidget {
  final SmartPriorityModel item;
  final bool isSelected;
  final VoidCallback onSelect;

  const _SmartPriorityThreePaneRow({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? const Color(0xFF383F4F) : AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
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
              // Left Priority Strip (matching _ThreePaneTaskRow)
              Container(
                width: 3.5,
                height: 36,
                decoration: BoxDecoration(
                  color: item.levelColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),

              // Rank indicator
              Text(
                '#${item.rank}',
                style: TextStyle(
                  color: item.levelColor,
                  fontSize: 13.5,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),

              // Two-Line Content: Top Row (Title + Score + Priority Pill) & Meta Row
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${item.score.toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: item.levelColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.levelLabel,
                                style: TextStyle(
                                  color: item.levelTextColor,
                                  fontSize: 10,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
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
                        if (item.categoryTag.trim().isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 190),
                            child: Text(
                              item.categoryTag,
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
                        if (item.timeLeftText.trim().isNotEmpty)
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
                                item.timeLeftText,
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
                        if (item.courseWeightText.trim().isNotEmpty)
                          Text(
                            item.courseWeightText,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11.5,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              fontFeatures: [FontFeature.tabularFigures()],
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

class _CourseRubricThreePaneRow extends StatelessWidget {
  final CourseRubricModel course;
  final bool isSelected;
  final VoidCallback onSelect;

  const _CourseRubricThreePaneRow({
    super.key,
    required this.course,
    required this.isSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final total = course.totalAssignedPercent;
    final isComplete = total == 100;
    final statusColor = isComplete
        ? const Color(0xFF10B981)
        : (total >= 50 ? const Color(0xFFFBBF24) : const Color(0xFFFA6144));

    return Material(
      color: isSelected ? const Color(0xFF383F4F) : AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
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
              Container(
                width: 3.5,
                height: 36,
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            course.courseName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            '$total%',
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10.5,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${course.courseCode.isNotEmpty ? '${course.courseCode} • ' : ''}${course.credits} SKS • ${course.components.length} ${course.components.length == 1 ? 'component' : 'components'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        fontFeatures: [FontFeature.tabularFigures()],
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
}
