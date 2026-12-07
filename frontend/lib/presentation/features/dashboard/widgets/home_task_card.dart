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
import '../../task/models/task_item_model.dart';
import '../../team/models/team_member_model.dart';
import '../../team/models/team_repository.dart';
import '../models/dashboard_models.dart';

/// Task card component for ongoing tasks on dashboard with smooth expandable details.
class HomeTaskCard extends StatefulWidget {
  final TaskItem task;
  final bool isLast;
  final VoidCallback? onEdit;
  final bool isInitiallyExpanded;
  final VoidCallback? onDismissed;
  final bool enablePeekHint;

  const HomeTaskCard({
    super.key,
    required this.task,
    this.isLast = false,
    this.onEdit,
    this.isInitiallyExpanded = false,
    this.onDismissed,
    this.enablePeekHint = false,
  });

  @override
  State<HomeTaskCard> createState() => _HomeTaskCardState();
}

class _HomeTaskCardState extends State<HomeTaskCard>
    with SingleTickerProviderStateMixin, OneAtATimeAccordionMixin<HomeTaskCard> {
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

  @override
  Widget build(BuildContext context) {
    final task = widget.task;

    final isGroup = task.isTeamTask;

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
                      _buildPriorityBadge(task.effectivePriority),
                      const SizedBox(width: 4),
                      _buildDueBadge(task),
                    ],
                  ),
                ],
              ),

              // Subtitle shown only for non-team tasks (matching Task Page card)
              if (!isGroup &&
                  task.subtitle != null &&
                  task.subtitle!.isNotEmpty &&
                  task.subtitle!.trim().toLowerCase() != 'team members') ...[
                const SizedBox(height: 2),
                Text(
                  task.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],

              // Linear progress bar for non-group tasks (if specified)
              if (!isGroup && task.progress != null) ...[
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
                      '${(task.progress! * 100).toInt()}%',
                      style: TextStyle(
                        color: task.isUrgent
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
                    value: task.progress,
                    minHeight: 4,
                    backgroundColor: const Color(0xFF232834),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      task.isUrgent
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
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF826E),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.access_time_filled_rounded,
                      size: 9.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      task.deadline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        fontFeatures: [FontFeature.tabularFigures()],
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

                        // Section 2: Course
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

                        // Section 2b: Notes / Description (if populated)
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
                                color: const Color(0xFF55E6C1),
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
                              fontSize: context.rFont(12, min: 11, max: 13.5),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w400,
                              height: 1.25,
                            ),
                          ),
                        ],

                        if (widget.onEdit != null) ...[
                          const SizedBox(height: 14),

                          // Section 6: Action Button "Edit"
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              key: ValueKey('home_edit_task_button_${task.title}'),
                              onPressed: widget.onEdit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: Text(
                                'Edit',
                                style: TextStyle(
                                  color: Colors.white,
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
          return Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 10),
            decoration: BoxDecoration(
              color: Color.lerp(AppColors.bgCard, const Color(0xFF373E4F), p),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Color.lerp(AppColors.borderSubtle, AppColors.borderMedium, p)!,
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

    if (widget.onDismissed == null && widget.onEdit == null) {
      return cardContent;
    }

    return TaskSwipeRevealAction(
      key: ValueKey('home_swipe_${task.id.isNotEmpty ? task.id : task.title}'),
      taskTitle: task.title,
      enabled: widget.onDismissed != null,
      isCompleted: task.isCompleted,
      isActionLocked: task.isTeamTask && !task.id.startsWith('team_task_'),
      enablePeekHint: widget.enablePeekHint,
      margin: EdgeInsets.only(bottom: widget.isLast ? 0 : 10),
      onEdit: widget.onEdit,
      onDone: widget.onDismissed,
      onLockedAttempt: () {
        HapticFeedback.vibrate();
        PopUpPemberitahuan.teamProjectWarning(context);
      },
      child: cardContent,
    );
  }

  Widget _buildTag(TaskTag tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tag.bg.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tag.bg,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildPriorityBadge(TaskPriorityLevel priority) {
    final (Color bg, Color textColor, String label) = switch (priority) {
      TaskPriorityLevel.high => (AppColors.primary, Colors.white, 'High'),
      TaskPriorityLevel.medium => (
          const Color(0xFFFBBF24),
          const Color(0xFF1F2937),
          'Medium',
        ),
      TaskPriorityLevel.low => (
          const Color(0xFF6EE7B7),
          const Color(0xFF064E3B),
          'Low',
        ),
    };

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

  Widget _buildDueBadge(TaskItem task) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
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
          letterSpacing: 0.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
