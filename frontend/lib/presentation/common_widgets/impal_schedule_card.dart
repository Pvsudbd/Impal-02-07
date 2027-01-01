import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind, FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';
import '../../core/utils/responsive_context.dart';
import '../features/schedule/models/schedule_model.dart';
import '../features/schedule/models/schedule_repository.dart';
import 'pop_up_pemberitahuan.dart';

/// Reusable Schedule Card matching the sleek IMPAL Design System.
/// Supports both vertical list layouts and horizontal carousels.
/// Features left status accent strip, title, status pill (Ongoing, Overdue, Upcoming),
/// location info, time details, and quick action icons (Edit & Delete).
class ImpalScheduleCard extends StatelessWidget {
  /// Standard height of horizontal schedule cards on Home (single source of
  /// truth shared with Task Timeline + FilterBar combined height).
  static const double standardHorizontalCardHeight = 104.0;

  final ScheduleModel schedule;
  final bool isHorizontal;
  final bool isLast;
  final double? width;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleAlert;
  final Key? targetKey;
  final String? customTimeText;
  final double horizontalSpacing;
  final bool? enforceStandardHeight;
  final bool disableCardTap;

  const ImpalScheduleCard({
    super.key,
    required this.schedule,
    this.isHorizontal = false,
    this.isLast = false,
    this.width,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onToggleAlert,
    this.targetKey,
    this.customTimeText,
    this.horizontalSpacing = 12.0,
    this.enforceStandardHeight,
    this.disableCardTap = false,
  });

  @override
  Widget build(BuildContext context) {
    final statusLower = schedule.status.toLowerCase();
    final isOngoing = statusLower == 'ongoing';
    final isOverdue = statusLower == 'overdue' || statusLower == 'completed';
    final stripeColor = isOngoing ? const Color(0xFFFF826E) : const Color(0xFF8E95A5);
    final clockCircleColor = isOngoing ? const Color(0xFFFF7D65) : const Color(0xFF8E95A5);
    final bellColor = schedule.isAlertEnabled
        ? (isOngoing ? const Color(0xFFFF7D65) : const Color(0xFF8E95A5))
        : const Color(0xFF8E95A5);

    final cardWidth = isHorizontal ? (width ?? 285.0) : double.infinity;

    return Container(
      key: targetKey,
      width: cardWidth,
      margin: EdgeInsets.only(
        right: isHorizontal ? (isLast ? 0 : horizontalSpacing) : 0,
        bottom: !isHorizontal ? (isLast ? 0 : 10) : 0,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF323846),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disableCardTap ? null : (onTap ?? onEdit),
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (enforceStandardHeight ?? isHorizontal)
                  ? standardHorizontalCardHeight
                  : 0.0,
              maxHeight: (enforceStandardHeight ?? isHorizontal)
                  ? standardHorizontalCardHeight
                  : double.infinity,
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Left Indicator Stripe (5.0dp exact FigCraft spec)
                  Container(
                    width: 5.0,
                    color: stripeColor,
                  ),
                  const SizedBox(width: 9.0),
                  // 2. Card Content (Padding top:13/15, bottom:13/15, right:18)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        0,
                        (enforceStandardHeight ?? isHorizontal) ? 13 : 15,
                        18,
                        (enforceStandardHeight ?? isHorizontal) ? 13 : 15,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                      children: [
                        // Row 1: Title & Right Group (Bell + Status Pill)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                schedule.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: context.rFont(14.5, min: 13, max: 16),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Bell Icon Button (accessible touch target)
                            InkWell(
                              key: ValueKey('schedule_card_bell_btn_${schedule.id}'),
                              onTap: onToggleAlert,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 6,
                                ),
                                child: Icon(
                                  schedule.isAlertEnabled
                                      ? Icons.notifications_active_rounded
                                      : Icons.notifications_off_outlined,
                                  size: 15,
                                  color: bellColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            _buildStatusPill(isOngoing, isOverdue),
                          ],
                        ),

                        // Row 2: Location & Class info (7.5dp/9.0dp gap)
                        if (schedule.location != null &&
                            schedule.location!.trim().isNotEmpty) ...[
                          SizedBox(
                            height: (enforceStandardHeight ?? isHorizontal)
                                ? 7.5
                                : 9.0,
                          ),
                          Text(
                            (schedule.location!.trim().toLowerCase().startsWith('http://') ||
                                    schedule.location!.trim().toLowerCase().startsWith('https://'))
                                ? 'Online / Google Meet'
                                : schedule.location!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF8E95A5),
                              fontSize: context.rFont(11.0, min: 10, max: 12.5),
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              height: 1.25,
                              letterSpacing: 0.0,
                            ),
                          ),
                        ],

