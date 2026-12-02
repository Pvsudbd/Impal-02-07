import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/task_accordion_reveal.dart';
import '../../../../core/widgets/task_swipe_reveal_action.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../schedule/pop_up_konfirmasi_delete.dart';
import '../course_form_page.dart';
import '../models/course_rubric_model.dart';
import '../models/course_rubric_repository.dart';
import 'course_rubric_modals.dart';

/// Shared Course Grading Rubrics manager panel used in both Mobile `SmartPriorityPage`
/// and Desktop `DesktopSmartPriorityView`.
///
/// Each course is rendered as a compact expandable card matching [TaskExpandableCard]
/// dimensions; tapping a card reveals its grading rubric components and percentages.
class CourseRubricManagerPanel extends StatefulWidget {
  final bool showHeaderBar;
  final bool showAddCourseButton;
  final VoidCallback? onAddCourseTap;
  final String searchQuery;

  const CourseRubricManagerPanel({
    super.key,
    this.showHeaderBar = true,
    this.showAddCourseButton = true,
    this.onAddCourseTap,
    this.searchQuery = '',
  });

  @override
  State<CourseRubricManagerPanel> createState() =>
      _CourseRubricManagerPanelState();
}

class _CourseRubricManagerPanelState extends State<CourseRubricManagerPanel> {
  final CourseRubricRepository _repo = CourseRubricRepository();

  @override
  void initState() {
    super.initState();
    _repo.init();
    _repo.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  List<CourseRubricModel> get _filteredCourses {
    final all = _repo.courses;
    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<CourseRubricModel>.from(all)
        : all.where((c) {
            if (c.courseName.toLowerCase().contains(q)) return true;
            if (c.courseCode.toLowerCase().contains(q)) return true;
            return c.components
                .any((comp) => comp.name.toLowerCase().contains(q));
          }).toList();

    // Sort courses from lowest assigned percentage to highest (e.g. 10% -> 20% -> 80% -> 100%).
    filtered.sort((a, b) {
      final byPercent =
          a.totalAssignedPercent.compareTo(b.totalAssignedPercent);
      if (byPercent != 0) return byPercent;
      return a.courseName.toLowerCase().compareTo(b.courseName.toLowerCase());
    });
    return filtered;
  }

  void _openAddCourse() {
    if (widget.onAddCourseTap != null) {
      widget.onAddCourseTap!();
      return;
    }
    if (context.isDesktop) {
      CourseEditorDialog.show(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CourseFormPage()),
    );
  }

  void _openEditCourse(CourseRubricModel course) {
    if (context.isDesktop) {
      CourseEditorDialog.show(context, existingCourse: course);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CourseFormPage(existingCourse: course),
      ),
    );
  }

  Future<void> _deleteCourse(CourseRubricModel course) async {
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Course Rubric?',
      message:
          'Remove "${course.courseName}" and all its grading components? This action cannot be undone.',
    );
    if (confirmed == true && mounted) {
      await _repo.deleteCourse(course.id);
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

  @override
  Widget build(BuildContext context) {
    final courses = _filteredCourses;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeaderBar) ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Course Grading Rubrics',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(16, min: 14, max: 18),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Added components sync directly to College Tasks & Teams.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: context.rFont(11.5, min: 10, max: 13),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showAddCourseButton) ...[
                SizedBox(width: context.rSpacing(10)),
                ElevatedButton.icon(
                  key: const ValueKey('rubric_add_course_btn'),
                  onPressed: _openAddCourse,
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text(
                    'Add Course',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                    padding: EdgeInsets.symmetric(
                      horizontal: context.rSpacing(12),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: context.rSpacing(14)),
        ],

        if (courses.isEmpty)
          _EmptyCourseRubricsState(
            isFiltered: widget.searchQuery.trim().isNotEmpty,
            onAddCourse: _openAddCourse,
          )
        else
          for (int i = 0; i < courses.length; i++)
            _CourseRubricCard(
              key: ValueKey('course_rubric_card_${courses[i].id}'),
              course: courses[i],
              isLast: i == courses.length - 1,
              onEdit: () => _openEditCourse(courses[i]),
              onDelete: () => _deleteCourse(courses[i]),
            ),
      ],
    );
  }
}

