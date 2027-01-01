import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/task_accordion_reveal.dart';
import '../../../../core/widgets/task_card_tag_list.dart';
import '../../../../core/widgets/task_card_title.dart';
import '../../../../core/widgets/task_swipe_reveal_action.dart';
import '../../task/models/task_item_model.dart';
import '../models/team_member_model.dart';
import '../models/team_repository.dart';
import '../models/team_task_model.dart';

/// Card component representing a single team task on the team dashboard,
/// supporting One-at-a-Time accordion expansion on tap.
class TeamTaskCard extends StatefulWidget {
  final TeamTaskModel task;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onToggleCompletion;
  final bool isAssignedToCurrentUser;
  final bool enablePeekHint;
  final bool isInitiallyExpanded;
  final bool enableSwipe;
  final bool enableAccordion;
  final bool showCompletionCheckbox;
  final bool showPriorityStrip;
  final bool showAssignedTo;
  final String? teamNameSuffix;

  const TeamTaskCard({
    super.key,
    required this.task,
    this.onTap,
    this.onEdit,
    this.onToggleCompletion,
    this.isAssignedToCurrentUser = true,
    this.enablePeekHint = false,
    this.isInitiallyExpanded = false,
    this.enableSwipe = true,
    this.enableAccordion = true,
    this.showCompletionCheckbox = false,
    this.showPriorityStrip = false,
    this.showAssignedTo = true,
    this.teamNameSuffix,
  });

  @override
  State<TeamTaskCard> createState() => _TeamTaskCardState();
}

