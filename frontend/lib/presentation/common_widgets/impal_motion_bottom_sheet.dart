import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Standard modal bottom sheet helper enforcing `bottom_sheet_rules.md`:
/// - **Content-Adaptive Sizing:** Shrinks to fit compact content (`mainAxisSize: MainAxisSize.min`)
///   so short sheets never show empty space or stretch to full-screen.
/// - **Section-Aware Snap Points:** Supports `snapSectionKeys` so detents land
///   flush at the bottom of each logical section (never cutting a section in half),
///   falling back to `snapSizes` when section keys are not supplied.
/// - **Stacked Depth (`isCoveredNotifier`):** Gently scales & recesses a parent
///   sheet when a child sheet is stacked on top of it.
/// - **Drag-to-Close:** Dragging downward past the close threshold (`> 90dp` or
///   `> 32%` height) or flicking downward (`velocity > 500 px/s`) dismisses the sheet.
Future<T?> showImpalModalBottomSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, ScrollController scrollController)
      builder,
  double initialChildSize = 0.62,
  double maxChildSize = 0.92,
  List<double> snapSizes = const [0.50, 0.72, 0.92],
  List<GlobalKey>? snapSectionKeys,
  int? initialSnapSectionIndex,
  GlobalKey? stickyFooterKey,
  ValueListenable<int?>? snapToSectionNotifier,
  ValueListenable<bool>? isCoveredNotifier,
  Color? barrierColor,
  Color backgroundColor = const Color(0xFF282D37),
  BorderRadiusGeometry borderRadius =
      const BorderRadius.vertical(top: Radius.circular(24)),
  Key? sheetKey,
  bool showDragHandle = true,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.65),
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: false,
    useSafeArea: false,
    builder: (ctx) => ImpalMotionBottomSheet(
      key: sheetKey,
      initialChildSize: initialChildSize,
      maxChildSize: maxChildSize,
      snapSizes: snapSizes,
      snapSectionKeys: snapSectionKeys,
      initialSnapSectionIndex: initialSnapSectionIndex,
      stickyFooterKey: stickyFooterKey,
      snapToSectionNotifier: snapToSectionNotifier,
      isCoveredNotifier: isCoveredNotifier,
      backgroundColor: backgroundColor,
      borderRadius: borderRadius,
      showDragHandle: showDragHandle,
      builder: builder,
    ),
  );
}

/// Reusable `DragToClose` + `RubberBand` + `Section-Aware SnapPoints` bottom sheet container.
class ImpalMotionBottomSheet extends StatefulWidget {
  final Widget Function(BuildContext context, ScrollController scrollController)
      builder;
  final double initialChildSize;
  final double maxChildSize;
  final List<double> snapSizes;
  final List<GlobalKey>? snapSectionKeys;
  final int? initialSnapSectionIndex;
  final GlobalKey? stickyFooterKey;
  final ValueListenable<int?>? snapToSectionNotifier;
  final ValueListenable<bool>? isCoveredNotifier;
  final Color backgroundColor;
  final BorderRadiusGeometry borderRadius;
  final bool showDragHandle;

  const ImpalMotionBottomSheet({
    super.key,
    required this.builder,
    this.initialChildSize = 0.62,
    this.maxChildSize = 0.92,
    this.snapSizes = const [0.50, 0.72, 0.92],
    this.snapSectionKeys,
    this.initialSnapSectionIndex,
    this.stickyFooterKey,
    this.snapToSectionNotifier,
    this.isCoveredNotifier,
    this.backgroundColor = const Color(0xFF282D37),
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(24)),
    this.showDragHandle = true,
  });

  @override
  State<ImpalMotionBottomSheet> createState() => _ImpalMotionBottomSheetState();
}

