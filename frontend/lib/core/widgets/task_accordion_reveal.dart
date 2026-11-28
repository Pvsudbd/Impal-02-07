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
/// `Opacity` (identical to `ReferenceAccordion._reveal`), removing hidden
/// children from layout/semantics when collapsed.
class TaskAccordionReveal extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const TaskAccordionReveal({
    super.key,
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: FadeTransition(
        opacity: animation,
        child: RepaintBoundary(
          child: SizedBox(
            width: double.infinity,
            child: child,
          ),
        ),
      ),
      builder: (context, cachedChild) {
        final p = animation.value.clamp(0.0, 1.0);
        return Offstage(
          offstage: p <= 0.001,
          child: ClipRect(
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
          ),
        );
      },
    );
  }
}