                        SizedBox(
                          height: (enforceStandardHeight ?? isHorizontal)
                              ? 7.5
                              : 9.0,
                        ),

                        // Row 3: Time Info & Quick Actions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Time Info (15x15 solid clock circle + time text)
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 15.0,
                                    height: 15.0,
                                    decoration: BoxDecoration(
                                      color: clockCircleColor,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.access_time_filled_rounded,
                                      color: Colors.white,
                                      size: 9.0,
                                    ),
                                  ),
                                  const SizedBox(width: 6.0),
                                  Flexible(
                                    child: Text(
                                      customTimeText ?? schedule.formattedTime,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: const Color(0xFF8E95A5),
                                        fontSize: context.rFont(10.8, min: 10, max: 12.0),
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w500,
                                        height: 1.2,
                                        letterSpacing: 0.0,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Quick Actions if provided (Delete) and Join Call Pill
                            if (schedule.hasMeetingUrl || onDelete != null)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (schedule.hasMeetingUrl) ...[
                                    _buildJoinCallButton(context),
                                    if (onDelete != null) const SizedBox(width: 8),
                                  ],
                                  if (onDelete != null)
                                    InkWell(
                                      onTap: onDelete,
                                      borderRadius: BorderRadius.circular(6),
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                        child: Icon(
                                          Icons.delete_outline_rounded,
                                          color: Color(0xFFFA6144),
                                          size: 15,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ],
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

  Widget _buildStatusPill(bool isOngoing, bool isOverdue) {
    final String label;
    final Color pillColor;

    if (isOngoing) {
      label = 'Ongoing';
      pillColor = const Color(0xFFFF826E);
    } else if (isOverdue) {
      label = 'Overdue';
      pillColor = const Color(0xFF8E95A5);
    } else {
      label = 'Upcoming';
      pillColor = const Color(0xFF8E95A5);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: pillColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildJoinCallButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('join_call_${schedule.id}'),
        onTap: () => _handleLaunchMeetingUrl(context, schedule.meetingUrl!),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minWidth: 62.0, maxWidth: 68.0),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.5),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981),
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3310B981),
                blurRadius: 6,
                offset: Offset(0, 1.5),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.videocam_rounded,
                color: Colors.white,
                size: 10.5,
              ),
              SizedBox(width: 3.0),
              Text(
                'Join Call',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 9.0,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.05,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _handleLaunchMeetingUrl(
    BuildContext context,
    String rawUrl,
  ) async {
    var url = rawUrl.trim();
    if (url.isEmpty) return;

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }

    final uri = Uri.tryParse(url);
    bool launched = false;
    if (uri != null) {
      try {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        launched = false;
      }
    }

    // Copy to clipboard as helper & fallback
    await Clipboard.setData(ClipboardData(text: url));

    if (context.mounted) {
      if (launched) {
        PopUpPemberitahuan.show(
          context,
          title: 'Opening Meeting Call',
          message:
              'Launching meeting in browser or app. Link also copied to clipboard.',
          icon: Icons.videocam_rounded,
          iconBgColor: PopUpPemberitahuan.positiveColor,
        );
      } else {
        PopUpPemberitahuan.show(
          context,
          title: 'Meeting Link Copied',
          message:
              'Could not launch browser directly. Link has been copied to your clipboard.',
          icon: Icons.link_rounded,
          iconBgColor: PopUpPemberitahuan.positiveColor,
        );
      }
    }
  }
}

