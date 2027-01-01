import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../../core/widgets/task_accordion_reveal.dart';
import '../../../../../core/widgets/task_card_tag_list.dart';
import '../../../../../core/widgets/task_card_title.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../profile/models/user_profile_model.dart';
import '../../../task/models/task_item_model.dart';
import '../../../team/models/team_member_model.dart';
import '../../../team/models/team_repository.dart';
import '../../models/dashboard_models.dart';

/// Desktop task grid card matching FigCraft `Card_Task_Dashboard` (node 1848).
/// Pure UI component with top-right pinned due badge, expandable mobile-parity
/// detail rows, completion action & swipe-to-complete, circular progress ring,
/// deadline timestamp, and tag pills.
class DesktopTaskGridCard extends StatefulWidget {
  final TaskItem task;
  final VoidCallback? onTap;
  final String? priorityLabel;
  final Color? priorityBgColor;
  final Color? priorityTextColor;
  final VoidCallback? onToggleComplete;
  final bool initiallyExpanded;

  const DesktopTaskGridCard({
    super.key,
    required this.task,
    required this.onTap,
    this.priorityLabel,
    this.priorityBgColor,
    this.priorityTextColor,
    this.onToggleComplete,
    this.initiallyExpanded = false,
  });

  @override
  State<DesktopTaskGridCard> createState() => _DesktopTaskGridCardState();
}

