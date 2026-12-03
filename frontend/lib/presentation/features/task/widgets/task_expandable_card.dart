import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/task_accordion_reveal.dart';
import '../../../../core/widgets/task_card_tag_list.dart';
import '../../../../core/widgets/task_card_title.dart';
import '../../../../core/widgets/task_swipe_reveal_action.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../profile/models/user_profile_model.dart';
import '../../team/models/team_member_model.dart';
import '../../team/models/team_repository.dart';
import '../models/task_item_model.dart';

/// Expandable Task Card based directly on the signature HomeTaskCard design.
///
/// Features:
/// - Exact visual styling of HomeTaskCard: 16dp radius, card shadow, Stack layout
///   with top-right due badge, avatar stack, circular/linear progress, and soft tags.
/// - Expandable Behavior ("card nya memanjang"): Tapping the card smoothly reveals
///   the full task details (Group Members, Course, Date Created, Centroid Defuzzification,
///   assignment notice, and Edit button).
/// - 60 FPS HP Kentang: RepaintBoundary, implicit smooth animations, and tabular numbers.
class TaskExpandableCard extends StatefulWidget {
  final TaskItemModel task;
  final VoidCallback? onEdit;
  final bool isInitiallyExpanded;
  final bool isLast;
  final VoidCallback? onToggleCompletion;
  final bool enablePeekHint;

  const TaskExpandableCard({
    super.key,
    required this.task,
    this.onEdit,
    this.isInitiallyExpanded = false,
    this.isLast = false,
    this.onToggleCompletion,
    this.enablePeekHint = false,
  });

  @override
  State<TaskExpandableCard> createState() => _TaskExpandableCardState();
}