/// Reusable horizontal schedule carousel with smart auto-centering / auto-focus on Ongoing schedule.
/// Schedules are laid out: [Overdue ...] (left) -> [Ongoing ...] (main focus) -> [Upcoming ...] (right).
/// Scrolling to the left reveals Overdue items, while scrolling to the right reveals Upcoming items.
class ImpalHorizontalScheduleList extends StatefulWidget {
  final List<ScheduleModel> schedules;
  final void Function(ScheduleModel schedule)? onCardTap;
  final void Function(ScheduleModel schedule)? onEdit;
  final void Function(ScheduleModel schedule)? onDelete;
  final void Function(ScheduleModel schedule)? onToggleAlert;
  final double cardWidth;
  final double cardSpacing;
  final double outerHorizontalPadding;
  final Key? scrollKey;
  final String Function(ScheduleModel schedule)? customTimeFormatter;

  const ImpalHorizontalScheduleList({
    super.key,
    required this.schedules,
    this.onCardTap,
    this.onEdit,
    this.onDelete,
    this.onToggleAlert,
    this.cardWidth = 285.0,
    this.cardSpacing = 12.0,
    this.outerHorizontalPadding = 0.0,
    this.scrollKey,
    this.customTimeFormatter,
  });

  static double resolveSnapPeekCardWidth(double availableWidth, int itemCount) {
    if (itemCount <= 1 || availableWidth <= 240.0) {
      return availableWidth;
    }
    final maxForPeek = math.max(240.0, availableWidth - 48.0);
    return (availableWidth * 0.84).clamp(240.0, maxForPeek);
  }

  @override
  State<ImpalHorizontalScheduleList> createState() =>
      _ImpalHorizontalScheduleListState();
}

