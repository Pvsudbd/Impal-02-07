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
  double _dragOffset = 0.0;
  bool _isRefreshing = false;

  late final AnimationController _springController;
  Animation<double>? _springAnimation;
  late final AnimationController _clock;
  bool _loadingClockActive = false;
  bool _reducedMotion = false;

  double get _pullProgress =>
      (_dragOffset / widget.triggerThreshold).clamp(0.0, 1.6);

  @override
  void initState() {
    super.initState();
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(() {
        if (_springAnimation != null && mounted) {
          setState(() {
            _dragOffset = _springAnimation!.value;
          });
        }
      });

    _clock = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void dispose() {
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
    if (_isRefreshing || delta == 0.0) return;
    _springController.stop();
    final resistance =
        (1.0 - (_dragOffset / (widget.maxDragOffset * 1.5))).clamp(0.25, 1.0);
    final next =
        (_dragOffset + (delta * resistance)).clamp(0.0, widget.maxDragOffset);
    if (next != _dragOffset) {
      setState(() {
        _dragOffset = next;
      });
    }
  }

  void _animateTo(
    double target, {
    Curve curve = Curves.easeOutBack,
    int durationMs = 320,
  }) {
    _springAnimation = Tween<double>(
      begin: _dragOffset,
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
    if (_isRefreshing) return;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() {
      _isRefreshing = true;
    });
    _animateTo(widget.refreshHeight, curve: Curves.easeOutQuad, durationMs: 250);

    try {
      await Future.wait([
        widget.onRefresh(),
        if (!reduced) Future.delayed(const Duration(milliseconds: 450)),
      ]);
    } finally {
      if (mounted) {
        _animateTo(0.0, curve: Curves.easeInOutCubic, durationMs: 360);
        final settleDelay = reduced
            ? Duration.zero
            : const Duration(milliseconds: 360);
        Future.delayed(settleDelay, () {
          if (mounted) {
            setState(() {
              _isRefreshing = false;
            });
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
      if (!_isRefreshing &&
          notification.overscroll < 0 &&
          notification.metrics.pixels <= notification.metrics.minScrollExtent) {
        _applyDragDelta(-notification.overscroll);
      }
    } else if (notification is ScrollUpdateNotification) {
      if (!_isRefreshing) {
        final minExtent = notification.metrics.minScrollExtent;
        if (notification.metrics.pixels < minExtent &&
            notification.dragDetails != null) {
          final delta = -(notification.scrollDelta ?? 0.0);
          if (delta > 0 || _dragOffset > 0) {
            _applyDragDelta(delta);
          }
        } else if (notification.metrics.pixels > minExtent &&
            _dragOffset > 0 &&
            notification.dragDetails != null) {
          _applyDragDelta(-(notification.scrollDelta ?? 0.0));
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_isRefreshing && _dragOffset > 0) {
        if (_dragOffset >= widget.triggerThreshold) {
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
    _syncClock(_isRefreshing, reduced);

    final primary = widget.primaryColor ?? AppColors.primary;
    final secondary = widget.secondaryColor ?? AppColors.primaryLight;
    final spinner = widget.spinnerColor ?? Colors.white;
    final pull = _isRefreshing ? 1.0 : _pullProgress.clamp(0.0, 1.0);

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (_dragOffset > 2.0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: _dragOffset,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _clock,
                  builder: (context, _) => CustomPaint(
                    key: const ValueKey('goo_drop_refresh_indicator'),
                    size: Size(double.infinity, _dragOffset),
                    painter: _GooDropPainter(
                      pull: pull,
                      time: reduced ? 0.25 : _clock.value,
                      loading: _isRefreshing,
                      primaryColor: primary,
                      secondaryColor: secondary,
                      spinnerColor: spinner,
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(0, _dragOffset),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _GooDropPainter extends CustomPainter {
  final double pull;
  final double time;
  final bool loading;
  final Color primaryColor;
  final Color secondaryColor;
  final Color spinnerColor;

  _GooDropPainter({
    required this.pull,
    required this.time,
    required this.loading,
    required this.primaryColor,
    required this.secondaryColor,
    required this.spinnerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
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
        oldDelegate.time != time ||
        oldDelegate.loading != loading ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.spinnerColor != spinnerColor;
  }
}
