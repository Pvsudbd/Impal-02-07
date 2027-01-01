import 'package:flutter/material.dart';

/// Shared One-at-a-Time accordion motion matching `ReferenceAccordion`
/// (`AccordionMotion.oneAtATime` with `MotionCurves.smoothGlide` over 380ms).
///
/// Only one task card stays expanded at a time: expanding a card smoothly
/// glides any previously open card shut.
mixin OneAtATimeAccordionMixin<T extends StatefulWidget>
    on State<T>, TickerProvider {
  /// Smooth glide curve from `flutter_motion_studio/lib/motion_catalog/core/motion_curves.dart`.
  static const Curve smoothGlide = Cubic(0.25, 0.9, 0.35, 1.0);
  static const Duration glideDuration = Duration(milliseconds: 380);

  static final ValueNotifier<Object?> _activeToken = ValueNotifier<Object?>(null);

  final Object _accordionToken = Object();
  late final AnimationController accordionController;
  Animation<double> get accordionAnimation => accordionController;
  bool _isAccordionExpanded = false;

  bool get isAccordionExpanded => _isAccordionExpanded;

  void initAccordion({bool initiallyExpanded = false}) {
    _isAccordionExpanded = initiallyExpanded;
    accordionController = AnimationController(
      vsync: this,
      duration: glideDuration,
      value: initiallyExpanded ? 1.0 : 0.0,
    );
    if (initiallyExpanded) {
      _activeToken.value = _accordionToken;
    }
    _activeToken.addListener(_handleExternalAccordionChange);
  }

  void _handleExternalAccordionChange() {
    if (!mounted) return;
    if (_activeToken.value != _accordionToken && _isAccordionExpanded) {
      _applyAccordionState(false);
    }
  }

  void toggleAccordion() {
    if (_isAccordionExpanded) {
      if (_activeToken.value == _accordionToken) {
        _activeToken.value = null;
      }
      _applyAccordionState(false);
    } else {
      _activeToken.value = _accordionToken;
      _applyAccordionState(true);
    }
  }

  void _applyAccordionState(bool expand) {
    if (!mounted || _isAccordionExpanded == expand) return;
    setState(() => _isAccordionExpanded = expand);

    if (MediaQuery.disableAnimationsOf(context)) {
      accordionController.value = expand ? 1.0 : 0.0;
    } else {
      accordionController.animateTo(
        expand ? 1.0 : 0.0,
        duration: glideDuration,
        curve: smoothGlide,
      );
    }
  }

  void disposeAccordion() {
    _activeToken.removeListener(_handleExternalAccordionChange);
    if (_activeToken.value == _accordionToken) {
      _activeToken.value = null;
    }
    accordionController.dispose();
  }
}

/// Smoothly reveals or collapses an accordion body using `heightFactor` and
/// `FadeTransition`, lazily building its subtree only while expanded (`> 0.001`)
/// and unmounting it when collapsed so hidden cards incur zero layout cost.
class TaskAccordionReveal extends StatefulWidget {
  final Animation<double> animation;
  final Widget? child;
  final WidgetBuilder? builder;

  const TaskAccordionReveal({
    super.key,
    required this.animation,
    this.child,
    this.builder,
  }) : assert(
          child != null || builder != null,
          'Either child or builder must be provided.',
        );

  @override
  State<TaskAccordionReveal> createState() => _TaskAccordionRevealState();
}

class _TaskAccordionRevealState extends State<TaskAccordionReveal> {
  late bool _isVisible;

  @override
  void initState() {
    super.initState();
    _isVisible = widget.animation.value > 0.001;
    widget.animation.addListener(_onAnimationTick);
  }

  @override
  void didUpdateWidget(covariant TaskAccordionReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeListener(_onAnimationTick);
      widget.animation.addListener(_onAnimationTick);
      _isVisible = widget.animation.value > 0.001;
    }
  }

  @override
  void dispose() {
    widget.animation.removeListener(_onAnimationTick);
    super.dispose();
  }

  void _onAnimationTick() {
    final nextVisible = widget.animation.value > 0.001;
    if (nextVisible != _isVisible && mounted) {
      setState(() => _isVisible = nextVisible);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) {
      return const SizedBox.shrink();
    }

    final content =
        widget.builder != null ? widget.builder!(context) : widget.child!;

    return AnimatedBuilder(
      animation: widget.animation,
      child: FadeTransition(
        opacity: widget.animation,
        child: RepaintBoundary(
          child: SizedBox(
            width: double.infinity,
            child: content,
          ),
        ),
      ),
      builder: (context, cachedChild) {
        final p = widget.animation.value.clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: p,
            child: IgnorePointer(
              ignoring: p < 0.999,
              child: ExcludeFocus(
                excluding: p < 0.999,
                child: ExcludeSemantics(
                  excluding: p < 0.999,
                  child: cachedChild,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