class _ImpalHorizontalScheduleListState
    extends State<ImpalHorizontalScheduleList> {
  late final ScrollController _scrollController;
  bool _didAutoScroll = false;

  double get _effectiveCardWidth => widget.outerHorizontalPadding > 0
      ? widget.cardWidth
      : ImpalHorizontalScheduleList.resolveSnapPeekCardWidth(
          widget.cardWidth,
          widget.schedules.length,
        );

  double get _pitch => _effectiveCardWidth + widget.cardSpacing;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    ScheduleRepository().carouselFocusTick.addListener(_onCarouselFocusRequested);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToPrimaryCard());
  }

  void _onCarouselFocusRequested() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToPrimaryCard());
  }

  bool _didSchedulesChange(
    List<ScheduleModel> oldList,
    List<ScheduleModel> newList,
  ) {
    if (oldList.length != newList.length) return true;
    for (int i = 0; i < oldList.length; i++) {
      final a = oldList[i];
      final b = newList[i];
      if (a.id != b.id ||
          a.status != b.status ||
          a.date != b.date ||
          a.timeStart != b.timeStart ||
          a.timeEnd != b.timeEnd) {
        return true;
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant ImpalHorizontalScheduleList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_didSchedulesChange(oldWidget.schedules, widget.schedules)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToPrimaryCard());
    }
  }

  @override
  void dispose() {
    ScheduleRepository().carouselFocusTick.removeListener(_onCarouselFocusRequested);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToPrimaryCard() {
    if (!mounted || !_scrollController.hasClients || widget.schedules.isEmpty) {
      return;
    }

    // Find the first Ongoing schedule
    int targetIndex = widget.schedules.indexWhere(
      (s) => s.status.toLowerCase() == 'ongoing',
    );

    // If no Ongoing schedule exists, target the first Upcoming schedule
    if (targetIndex < 0) {
      targetIndex = widget.schedules.indexWhere(
        (s) =>
            s.status.toLowerCase() != 'overdue' &&
            s.status.toLowerCase() != 'completed',
      );
    }

    if (targetIndex >= 0) {
      final targetOffset = targetIndex * _pitch;
      final maxExtent = _scrollController.position.maxScrollExtent;
      final clampedOffset = targetOffset.clamp(0.0, maxExtent);

      if (!_didAutoScroll) {
        _scrollController.jumpTo(clampedOffset);
        _didAutoScroll = true;
      } else if ((_scrollController.offset - clampedOffset).abs() > 1.0) {
        _scrollController.animateTo(
          clampedOffset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveWidth = _effectiveCardWidth;
    final pitch = _pitch;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final isSnapPeek = widget.schedules.length > 1;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      child: SizedBox(
        height: ImpalScheduleCard.standardHorizontalCardHeight,
        child: ListView.builder(
          key: widget.scrollKey,
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(
            horizontal: widget.outerHorizontalPadding,
          ),
          physics: isSnapPeek
              ? _SnapPeekScrollPhysics(
                  itemExtent: pitch,
                  parent: const BouncingScrollPhysics(),
                )
              : const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          itemCount: widget.schedules.length,
          itemBuilder: (context, i) => _SnapPeekCardWrapper(
            index: i,
            pitch: pitch,
            controller: _scrollController,
            enabled: isSnapPeek && !disableMotion,
            child: ImpalScheduleCard(
              schedule: widget.schedules[i],
              isHorizontal: true,
              isLast: i == widget.schedules.length - 1,
              width: effectiveWidth,
              horizontalSpacing: widget.cardSpacing,
              customTimeText: widget.customTimeFormatter != null
                  ? widget.customTimeFormatter!(widget.schedules[i])
                  : null,
              onTap: widget.onCardTap != null
                  ? () => widget.onCardTap!(widget.schedules[i])
                  : (widget.onEdit != null
                      ? () => widget.onEdit!(widget.schedules[i])
                      : null),
              onEdit: widget.onEdit != null
                  ? () => widget.onEdit!(widget.schedules[i])
                  : null,
              onDelete: widget.onDelete != null
                  ? () => widget.onDelete!(widget.schedules[i])
                  : null,
              onToggleAlert: widget.onToggleAlert != null
                  ? () => widget.onToggleAlert!(widget.schedules[i])
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _SnapPeekCardWrapper extends StatelessWidget {
  final int index;
  final double pitch;
  final ScrollController controller;
  final bool enabled;
  final Widget child;

  const _SnapPeekCardWrapper({
    required this.index,
    required this.pitch,
    required this.controller,
    required this.enabled,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled || pitch <= 0) return child;

    return AnimatedBuilder(
      animation: controller,
      child: RepaintBoundary(child: child),
      builder: (context, cachedChild) {
        final offset = controller.hasClients ? controller.offset : 0.0;
        final currentPage = offset / pitch;
        final distance = (index - currentPage).abs().clamp(0.0, 1.0);
        if (distance <= 0.001) return cachedChild!;

        final opacity = (1.0 - 0.30 * distance).clamp(0.70, 1.0);
        final scale = 1.0 - 0.035 * distance;

        return FadeTransition(
          opacity: AlwaysStoppedAnimation<double>(opacity),
          child: Transform.scale(
            scale: scale,
            alignment: index < currentPage
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: cachedChild,
          ),
        );
      },
    );
  }
}

class _SnapPeekScrollPhysics extends ScrollPhysics {
  final double itemExtent;

  const _SnapPeekScrollPhysics({
    required this.itemExtent,
    super.parent,
  });

  @override
  _SnapPeekScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SnapPeekScrollPhysics(
      itemExtent: itemExtent,
      parent: buildParent(ancestor),
    );
  }

  double _getTargetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    double page = position.pixels / itemExtent;
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    return (page.roundToDouble() * itemExtent)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _getTargetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity,
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}