class _TaskExpandableCardState extends State<TaskExpandableCard>
    with
        SingleTickerProviderStateMixin,
        OneAtATimeAccordionMixin<TaskExpandableCard> {
  @override
  void initState() {
    super.initState();
    initAccordion(initiallyExpanded: widget.isInitiallyExpanded);
  }

  @override
  void dispose() {
    disposeAccordion();
    super.dispose();
  }

  bool _shouldShowDeleteRestrictionNotice(TaskItemModel task) {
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

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    final isGroup = task.isTeamTask;
    final double? effectiveProgress = !isGroup && task.progressPercent != null
        ? (task.progressPercent! / 100.0)
        : null;
    final isUrgent = task.priority == TaskPriorityLevel.high;

    final cardBody = Material(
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
                // 1. COLLAPSED VIEW (Header Row keeps badges pinned right with guaranteed spacing)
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
                        if (!task.isAlertEnabled) ...[
                          const Icon(
                            Icons.notifications_off_outlined,
                            size: 13,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                        ],
                        _buildPriorityBadge(task.priority),
                        const SizedBox(width: 4),
                        _buildDurationBadge(task),
                      ],
                    ),
                  ],
                ),

                // Subtitle directly under title (personal/college non-team tasks only;
                // team name is displayed inline beside the title)
                if (!isGroup &&
                    task.subtitle != null &&
                    task.subtitle!.isNotEmpty &&
                    task.subtitle!.trim().toLowerCase() != 'team members') ...[
                  const SizedBox(height: 2),
                  Text(
                    task.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: task.isCompleted
                          ? const Color(0xFF7E8696)
                          : AppColors.textMuted,
                      fontSize: 11.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],

                // Linear progress bar for non-group tasks (if specified)
                if (!isGroup && effectiveProgress != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Progress',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${(effectiveProgress * 100).toInt()}%',
                        style: TextStyle(
                          color: isUrgent
                              ? const Color(0xFFFF826E)
                              : const Color(0xFF55E6C1),
                          fontSize: 11,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: effectiveProgress,
                      minHeight: 4,
                      backgroundColor: const Color(0xFF232834),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isUrgent
                            ? const Color(0xFFFF826E)
                            : const Color(0xFF55E6C1),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 6),

                // Deadline info with circular clock icon
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: task.isCompleted
                            ? const Color(0xFF363C48)
                            : const Color(0xFFFF826E),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        task.isCompleted
                            ? Icons.check_rounded
                            : Icons.access_time_filled_rounded,
                        size: 9.5,
                        color: task.isCompleted
                            ? const Color(0xFF8E95A5)
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        task.formattedDeadline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: task.isCompleted
                              ? const Color(0xFF7E8696)
                              : AppColors.textMuted,
                          fontSize: 11,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),

                // Tags Row spans full card width below the header info
                if (task.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TaskCardTagList(
                    itemCount: task.tags.length,
                    isExpanded: isAccordionExpanded,
                    isMuted: task.isCompleted,
                    itemBuilder: (_, index) => _buildTag(task.tags[index]),
                  ),
                ],

                // 2. EXPANDED DETAIL SECTION (One-at-a-Time smooth glide, lazy-built)
                TaskAccordionReveal(
                  animation: accordionAnimation,
                  builder: (context) => Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Section 1: Group Member (only when members exist)
                        if (task.groupMembers.isNotEmpty) ...[
                          Text(
                            'Group Member',
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontSize: context.rFont(12, min: 11, max: 14),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.20,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final member in task.groupMembers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                '• $member',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: context.rFont(13, min: 11, max: 15),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w400,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],

                        // Section 2: Course (Only visible for college tasks)
                        if (task.isCollegeTask && task.course.trim().isNotEmpty) ...[
                          Text(
                            'Course',
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontSize: context.rFont(12, min: 11, max: 14),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            task.course,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: context.rFont(13, min: 11, max: 15),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w400,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Section 2b: Grading Rubric Component (if linked)
                        if (task.isCollegeTask &&
                            task.rubricComponentName != null &&
                            task.rubricComponentName!.trim().isNotEmpty) ...[
                          Text(
                            'Rubric Component',
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontSize: context.rFont(12, min: 11, max: 14),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${task.rubricComponentName}'
                            '${task.gradeWeightPercent != null ? ' (${task.gradeWeightPercent}%)' : ''}',
                            style: TextStyle(
                              color: const Color(0xFF6EE7B7),
                              fontSize: context.rFont(13, min: 11, max: 15),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Section 2c: Notes / Description (if populated)
                        if (task.notes.trim().isNotEmpty) ...[
                          Text(
                            'Notes',
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontSize: context.rFont(12, min: 11, max: 14),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            task.notes.trim(),
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: context.rFont(12.5, min: 11, max: 14.5),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w400,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Section 3: Date Created
                        Text(
                          'Date Created',
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(12, min: 11, max: 14),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.20,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          task.dateCreated,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: context.rFont(13, min: 11, max: 15),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Section 4: Centeroid Defuzzyfication
                        Text(
                          'Centeroid Defuzzyfication',
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(12, min: 11, max: 14),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.20,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            Text(
                              task.centroidDefuzzification,
                              style: TextStyle(
                                color: const Color(0xFF6EE7B7),
                                fontSize: context.rFont(14, min: 12, max: 16),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              task.centroidScale,
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: context.rFont(12, min: 11, max: 14),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),

                        // Section 5: Notice / Warning (only for team tasks user cannot delete)
                        if (_shouldShowDeleteRestrictionNotice(task)) ...[
                          const SizedBox(height: 12),
                          Text(
                            task.warningNotice,
                            style: TextStyle(
                              color: const Color(0xFFEB6161),
                              fontSize: context.rFont(12.5, min: 11, max: 14),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w400,
                              height: 1.2,
                            ),
                          ),
                        ],

                        if (widget.onEdit != null) ...[
                          const SizedBox(height: 14),

                          // Section 6: Action Button "Edit"
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              key: ValueKey('edit_task_button_${task.id}'),
                              onPressed: widget.onEdit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: task.isCompleted
                                  ? const Color(0xFF363C48)
                                  : AppColors.primary,
                              foregroundColor: task.isCompleted
                                  ? const Color(0xFF8E95A5)
                                  : Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                              child: Text(
                                'Edit',
                                style: TextStyle(
                                  color: task.isCompleted
                                      ? const Color(0xFF8E95A5)
                                      : Colors.white,
                                  fontSize: context.rFont(15, min: 13, max: 17),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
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
      );

    final cardContent = RepaintBoundary(
      child: AnimatedBuilder(
        animation: accordionAnimation,
        child: cardBody,
        builder: (context, cachedChild) {
          final p = accordionAnimation.value.clamp(0.0, 1.0);
          final baseBg =
              task.isCompleted ? const Color(0xFF252932) : AppColors.bgCard;
          final openBg = task.isCompleted
              ? const Color(0xFF2B303C)
              : const Color(0xFF373E4F);
          final baseBorder =
              task.isCompleted ? const Color(0xFF383E4C) : AppColors.borderSubtle;
          final openBorder =
              task.isCompleted ? const Color(0xFF474E60) : AppColors.borderMedium;

          return Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 10),
            decoration: BoxDecoration(
              color: Color.lerp(baseBg, openBg, p),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Color.lerp(baseBorder, openBorder, p)!,
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2 + 0.12 * p),
                  blurRadius: 10 + 4 * p,
                  offset: Offset(0, 3 + 2 * p),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: cachedChild,
          );
        },
      ),
    );

    if (widget.onToggleCompletion == null) {
      return cardContent;
    }

    return TaskSwipeRevealAction(
      key: ValueKey('task_swipe_${task.id.isNotEmpty ? task.id : task.title}'),
      taskTitle: task.title,
      enabled: true,
      isCompleted: task.isCompleted,
      isActionLocked: task.isTeamTask && !task.id.startsWith('team_task_'),
      enablePeekHint: widget.enablePeekHint,
      margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 10),
      onEdit: widget.onEdit,
      onDone: widget.onToggleCompletion,
      onLockedAttempt: () {
        HapticFeedback.vibrate();
        PopUpPemberitahuan.teamProjectWarning(context);
      },
      child: cardContent,
    );
  }

  Widget _buildTag(TaskTagModel tag) {
    final bg = widget.task.isCompleted
        ? const Color(0xFF2B303C)
        : tag.backgroundColor.withValues(alpha: 0.25);
    final textColor = widget.task.isCompleted
        ? const Color(0xFF7E8696)
        : tag.backgroundColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: widget.task.isCompleted
            ? Border.all(color: const Color(0xFF383E4C), width: 0.8)
            : null,
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildPriorityBadge(TaskPriorityLevel priority) {
    if (widget.task.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(
          color: const Color(0xFF363C48),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          widget.task.priorityLabel,
          style: const TextStyle(
            color: Color(0xFF8E95A5),
            fontSize: 10.5,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      );
    }

    Color bg;
    Color textColor;
    String label;

    switch (priority) {
      case TaskPriorityLevel.high:
        bg = AppColors.primary;
        textColor = Colors.white;
        label = 'High';
        break;
      case TaskPriorityLevel.medium:
        bg = const Color(0xFFFBBF24);
        textColor = const Color(0xFF1F2937);
        label = 'Medium';
        break;
      case TaskPriorityLevel.low:
        bg = const Color(0xFF6EE7B7);
        textColor = const Color(0xFF064E3B);
        label = 'Low';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildDurationBadge(TaskItemModel task) {
    if (task.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(
          color: const Color(0xFF363C48),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          task.durationBadge,
          style: const TextStyle(
            color: Color(0xFF8E95A5),
            fontSize: 10.5,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: task.durationBadgeColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        task.durationBadge,
        style: TextStyle(
          color: task.durationTextColor,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
