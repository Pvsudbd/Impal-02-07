import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Pull-to-refresh wrapper implementing the Goo Drop motion from
/// `flutter_motion_studio` (`GooDropRefresh` / `PullToRefreshBox`), adapted for
/// scrollable views (`CustomScrollView`, `ListView`, `HomeParallaxScroll`).
class ImpalGooDropRefresh extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final double triggerThreshold;
  final double maxDragOffset;
  final double refreshHeight;
  final Color? primaryColor;
  final Color? secondaryColor;
  final Color? spinnerColor;

  const ImpalGooDropRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
    this.triggerThreshold = 75.0,
    this.maxDragOffset = 135.0,
    this.refreshHeight = 58.0,
    this.primaryColor,
    this.secondaryColor,
    this.spinnerColor,
  });

  @override
  State<ImpalGooDropRefresh> createState() => _ImpalGooDropRefreshState();
}

class _ImpalGooDropRefreshState extends State<ImpalGooDropRefresh>
    with TickerProviderStateMixin {
  final ValueNotifier<double> _dragOffset = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> _isRefreshingNotifier = ValueNotifier<bool>(false);

  late final AnimationController _springController;
  Animation<double>? _springAnimation;
  late final AnimationController _clock;
  bool _loadingClockActive = false;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(() {
        if (_springAnimation != null && mounted) {
          _dragOffset.value = _springAnimation!.value;
        }
      });

    _clock = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void dispose() {
    _dragOffset.dispose();
    _isRefreshingNotifier.dispose();
    _springController.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _syncClock(bool refreshing, bool reduced) {
    if (_loadingClockActive == refreshing && _reducedMotion == reduced) return;
    _loadingClockActive = refreshing;
    _reducedMotion = reduced;
    if (refreshing && !reduced) {
      _clock.repeat();
    } else {
      _clock.stop();
      _clock.value = 0.0;
    }
  }

  void _applyDragDelta(double delta) {
    if (_isRefreshingNotifier.value || delta == 0.0) return;
    _springController.stop();
    final current = _dragOffset.value;
    final resistance =
        (1.0 - (current / (widget.maxDragOffset * 1.5))).clamp(0.25, 1.0);
    final next =
        (current + (delta * resistance)).clamp(0.0, widget.maxDragOffset);
    if (next != current) {
      _dragOffset.value = next;
    }
  }

  void _animateTo(
    double target, {
    Curve curve = Curves.easeOutCubic,
    int durationMs = 280,
  }) {
    _springAnimation = Tween<double>(
      begin: _dragOffset.value,
      end: target,
    ).animate(CurvedAnimation(
      parent: _springController,
      curve: curve,
    ));
    _springController.duration =
        MediaQuery.maybeDisableAnimationsOf(context) == true
            ? Duration.zero
            : Duration(milliseconds: durationMs);
    _springController.forward(from: 0.0);
  }

  Future<void> _triggerRefresh() async {
    if (_isRefreshingNotifier.value) return;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _isRefreshingNotifier.value = true;
    _syncClock(true, reduced);
    _animateTo(widget.refreshHeight, curve: Curves.easeOutCubic, durationMs: 240);

    try {
      await Future.wait([
        widget.onRefresh(),
        if (!reduced) Future.delayed(const Duration(milliseconds: 420)),
      ]);
    } finally {
      if (mounted) {
        _animateTo(0.0, curve: Curves.easeInOutCubic, durationMs: 300);
        final settleDelay = reduced
            ? Duration.zero
            : const Duration(milliseconds: 300);
        Future.delayed(settleDelay, () {
          if (mounted) {
            _isRefreshingNotifier.value = false;
            _syncClock(false, reduced);
          }
        });
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is OverscrollNotification) {
      if (!_isRefreshingNotifier.value &&
          notification.overscroll < 0 &&
          notification.metrics.pixels <= notification.metrics.minScrollExtent) {
        _applyDragDelta(-notification.overscroll);
      }
    } else if (notification is ScrollUpdateNotification) {
      if (!_isRefreshingNotifier.value && notification.dragDetails != null) {
        final minExtent = notification.metrics.minScrollExtent;
        final currentOffset = _dragOffset.value;
        final delta = -(notification.scrollDelta ?? 0.0);
        if (notification.metrics.pixels < minExtent) {
          if (delta > 0 || currentOffset > 0) {
            _applyDragDelta(delta);
          }
        } else if (currentOffset > 0 && delta != 0.0) {
          _applyDragDelta(delta);
        }
      }
    } else if (notification is ScrollEndNotification) {
      final currentOffset = _dragOffset.value;
      if (!_isRefreshingNotifier.value && currentOffset > 0) {
        if (currentOffset >= widget.triggerThreshold) {
          _triggerRefresh();
        } else {
          _animateTo(0.0, curve: Curves.easeOutCubic);
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncClock(_isRefreshingNotifier.value, reduced);

    final primary = widget.primaryColor ?? AppColors.primary;
    final secondary = widget.secondaryColor ?? AppColors.primaryLight;
    final spinner = widget.spinnerColor ?? Colors.white;
    final cachedChild = RepaintBoundary(child: widget.child);

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: ValueListenableBuilder<double>(
        valueListenable: _dragOffset,
        child: cachedChild,
        builder: (context, offset, child) {
          final isRefreshing = _isRefreshingNotifier.value;
          final pull = isRefreshing
              ? 1.0
              : (offset / widget.triggerThreshold).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              if (offset > 2.0)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: widget.maxDragOffset,
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_clock, _isRefreshingNotifier]),
                        builder: (context, _) => CustomPaint(
                          key: const ValueKey('goo_drop_refresh_indicator'),
                          size: Size(double.infinity, widget.maxDragOffset),
                          painter: _GooDropPainter(
                            pull: pull,
                            currentHeight: offset,
                            time: reduced ? 0.25 : _clock.value,
                            loading: _isRefreshingNotifier.value,
                            primaryColor: primary,
                            secondaryColor: secondary,
                            spinnerColor: spinner,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, offset),
                child: child,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GooDropPainter extends CustomPainter {
  final double pull;
  final double currentHeight;
  final double time;
  final bool loading;
  final Color primaryColor;
  final Color secondaryColor;
  final Color spinnerColor;

  _GooDropPainter({
    required this.pull,
    required this.currentHeight,
    required this.time,
    required this.loading,
    required this.primaryColor,
    required this.secondaryColor,
    required this.spinnerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, currentHeight / 2);
    final phase = time * math.pi * 2;
    final paint = Paint()
      ..shader = LinearGradient(colors: [primaryColor, secondaryColor])
          .createShader(Rect.fromCircle(center: c, radius: 35));

    final stretch = loading ? 1.0 : 1 + 0.6 * math.sin(pull * math.pi);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1 / stretch, stretch);
    canvas.drawCircle(Offset.zero, 12 * pull, paint);
    canvas.restore();

    if (loading) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 7),
        phase,
        math.pi * 1.5,
        false,
        Paint()
          ..color = spinnerColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GooDropPainter oldDelegate) {
    return oldDelegate.pull != pull ||
        oldDelegate.currentHeight != currentHeight ||
        oldDelegate.time != time ||
        oldDelegate.loading != loading ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.spinnerColor != spinnerColor;
  }
}