class _TeamTaskCardState extends State<TeamTaskCard>
    with SingleTickerProviderStateMixin, OneAtATimeAccordionMixin<TeamTaskCard> {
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

  List<TeamMemberModel> _resolveAssignedMembers() {
    final names = widget.task.assignedTo
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (names.isEmpty) {
      final cached = TeamRepository().findCachedMember(
        memberId: widget.task.assignedMemberId,
        name: widget.task.assignedTo,
      );
      if (cached != null) return [cached];
      return [
        TeamMemberModel(
          id: 'default',
          name: widget.task.assignedTo.isEmpty
              ? 'Unassigned'
              : widget.task.assignedTo,
          avatarColor: widget.task.assigneeColor,
        ),
      ];
    }

    final colors = widget.task.colors;
    final members = <TeamMemberModel>[];
    final teamRepo = TeamRepository();

    for (int i = 0; i < names.length; i++) {
      final name = names[i];
      TeamMemberModel? matched = teamRepo.findCachedMember(
        memberId: i == 0 ? widget.task.assignedMemberId : null,
        name: name,
      );
      if (matched == null) {
        for (final def in TeamMemberModel.defaultMembers) {
          if (def.name.toLowerCase() == name.toLowerCase()) {
            matched = def;
            break;
          }
        }
      }

      if (matched != null) {
        members.add(matched);
      } else {
        final color = i < colors.length
            ? colors[i]
            : TeamMemberModel.distinctColorFor(name);
        members.add(TeamMemberModel(id: 'member_$i', name: name, avatarColor: color));
      }
    }

    return members;
  }

  Widget _buildAvatarCircle(TeamMemberModel member, {bool hasOverlapBorder = false}) {
    final isDone = widget.task.isDone;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: isDone ? const Color(0xFF363C48) : member.avatarColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: isDone
              ? const Color(0xFF252932)
              : (hasOverlapBorder ? AppColors.bgCard : const Color(0xFF434A59)),
          width: hasOverlapBorder ? 2.0 : 1.5,
        ),
      ),
      child: Center(
        child: Text(
          member.initials,
          style: TextStyle(
            color: isDone ? const Color(0xFF8E95A5) : Colors.white,
            fontSize: 9.5,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    Color priorityColor;
    Color priorityTextColor;
    String priorityText;

    final assignedMembers = _resolveAssignedMembers();
    final isMultiple = assignedMembers.length > 1;

    switch (task.priority) {
      case TaskPriority.high:
        priorityColor = AppColors.primary;
        priorityTextColor = Colors.white;
        priorityText = 'HIGH';
        break;
      case TaskPriority.medium:
        priorityColor = const Color(0xFFFBBF24);
        priorityTextColor = const Color(0xFF1F2937);
        priorityText = 'MEDIUM';
        break;
      case TaskPriority.low:
        priorityColor = const Color(0xFF6EE7B7);
        priorityTextColor = const Color(0xFF064E3B);
        priorityText = 'LOW';
        break;
    }

    if (task.isDone) {
      priorityColor = const Color(0xFF363C48);
      priorityTextColor = const Color(0xFF8E95A5);
    }

    final cardBody = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.enableAccordion ? toggleAccordion : null,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.showPriorityStrip) ...[
                Container(
                  width: 3,
                  height: 36,
                  decoration: BoxDecoration(
                    color: priorityColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (widget.showCompletionCheckbox) ...[
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onToggleCompletion,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: task.isDone
                            ? priorityColor
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: priorityColor,
                          width: 1.8,
                        ),
                      ),
                      child: task.isDone
                          ? Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: priorityColor.computeLuminance() > 0.5
                                  ? const Color(0xFF1F2937)
                                  : Colors.white,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title + Priority Tag
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: widget.showAssignedTo &&
                                  widget.teamNameSuffix != null &&
                                  widget.teamNameSuffix!.trim().isNotEmpty
                              ? TaskCardTitle(
                                  title: task.title,
                                  teamName: widget.teamNameSuffix,
                                  isTeamTask: true,
                                  isCompleted: task.isDone,
                                )
                              : Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: task.isDone
                                        ? const Color(0xFF7E8696)
                                        : Colors.white,
                                    decoration: task.isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                    decorationColor: const Color(0xFF7E8696),
                                    fontSize:
                                        context.rFont(14.5, min: 13, max: 16),
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                        ),
                  const SizedBox(width: 8),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: priorityColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          priorityText,
                          style: TextStyle(
                            color: priorityTextColor,
                            fontSize: context.rFont(9.5, min: 8.5, max: 11),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: task.isDone
                              ? const Color(0xFF363C48)
                              : (task.isUrgent
                                  ? const Color(0xFFFF7D65)
                                  : const Color(0xFF5B93FF)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          task.effectiveDueBadge,
                          style: TextStyle(
                            color: task.isDone ? const Color(0xFF8E95A5) : Colors.white,
                            fontSize: context.rFont(9.5, min: 8.5, max: 11),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
                    // "Assign to:" + Profile avatars on left & Deadline/Time on right
                    // (On Desktop with showAssignedTo == false: team name + tags (+N) on left, dd/mm/yyyy on right)
                    if (!widget.showAssignedTo) ...[
                      if ((widget.teamNameSuffix != null &&
                              widget.teamNameSuffix!.trim().isNotEmpty) ||
                          task.tags.isNotEmpty ||
                          task.deadline != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (widget.teamNameSuffix != null &&
                                      widget.teamNameSuffix!.trim().isNotEmpty)
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 140),
                                      child: Text(
                                        widget.teamNameSuffix!.trim(),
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
                                  ...task.tags.take(1).map((tag) {
                                    final accent =
                                        tag.backgroundColor.computeLuminance() <
                                                0.15
                                            ? (tag.textColor
                                                        .computeLuminance() >=
                                                    0.15
                                                ? tag.textColor
                                                : Color.lerp(
                                                    tag.backgroundColor,
                                                    Colors.white,
                                                    0.35,
                                                  )!)
                                            : tag.backgroundColor;
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: task.isDone
                                            ? const Color(0xFF363C48)
                                            : accent.withValues(alpha: 0.22),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        tag.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: task.isDone
                                              ? const Color(0xFF8E95A5)
                                              : accent,
                                          fontSize: 10.5,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.1,
                                        ),
                                      ),
                                    );
                                  }),
                                  if (task.tags.length > 1)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.borderSubtle
                                            .withValues(alpha: 0.5),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '+${task.tags.length - 1}',
                                        style: const TextStyle(
                                          color: AppColors.textMuted,
                                          fontSize: 10.5,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 15,
                                  height: 15,
                                  decoration: BoxDecoration(
                                    color: task.isDone
                                        ? const Color(0xFF363C48)
                                        : AppColors.primaryAccent
                                            .withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    task.isDone
                                        ? Icons.check_rounded
                                        : Icons.access_time_filled_rounded,
                                    size: 9,
                                    color: task.isDone
                                        ? const Color(0xFF8E95A5)
                                        : AppColors.primaryAccent,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  task.deadline != null
                                      ? '${task.deadline!.day.toString().padLeft(2, '0')}/${task.deadline!.month.toString().padLeft(2, '0')}/${task.deadline!.year}, ${task.deadline!.hour.toString().padLeft(2, '0')}:${task.deadline!.minute.toString().padLeft(2, '0')} WIB'
                                      : task.timeRange,
                                  style: TextStyle(
                                    color: task.isDone
                                        ? const Color(0xFF7E8696)
                                        : AppColors.textMuted,
                                    fontSize:
                                        context.rFont(10.5, min: 9.5, max: 12),
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ] else ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.showAssignedTo) ...[
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Assign to:',
                                style: TextStyle(
                                  color: task.isDone
                                      ? const Color(0xFF6B7280)
                                      : AppColors.textMuted,
                                  fontSize: context.rFont(11, min: 10, max: 12),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (isMultiple)
                                SizedBox(
                                  height: 24,
                                  width:
                                      24.0 + (assignedMembers.length - 1) * 15.0,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      for (int i = 0;
                                          i < assignedMembers.length;
                                          i++)
                                        Positioned(
                                          left: i * 15.0,
                                          child: _buildAvatarCircle(
                                            assignedMembers[i],
                                            hasOverlapBorder: true,
                                          ),
                                        ),
                                    ],
                                  ),
                                )
                              else
                                _buildAvatarCircle(
                                  assignedMembers.first,
                                  hasOverlapBorder: false,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: task.isDone
                              ? const Color(0xFF363C48)
                              : AppColors.primaryAccent.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          task.isDone ? Icons.check_rounded : Icons.access_time_filled_rounded,
                          size: 9,
                          color: task.isDone ? const Color(0xFF8E95A5) : AppColors.primaryAccent,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        !widget.showAssignedTo && task.deadline != null
                            ? TaskItemModel.formatDeadlineDateTime(
                                task.deadline!,
                              )
                            : task.timeRange,
                        style: TextStyle(
                          color: task.isDone
                              ? const Color(0xFF7E8696)
                              : AppColors.textMuted,
                          fontSize: context.rFont(10.5, min: 9.5, max: 12),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
                    ],
                      if (widget.showAssignedTo && task.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                TaskCardTagList(
                  itemCount: task.tags.length,
                  isExpanded: isAccordionExpanded,
                  isMuted: task.isDone,
                  badgeFontSize: 10,
                  badgePadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  itemBuilder: (_, index) {
                    final tag = task.tags[index];
                    final accent = tag.backgroundColor.computeLuminance() < 0.15
                        ? (tag.textColor.computeLuminance() >= 0.15
                            ? tag.textColor
                            : Color.lerp(tag.backgroundColor, Colors.white, 0.35)!)
                        : tag.backgroundColor;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: task.isDone
                            ? const Color(0xFF363C48)
                            : accent.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tag.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: task.isDone
                              ? const Color(0xFF8E95A5)
                              : accent,
                          fontSize: 10.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                    );
                  },
                ),
              ],
              TaskAccordionReveal(
                animation: accordionAnimation,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Divider(height: 1, color: AppColors.borderSubtle),
                      const SizedBox(height: 10),
                      Text(
                        'Assigned Members',
                        style: TextStyle(
                          color: AppColors.textWhite,
                          fontSize: context.rFont(11.5, min: 10.5, max: 13),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        task.assignedTo.isEmpty ? 'Unassigned' : task.assignedTo,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: context.rFont(12, min: 11, max: 13.5),
                          fontFamily: 'Inter',
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Description',
                        style: TextStyle(
                          color: AppColors.textWhite,
                          fontSize: context.rFont(11.5, min: 10.5, max: 13),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        (task.description != null &&
                                task.description!.trim().isNotEmpty)
                            ? task.description!.trim()
                            : 'No additional description',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: context.rFont(12, min: 11, max: 13.5),
                          fontFamily: 'Inter',
                          height: 1.35,
                        ),
                      ),
                      if (task.deadline != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Deadline',
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(11.5, min: 10.5, max: 13),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          TaskItemModel.formatDeadlineDateTime(task.deadline!),
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: context.rFont(12, min: 11, max: 13.5),
                            fontFamily: 'Inter',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      if (task.rubricComponentName != null &&
                          task.rubricComponentName!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Rubric: ${task.rubricComponentName}'
                          '${task.gradeWeightPercent != null ? ' (${task.gradeWeightPercent}%)' : ''}',
                          style: TextStyle(
                            color: AppColors.mintAccent,
                            fontSize: context.rFont(11.5, min: 10.5, max: 13),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      if (!widget.isAssignedToCurrentUser) ...[
                        const SizedBox(height: 8),
                        Text(
                          '*Assigned to ${task.assignedTo}. Only assigned members can complete this task.',
                          style: TextStyle(
                            color: const Color(0xFFEB6161),
                            fontSize: context.rFont(11, min: 10, max: 12.5),
                            fontFamily: 'Inter',
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (widget.onEdit != null || widget.onTap != null) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            key: ValueKey('team_edit_task_button_${task.id.isNotEmpty ? task.id : task.title}'),
                            onPressed: widget.onEdit ?? widget.onTap,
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
              task.isDone ? const Color(0xFF252932) : AppColors.bgCard;
          final openBg =
              task.isDone ? const Color(0xFF2B303C) : const Color(0xFF373E4F);
          final baseBorder =
              task.isDone ? const Color(0xFF383E4C) : Colors.transparent;
          final openBorder =
              task.isDone ? const Color(0xFF474E60) : AppColors.borderMedium;

          return Container(
            width: double.infinity,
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

    final hasEditAction = widget.onEdit != null || widget.onTap != null;
    final canComplete =
        widget.onToggleCompletion != null && widget.isAssignedToCurrentUser;

    if (!hasEditAction && !canComplete) {
      return cardContent;
    }

    if (!widget.enableSwipe) {
      return cardContent;
    }

    return TaskSwipeRevealAction(
      key: ValueKey('team_task_swipe_${task.id.isNotEmpty ? task.id : task.title}'),
      taskTitle: task.title,
      enabled: true,
      isCompleted: task.isDone,
      isActionLocked: false,
      enablePeekHint: widget.enablePeekHint,
      onEdit: widget.onEdit ?? widget.onTap,
      onDone: canComplete ? widget.onToggleCompletion : null,
      child: cardContent,
    );
  }
}

