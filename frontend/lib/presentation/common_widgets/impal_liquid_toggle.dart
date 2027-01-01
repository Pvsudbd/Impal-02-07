import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Liquid-droplet toggle switch adapted from `LiquidToggle` (`flutter_motion_studio`).
///
/// The knob stretches horizontally and squashes vertically while preserving
/// area during transit (`240ms`, `Curves.easeInOutCubic`), with IMPAL dark-slate
/// OFF colors and theme-adaptive ON colors.
class ImpalLiquidToggle extends StatefulWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;
  final double width;
  final double height;

  const ImpalLiquidToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor = AppColors.primary,
    this.width = 50.0,
    this.height = 28.0,
  });

  @override
  State<ImpalLiquidToggle> createState() => _ImpalLiquidToggleState();
}

class _ImpalLiquidToggleState extends State<ImpalLiquidToggle>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant ImpalLiquidToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final reduceMotion =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion) {
        _controller.value = widget.value ? 1.0 : 0.0;
      } else if (widget.value) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onChanged == null) return;
    widget.onChanged!(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onChanged != null;
    const padding = 3.5;
    final knobSize = widget.height - (padding * 2);
    final maxTravel = widget.width - knobSize - (padding * 2);

    final activeStart = Color.lerp(widget.activeColor, Colors.black, 0.14)!;
    final activeEnd = widget.activeColor;

    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      child: MouseRegion(
        cursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _handleTap : null,
          child: Opacity(
            opacity: enabled ? 1.0 : 0.55,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = reduceMotion
                      ? (widget.value ? 1.0 : 0.0)
                      : _controller.value;
                  final curve = Curves.easeInOutCubic.transform(t);
                  final stretch = 1.0 + 0.34 * math.sin(t * math.pi);
                  final knobWidth = math.min(
                    knobSize * stretch,
                    widget.width - padding * 2,
                  );
                  final knobLeft = (padding +
                          maxTravel * curve -
                          (knobWidth - knobSize) / 2)
                      .clamp(padding, widget.width - padding - knobWidth);

                  return Container(
                    width: widget.width,
                    height: widget.height,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.height / 2),
                      gradient: LinearGradient(
                        colors: [
                          Color.lerp(
                            const Color(0xFF252932),
                            activeStart,
                            t,
                          )!,
                          Color.lerp(
                            const Color(0xFF323846),
                            activeEnd,
                            t,
                          )!,
                        ],
                      ),
                      border: Border.all(
                        color: Color.lerp(
                          const Color(0xFF434A59),
                          widget.activeColor.withValues(alpha: 0.9),
                          t,
                        )!,
                        width: 1.4,
                      ),
                      boxShadow: [
                        if (t > 0.05)
                          BoxShadow(
                            color: widget.activeColor
                                .withValues(alpha: 0.25 * t),
                            blurRadius: 8 * t,
                            spreadRadius: 0.5 * t,
                          ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Positioned(
                          left: knobLeft,
                          child: Container(
                            width: knobWidth,
                            height: knobSize / math.sqrt(stretch),
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(knobSize / 2),
                              color: Color.lerp(
                                Colors.white70,
                                Colors.white,
                                t,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