class _ImpalMotionBottomSheetState extends State<ImpalMotionBottomSheet>
    with SingleTickerProviderStateMixin {
  static const double _flickVelocityThreshold = 750.0;
  static const double _closeDragDpThreshold = 140.0;
  static const double _maxRubberBandDp = 26.0;

  final GlobalKey _sheetBoxKey = GlobalKey();
  late final ScrollController _scrollController;
  late final AnimationController _animController;
  late final List<double> _fallbackSnaps;
  late final double _clampedMax;

  late final ValueNotifier<({double snapFraction, double offsetY, double rubber})>
      _sheetMotion;
  double _rubberBandRawUp = 0.0;
  double _animStartOffsetY = 0.0;
  double _animEndOffsetY = 0.0;
  double _animStartRubber = 0.0;
  double _animEndRubber = 0.0;
  double _animStartFraction = 0.0;
  double _animEndFraction = 0.0;
  bool _animatingSnap = false;
  bool _hasPopped = false;

  double get _activeSnapFraction => _sheetMotion.value.snapFraction;
  double get _dragOffsetY => _sheetMotion.value.offsetY;
  double get _rubberBandStretch => _sheetMotion.value.rubber;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _clampedMax = widget.maxChildSize.clamp(0.30, 0.94);

    final sorted = widget.snapSizes
        .map((s) => s.clamp(0.24, _clampedMax))
        .toSet()
        .toList()
      ..sort();
    _fallbackSnaps = sorted.isEmpty ? [_clampedMax] : sorted;
    final initialFraction = widget.initialChildSize.clamp(
      _fallbackSnaps.first,
      _clampedMax,
    );
    _sheetMotion = ValueNotifier((
      snapFraction: initialFraction,
      offsetY: 0.0,
      rubber: 0.0,
    ));

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(_onAnimTick);

    widget.snapToSectionNotifier?.addListener(_handleSnapToSectionRequest);
  }

  void _handleSnapToSectionRequest() {
    if (!mounted) return;
    // Ensure the sheet cap allows the expanding section to grow smoothly
    // frame-by-frame via AnimatedCrossFade without any post-animation jump.
    if (_activeSnapFraction < _clampedMax) {
      _animateTo(targetFraction: _clampedMax, targetOffsetY: 0.0);
    }
  }

  @override
  void dispose() {
    widget.snapToSectionNotifier?.removeListener(_handleSnapToSectionRequest);
    _sheetMotion.dispose();
    _animController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onAnimTick() {
    if (!mounted) return;
    final t = Curves.easeOutCubic.transform(_animController.value);
    _sheetMotion.value = (
      snapFraction: _animatingSnap
          ? _animStartFraction + (_animEndFraction - _animStartFraction) * t
          : _activeSnapFraction,
      offsetY: _animStartOffsetY + (_animEndOffsetY - _animStartOffsetY) * t,
      rubber: _animStartRubber + (_animEndRubber - _animStartRubber) * t,
    );
  }

  double _currentSheetHeight() {
    final box = _sheetBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) return box.size.height;
    return 320.0;
  }

  bool _hasScrollOverflow() {
    if (!_scrollController.hasClients) return false;
    return _scrollController.position.maxScrollExtent > 4.0;
  }

  /// Measures the exact bottom fraction of each section key inside the sheet
  /// (accounting for sheet top, current scroll offset, and sticky footer height).
  List<double> _resolveSnapFractions() {
    final keys = widget.snapSectionKeys;
    if (keys == null || keys.isEmpty) return _fallbackSnaps;

    final sheetBox =
        _sheetBoxKey.currentContext?.findRenderObject() as RenderBox?;
    if (sheetBox == null || !sheetBox.hasSize) return _fallbackSnaps;

    final screenH = MediaQuery.sizeOf(context).height;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final availableH = screenH - viewInsetsBottom;
    if (availableH <= 0) return _fallbackSnaps;

    final sheetTopGlobalY = sheetBox.localToGlobal(Offset.zero).dy;
    final sheetBottomGlobalY = sheetTopGlobalY + sheetBox.size.height;
    final scrollOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;

    double footerAndBottomPadding = 0.0;
    final footerBox = widget.stickyFooterKey?.currentContext?.findRenderObject()
        as RenderBox?;
    if (footerBox != null && footerBox.hasSize) {
      final footerTopY = footerBox.localToGlobal(Offset.zero).dy;
      footerAndBottomPadding =
          math.max(footerBox.size.height, sheetBottomGlobalY - footerTopY);
    } else {
      footerAndBottomPadding = 20.0 + MediaQuery.viewPaddingOf(context).bottom;
    }

    final fractions = <double>[];
    for (final key in keys) {
      final secBox = key.currentContext?.findRenderObject() as RenderBox?;
      if (secBox == null || !secBox.hasSize) continue;
      final secBottomInSheet =
          (secBox.localToGlobal(Offset(0, secBox.size.height)).dy -
                  sheetTopGlobalY) +
              scrollOffset +
              footerAndBottomPadding;
      final frac = (secBottomInSheet / availableH).clamp(0.24, _clampedMax);
      fractions.add(frac);
    }

    if (fractions.isEmpty) return _fallbackSnaps;
    fractions.sort();
    // Deduplicate snaps that are within 2% of each other
    final deduped = <double>[];
    for (final f in fractions) {
      if (deduped.isEmpty || (f - deduped.last).abs() > 0.025) {
        deduped.add(f);
      } else {
        deduped[deduped.length - 1] = f;
      }
    }
    return deduped;
  }

  void _popIfNeeded() {
    if (_hasPopped || !mounted) return;
    _hasPopped = true;
    Navigator.of(context).maybePop();
  }

  void _animateTo({
    double? targetFraction,
    double targetOffsetY = 0.0,
    double targetRubber = 0.0,
    VoidCallback? onComplete,
  }) {
    final disableMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final nextFraction = targetFraction ?? _activeSnapFraction;
    if (disableMotion) {
      _animController.stop();
      _rubberBandRawUp = 0.0;
      _sheetMotion.value = (
        snapFraction: nextFraction,
        offsetY: targetOffsetY,
        rubber: targetRubber,
      );
      onComplete?.call();
      return;
    }
    _animStartFraction = _activeSnapFraction;
    _animEndFraction = nextFraction;
    _animatingSnap = targetFraction != null;
    _animStartOffsetY = _dragOffsetY;
    _animEndOffsetY = targetOffsetY;
    _animStartRubber = _rubberBandStretch;
    _animEndRubber = targetRubber;
    _rubberBandRawUp = 0.0;
    _animController.duration = const Duration(milliseconds: 280);
    _animController.forward(from: 0.0).whenComplete(() {
      if (mounted) onComplete?.call();
    });
  }

  double _applyRubberBand(double rawUp) {
    if (rawUp <= 0.0) return 0.0;
    return _maxRubberBandDp * (1.0 - math.exp(-rawUp / 72.0));
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_hasPopped) return;
    _animController.stop();
    final dy = details.delta.dy;
    final screenH = MediaQuery.sizeOf(context).height;
    if (screenH <= 0) return;

    final snaps = _resolveSnapFractions();
    final minSnap = snaps.first;
    final maxSnap = math.min(_clampedMax, math.max(snaps.last, _clampedMax));

    // Pulling upward: expand snap fraction if content overflows, otherwise apply
    // smooth damped rubber-band stretch.
    if (dy < 0 && _dragOffsetY <= 0.0) {
      if (_hasScrollOverflow() && _activeSnapFraction < maxSnap) {
        _sheetMotion.value = (
          snapFraction:
              (_activeSnapFraction - dy / screenH).clamp(minSnap, maxSnap),
          offsetY: _dragOffsetY,
          rubber: _rubberBandStretch,
        );
      } else {
        _rubberBandRawUp += -dy;
        _sheetMotion.value = (
          snapFraction: _activeSnapFraction,
          offsetY: _dragOffsetY,
          rubber: _applyRubberBand(_rubberBandRawUp),
        );
      }
      return;
    }

    // Releasing rubber-band upward stretch smoothly when pulling back down
    if (dy > 0 && _rubberBandRawUp > 0.0) {
      _rubberBandRawUp = math.max(0.0, _rubberBandRawUp - dy);
      _sheetMotion.value = (
        snapFraction: _activeSnapFraction,
        offsetY: _dragOffsetY,
        rubber: _applyRubberBand(_rubberBandRawUp),
      );
      return;
    }

    // Pulling downward: step down snap fraction first if expanded & overflowing
    if (dy > 0 &&
        _dragOffsetY <= 0.0 &&
        _activeSnapFraction > minSnap &&
        _hasScrollOverflow()) {
      _sheetMotion.value = (
        snapFraction:
            (_activeSnapFraction - dy / screenH).clamp(minSnap, maxSnap),
        offsetY: _dragOffsetY,
        rubber: _rubberBandStretch,
      );
      return;
    }

    // Damped downward pull for Drag-to-Close
    _sheetMotion.value = (
      snapFraction: _activeSnapFraction,
      offsetY: math.max(0.0, _dragOffsetY + dy * 0.92),
      rubber: _rubberBandStretch,
    );
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_hasPopped) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    final sheetH = _currentSheetHeight();
    final closeThreshold = math.max(_closeDragDpThreshold, sheetH * 0.44);
    final snaps = _resolveSnapFractions();
    final minSnap = snaps.first;

    if (_rubberBandStretch > 0.0) {
      _animateTo(targetOffsetY: 0.0, targetRubber: 0.0);
      return;
    }

    if (_dragOffsetY > closeThreshold ||
        (velocity > _flickVelocityThreshold &&
            _dragOffsetY > 36.0 &&
            _activeSnapFraction <= minSnap + 0.04)) {
      HapticFeedback.lightImpact();
      _animateTo(
        targetOffsetY: sheetH + 36.0,
        onComplete: _popIfNeeded,
      );
      return;
    }

    if (_dragOffsetY > 0.0) {
      _animateTo(targetOffsetY: 0.0);
      return;
    }

    if (_hasScrollOverflow() || snaps.length > 1) {
      double target;
      if (velocity.abs() > _flickVelocityThreshold) {
        if (velocity < 0) {
          target = snaps.firstWhere(
            (s) => s > _activeSnapFraction + 0.02,
            orElse: () => snaps.last,
          );
        } else {
          target = snaps.lastWhere(
            (s) => s < _activeSnapFraction - 0.02,
            orElse: () => snaps.first,
          );
        }
      } else {
        target = snaps.reduce(
          (a, b) => (a - _activeSnapFraction).abs() <=
                  (b - _activeSnapFraction).abs()
              ? a
              : b,
        );
      }
      _animateTo(targetFraction: target, targetOffsetY: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final builtContent = RepaintBoundary(
      child: widget.builder(context, _scrollController),
    );

    Widget sheetContent = ValueListenableBuilder<
        ({double snapFraction, double offsetY, double rubber})>(
      valueListenable: _sheetMotion,
      child: builtContent,
      builder: (context, motion, cachedChild) {
        final effectiveFraction = viewInsetsBottom > 0
            ? math.max(motion.snapFraction, _clampedMax)
            : motion.snapFraction;
        final maxAllowedHeight =
            ((screenH - viewInsetsBottom) * effectiveFraction)
                .clamp(160.0, screenH * _clampedMax);

        return Padding(
          padding: EdgeInsets.only(bottom: viewInsetsBottom),
          child: Transform.translate(
            offset: Offset(0, motion.offsetY - motion.rubber),
            child: ConstrainedBox(
              key: _sheetBoxKey,
              constraints: BoxConstraints(maxHeight: maxAllowedHeight),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.backgroundColor,
                  borderRadius: widget.borderRadius,
                ),
                child: ClipRRect(
                  borderRadius: widget.borderRadius,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showDragHandle)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragUpdate: _handleDragUpdate,
                          onVerticalDragEnd: _handleDragEnd,
                          child: SizedBox(
                            width: double.infinity,
                            height: 28,
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF434A59),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Flexible(
                        fit: FlexFit.loose,
                        child: cachedChild!,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (widget.isCoveredNotifier != null) {
      sheetContent = ValueListenableBuilder<bool>(
        valueListenable: widget.isCoveredNotifier!,
        builder: (context, isCovered, child) {
          return AnimatedScale(
            scale: isCovered ? 0.94 : 1.0,
            alignment: Alignment.bottomCenter,
            duration: disableMotion
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: isCovered ? 0.72 : 1.0,
              duration: disableMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              child: child,
            ),
          );
        },
        child: sheetContent,
      );
    }

    return sheetContent;
  }
}