class _CourseRubricCard extends StatefulWidget {
  final CourseRubricModel course;
  final bool isLast;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CourseRubricCard({
    super.key,
    required this.course,
    this.isLast = false,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_CourseRubricCard> createState() => _CourseRubricCardState();
}

class _CourseRubricCardState extends State<_CourseRubricCard>
    with
        SingleTickerProviderStateMixin,
        OneAtATimeAccordionMixin<_CourseRubricCard> {
  @override
  void initState() {
    super.initState();
    initAccordion();
  }

  @override
  void dispose() {
    disposeAccordion();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final total = c.totalAssignedPercent;
    final isComplete = total == 100;
    final statusColor = isComplete
        ? const Color(0xFF10B981)
        : (total >= 50 ? const Color(0xFFFBBF24) : const Color(0xFFFA6144));
    final progressValue = (total / 100.0).clamp(0.0, 1.0);
    final subtitleParts = <String>[
      '${c.credits} SKS',
      '${c.components.length} ${c.components.length == 1 ? 'component' : 'components'}',
    ];

    final cardContent = Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.borderSubtle,
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: toggleAccordion,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Collapsed Row (matching TaskExpandableCard height & layout)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              c.courseName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textWhite,
                                fontSize: 15,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          if (!isComplete) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 18,
                              height: 18,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.45),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                '!',
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10.5,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.45),
                          width: 1,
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
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: isAccordionExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 2. Weight Progress Bar (4dp matching TaskExpandableCard)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progressValue,
                    minHeight: 4,
                    backgroundColor: const Color(0xFF232834),
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
                const SizedBox(height: 8),

                // 3. Compact Meta Info
                Text(
                  subtitleParts.join(' • '),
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

                // 4. Expanded Rubric Components Details (Swipe right=Edit, left=Delete)
                TaskAccordionReveal(
                  animation: accordionAnimation,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 1,
                          color: AppColors.borderSubtle,
                        ),
                        const SizedBox(height: 10),
                        if (c.components.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'No grading components yet. Swipe right to edit and add UTS, Quiz, or Assignment weights.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                                fontFamily: 'Inter',
                              ),
                            ),
                          )
                        else
                          for (int i = 0; i < c.components.length; i++) ...[
                            if (i > 0) const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    c.components[i].name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textWhite,
                                      fontSize: 12.5,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${c.components[i].weightPercent}%',
                                  style: const TextStyle(
                                    color: AppColors.primaryAccent,
                                    fontSize: 12.5,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: widget.isLast ? 0 : 10),
      child: TaskSwipeRevealAction(
        key: ValueKey('course_rubric_swipe_${c.id}'),
        taskTitle: c.courseName,
        enabled: true,
        immediateDoneAction: true,
        margin: EdgeInsets.zero,
        onEdit: widget.onEdit,
        onDone: widget.onDelete,
        doneLabel: 'Delete',
        doneIcon: Icons.delete_outline_rounded,
        doneBackgroundColor: Color.alphaBlend(
          const Color(0xFFFA6144).withValues(alpha: 0.18),
          const Color(0xFF232833),
        ),
        doneForegroundColor: const Color(0xFFFA6144),
        borderRadius: 16.0,
        child: cardContent,
      ),
    );
  }
}

class _EmptyCourseRubricsState extends StatelessWidget {
  final bool isFiltered;
  final VoidCallback onAddCourse;

  const _EmptyCourseRubricsState({
    this.isFiltered = false,
    required this.onAddCourse,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(context.rSpacing(24)),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(
            Icons.grading_rounded,
            size: context.rIcon(38),
            color: AppColors.primaryAccent,
          ),
          SizedBox(height: context.rSpacing(10)),
          Text(
            isFiltered
                ? 'No Matching Courses'
                : 'No Course Rubrics Configured',
            style: TextStyle(
              color: Colors.white,
              fontSize: context.rFont(15, min: 13.5, max: 16.5),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: context.rSpacing(6)),
          Text(
            isFiltered
                ? 'Try a different keyword to find your course rubric.'
                : 'Create your first course rubric to auto-generate assessment categories across Tasks and Teams.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: context.rFont(12, min: 11, max: 13.5),
            ),
          ),
          if (!isFiltered) ...[
            SizedBox(height: context.rSpacing(14)),
            ElevatedButton.icon(
              onPressed: onAddCourse,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add First Course'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