class _DesktopTaskGridCardState extends State<DesktopTaskGridCard>
    with
        SingleTickerProviderStateMixin,
        OneAtATimeAccordionMixin<DesktopTaskGridCard> {
  final LayerLink _layerLink = LayerLink();
  final Object _tapRegionGroupId = Object();
  OverlayEntry? _overlayEntry;
  double _overlayWidth = 320.0;

  @override
  void initState() {
    super.initState();
    initAccordion(initiallyExpanded: widget.initiallyExpanded);
    accordionController.addStatusListener(_handleOverlayStatus);
    if (widget.initiallyExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && isAccordionExpanded && _overlayEntry == null) {
          _showOverlay();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant DesktopTaskGridCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_overlayEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    accordionController.removeStatusListener(_handleOverlayStatus);
    _removeOverlay();
    disposeAccordion();
    super.dispose();
  }

  void _handleOverlayStatus(AnimationStatus status) {
    if (!isAccordionExpanded &&
        (status == AnimationStatus.dismissed ||
            status == AnimationStatus.completed)) {
      _removeOverlay();
    }
  }

  void _handleCardTap() {
    if (isAccordionExpanded) {
      toggleAccordion();
      if (MediaQuery.disableAnimationsOf(context)) {
        _removeOverlay();
      }
    } else {
      toggleAccordion();
      _showOverlay();
    }
  }

  void _closeOverlayIfOpen() {
    if (!mounted || !isAccordionExpanded) return;
    toggleAccordion();
    if (MediaQuery.disableAnimationsOf(context)) {
      _removeOverlay();
    }
  }

  void _showOverlay() {
    if (!mounted) return;
    _removeOverlay();

    final renderObj = context.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      _overlayWidth = renderObj.size.width;
    }

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) => _buildFloatingDetailOverlay(overlayContext),
    );
    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Widget _buildFloatingDetailOverlay(BuildContext overlayContext) {
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topLeft,
        followerAnchor: Alignment.topLeft,
        offset: Offset.zero,
        child: TapRegion(
          groupId: _tapRegionGroupId,
          child: SizedBox(
            key: ValueKey('desktop_task_detail_overlay_$_stableId'),
            width: _overlayWidth,
            child: _buildCardShell(overlayContext, includeAccordion: true),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection(
    BuildContext context,
    TaskItem task,
    bool isGroup,
    bool isParentTeamProject,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        const Divider(height: 1, color: Color(0xFF282B36)),
        const SizedBox(height: 10),
                          if (isGroup && task.groupMembers.isNotEmpty) ...[
                            const Text(
                              'Group Member :',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            for (final member in task.groupMembers)
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 4, bottom: 2),
                                child: Text(
                                  '• $member',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                          ],
                          if (task.isCollegeTask && task.course.isNotEmpty) ...[
                            Text(
                              'Course : ${task.course}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          if (task.notes.trim().isNotEmpty) ...[
                            Text(
                              'Notes : ${task.notes.trim()}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            'Date Created : ${task.dateCreated}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              fontFamily: 'Inter',
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              const Text(
                                'Centeroid Defuzzyfication :',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  fontFamily: 'Inter',
                                ),
                              ),
                              Text(
                                task.centroidDefuzzification,
                                style: const TextStyle(
                                  color: Color(0xFF6EE7B7),
                                  fontSize: 11,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              Text(
                                task.centroidScale,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 10.5,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ],
                          ),
                          if (_shouldShowDeleteRestrictionNotice(task)) ...[
                            const SizedBox(height: 6),
                            Text(
                              task.warningNotice,
                              style: const TextStyle(
                                color: Color(0xFFEB6161),
                                fontSize: 10.5,
                                fontFamily: 'Inter',
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                          if (widget.onTap != null ||
                              widget.onToggleComplete != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (widget.onTap != null)
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: ValueKey(
                                        'desktop_task_edit_btn_$_stableId',
                                      ),
                                      onPressed: () {
                                        _closeOverlayIfOpen();
                                        widget.onTap!.call();
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                          color: AppColors.borderSubtle,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 14,
                                      ),
                                      label: const Text(
                                        'Edit',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (widget.onTap != null &&
                                    widget.onToggleComplete != null)
                                  const SizedBox(width: 8),
                                if (widget.onToggleComplete != null)
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      key: ValueKey(
                                        'desktop_task_complete_btn_$_stableId',
                                      ),
                                      onPressed: () {
                                        if (isParentTeamProject &&
                                            !task.isCompleted) {
                                          PopUpPemberitahuan.teamProjectWarning(
                                            context,
                                          );
                                          return;
                                        }
                                        _closeOverlayIfOpen();
                                        widget.onToggleComplete!.call();
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: task.isCompleted
                                            ? const Color(0xFF5B93FF)
                                            : PopUpPemberitahuan.positiveColor,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      icon: Icon(
                                        task.isCompleted
                                            ? Icons.replay_rounded
                                            : Icons.task_alt_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        task.isCompleted ? 'Reopen' : 'Done',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
    );
  }

  String get _stableId =>
      widget.task.id.isNotEmpty ? widget.task.id : widget.task.title;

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

  ({String label, Color bg, Color text})? _resolvedPriorityBadge(
    TaskItem task,
    bool isGroup,
  ) {
    if (widget.priorityLabel != null &&
        widget.priorityLabel!.trim().isNotEmpty) {
      return (
        label: widget.priorityLabel!,
        bg: widget.priorityBgColor ?? AppColors.priorityHighBg,
        text: widget.priorityTextColor ?? AppColors.priorityHighText,
      );
    }
    if (!isGroup) return null;
    return switch (task.effectivePriority) {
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
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final isGroup = task.isTeamTask;
    final isParentTeamProject = isGroup && !task.id.startsWith('team_task_');

    final cardContent = TapRegion(
      groupId: _tapRegionGroupId,
      onTapOutside: (_) => _closeOverlayIfOpen(),
      child: CompositedTransformTarget(
        link: _layerLink,
        child: _buildCardShell(context, includeAccordion: false),
      ),
    );

    if (widget.onToggleComplete == null) {
      return cardContent;
    }

    return Dismissible(
      key: ValueKey('desktop_task_dismiss_$_stableId'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        HapticFeedback.lightImpact();
        if (isParentTeamProject && !task.isCompleted) {
          PopUpPemberitahuan.teamProjectWarning(context);
          return false;
        }
        widget.onToggleComplete!.call();
        return false;
      },
      background: Container(
        decoration: BoxDecoration(
          color: isParentTeamProject && !task.isCompleted
              ? const Color(0xFF5B93FF).withValues(alpha: 0.25)
              : PopUpPemberitahuan.positiveColor.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isParentTeamProject && !task.isCompleted
                ? const Color(0xFF5B93FF)
                : PopUpPemberitahuan.positiveColor,
          ),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              task.isCompleted
                  ? Icons.replay_rounded
                  : Icons.task_alt_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              task.isCompleted ? 'REOPEN' : 'DONE',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      child: cardContent,
    );
  }

  Widget _buildCardShell(
    BuildContext context, {
    required bool includeAccordion,
  }) {
    final task = widget.task;
    final isGroup = task.isTeamTask;
    final isParentTeamProject = isGroup && !task.id.startsWith('team_task_');
    final progressValue = task.progress;
    final ringColor = (progressValue ?? 0) >= 0.65
        ? const Color(0xFF5B93FF)
        : AppColors.mintAccent;
    final priorityBadge = _resolvedPriorityBadge(task, isGroup);
    final hasPriorityBadge = priorityBadge != null;

    final double titleRightPadding =
        (hasPriorityBadge ? 154.0 : 94.0) + (!task.isAlertEnabled ? 18.0 : 0.0);

    final borderColor = task.isCompleted
        ? AppColors.statusCompleted.withValues(alpha: 0.45)
        : AppColors.borderSubtle;

    return RepaintBoundary(
      child: Material(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        elevation: includeAccordion ? 12 : 0,
        shadowColor: const Color(0x66000000),
        child: InkWell(
          onTap: _handleCardTap,
          borderRadius: BorderRadius.circular(20),
          hoverColor: Colors.white.withValues(alpha: 0.03),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: context.rSpacing(18),
              vertical: context.rSpacing(16),
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Title + top-right pinned badges (anti-clustering stack)
                  Stack(
                    children: [
                      const SizedBox(width: double.infinity),
                      Padding(
                        padding: EdgeInsets.only(right: titleRightPadding),
                        child: TaskCardTitle(
                          title: task.title,
                          teamName: task.effectiveTeamName,
                          isTeamTask: isGroup,
                          isCompleted: task.isCompleted,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!task.isAlertEnabled)
                              const Padding(
                                padding: EdgeInsets.only(right: 4),
                                child: Tooltip(
                                  message: 'Notifications muted',
                                  child: Icon(
                                    Icons.notifications_off_outlined,
                                    size: 13,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                            if (priorityBadge != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: priorityBadge.bg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  priorityBadge.label,
                                  style: TextStyle(
                                    color: priorityBadge.text,
                                    fontSize: 10,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 2.5,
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
                            const SizedBox(width: 4),
                            Tooltip(
                              message: isAccordionExpanded
                                  ? 'Hide details'
                                  : 'Show details',
                              child: InkWell(
                                key: ValueKey('desktop_task_expand_$_stableId'),
                                onTap: _handleCardTap,
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: AnimatedBuilder(
                                    animation: accordionAnimation,
                                    builder: (context, _) {
                                      return Transform.rotate(
                                        angle: accordionAnimation.value * math.pi,
                                        child: const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 16,
                                          color: AppColors.textMuted,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Subtitle shown only for non-team tasks (matching mobile HomeTaskCard)
                  if (!isGroup &&
                      task.subtitle != null &&
                      task.subtitle!.isNotEmpty &&
                      task.subtitle!.trim().toLowerCase() != 'team members') ...[
                    const SizedBox(height: 6),
                    Text(
                      task.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: context.rFont(11, min: 10, max: 12),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),

                  // Middle content + optional circular progress ring (non-team only)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 15,
                              height: 15,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryAccent,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.access_time_filled_rounded,
                                size: 9.5,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                task.deadline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isGroup && progressValue != null) ...[
                        const SizedBox(width: 12),
                        _CircularProgressBadge(
                          progress: progressValue,
                          ringColor: ringColor,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Bottom tags + optional quick complete action
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: task.tags.isEmpty
                            ? const SizedBox.shrink()
                            : TaskCardTagList(
                                itemCount: task.tags.length,
                                isExpanded: isAccordionExpanded,
                                itemBuilder: (_, index) {
                                  final tag = task.tags[index];
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tag.bg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      tag.label,
                                      style: TextStyle(
                                        color: tag.text,
                                        fontSize: 10,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      if (widget.onToggleComplete != null) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: task.isCompleted
                              ? 'Reopen task'
                              : (isParentTeamProject
                                  ? 'Complete in Team Workspace'
                                  : 'Mark as completed'),
                          child: InkWell(
                            key: ValueKey(
                              'desktop_task_quick_complete_$_stableId',
                            ),
                            onTap: () {
                              if (isParentTeamProject && !task.isCompleted) {
                                PopUpPemberitahuan.teamProjectWarning(context);
                                return;
                              }
                              widget.onToggleComplete!.call();
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: (task.isCompleted
                                        ? const Color(0xFF5B93FF)
                                        : PopUpPemberitahuan.positiveColor)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                task.isCompleted
                                    ? Icons.replay_rounded
                                    : Icons.task_alt_rounded,
                                size: 15,
                                color: task.isCompleted
                                    ? const Color(0xFF5B93FF)
                                    : PopUpPemberitahuan.positiveColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  if (includeAccordion)
                    TaskAccordionReveal(
                      animation: accordionAnimation,
                      child: _buildDetailSection(
                        context,
                        task,
                        isGroup,
                        isParentTeamProject,
                      ),
                    ),
                ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircularProgressBadge extends StatelessWidget {
  final double progress;
  final Color ringColor;

  const _CircularProgressBadge({
    required this.progress,
    required this.ringColor,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final pct = (clamped * 100).round();

    return SizedBox(
      width: 48,
      height: 48,
      child: CustomPaint(
        painter: _ProgressRingPainter(
          progress: clamped,
          trackColor: const Color(0xFF3C4354),
          progressColor: ringColor,
        ),
        child: Center(
          child: Text(
            '$pct%',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ringColor,
              fontSize: 10,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  const _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 3.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

