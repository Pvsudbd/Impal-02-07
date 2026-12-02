import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';

/// Sliding Thumb segmented day filter tabs ('All', 'Today', 'Next 7 Days', 'Overdue').
///
/// Uses the spring-damped Sliding Thumb physics (`exp(-10*t)` + `cos/sin(12*t)`
/// with independent left/right velocity carry-over across interruptions) from
/// `flutter_motion_studio` (`reference_segmented_controls.dart`), styled with
/// IMPAL's existing colors (`AppColors.bgCard` rail + solid `AppColors.primary`
/// thumb), nested border radius (`r_inner = 10 - 3 = 7`), and 48 dp hit targets.
class TaskFilterBar extends StatefulWidget {
  static const double standardHeight = 32.0;

  final String selectedFilter;
  final ValueChanged<String> onFilterSelected;
  final List<String> filters;
  final List<Key?>? itemKeys;

  const TaskFilterBar({
    super.key,
    required this.selectedFilter,
    required this.onFilterSelected,
    this.filters = defaultFilters,
    this.itemKeys,
  });

  static const List<String> defaultFilters = [
    'All',
    'Today',
    'Next 7 Days',
    'Overdue',
  ];

  @override
  State<TaskFilterBar> createState() => _TaskFilterBarState();
}

class _TaskFilterBarState extends State<TaskFilterBar>
    with SingleTickerProviderStateMixin {
  static const double _springDurationMs = 650.0;
  static const double _railOuterRadius = 10.0;
  static const double _railPadding = 2.5;

  late final AnimationController _controller;
  late int _targetIndex;

  double _fromLeftUnit = 0.0;
  double _fromRightUnit = 1.0;
  double _leftVelocity = 0.0;
  double _rightVelocity = 0.0;

  int _resolveIndex(String filter) {
    final normalized = filter.trim().toLowerCase();
    final idx = widget.filters.indexWhere(
      (f) => f.toLowerCase() == normalized,
    );
    return idx >= 0 ? idx : 0;
  }

  double _spring(double a, double b, double velocity, double ms) {
    if (ms >= _springDurationMs) return b;
    final t = ms / 1000.0;
    final d = a - b;
    return b +
        math.exp(-10.0 * t) *
            (d * math.cos(12.0 * t) +
                (velocity + 10.0 * d) / 12.0 * math.sin(12.0 * t));
  }

  double _speed(double a, double b, double velocity, double ms) {
    if (ms >= _springDurationMs) return 0.0;
    return (_spring(a, b, velocity, ms + 0.1) - _spring(a, b, velocity, ms)) /
        0.0001;
  }

  ({double left, double right, double leftV, double rightV}) _evaluatePose(
    double ms,
    bool disableMotion,
  ) {
    final endLeft = _targetIndex.toDouble();
    final endRight = _targetIndex + 1.0;
    if (disableMotion || ms >= _springDurationMs) {
      return (left: endLeft, right: endRight, leftV: 0.0, rightV: 0.0);
    }
    return (
      left: _spring(_fromLeftUnit, endLeft, _leftVelocity, ms),
      right: _spring(_fromRightUnit, endRight, _rightVelocity, ms),
      leftV: _speed(_fromLeftUnit, endLeft, _leftVelocity, ms),
      rightV: _speed(_fromRightUnit, endRight, _rightVelocity, ms),
    );
  }

  @override
  void initState() {
    super.initState();
    _targetIndex = _resolveIndex(widget.selectedFilter);
    _fromLeftUnit = _targetIndex.toDouble();
    _fromRightUnit = _targetIndex + 1.0;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant TaskFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIndex = _resolveIndex(widget.selectedFilter);
    if (nextIndex == _targetIndex) return;

    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final ms = _controller.value * _springDurationMs;
    final current = _evaluatePose(ms, disableMotion);

    _targetIndex = nextIndex;
    _fromLeftUnit = current.left;
    _fromRightUnit = current.right;
    _leftVelocity = current.leftV;
    _rightVelocity = current.rightV;

    if (disableMotion) {
      _controller.value = 1.0;
    } else {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final count = widget.filters.length;
    const double innerRadius = _railOuterRadius - _railPadding;
    const double railHeight = TaskFilterBar.standardHeight;

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double innerWidth = math.max(
            0.0,
            constraints.maxWidth - (_railPadding * 2),
          );
          final double segmentWidth = innerWidth / count;

          return Container(
            height: railHeight,
            padding: const EdgeInsets.all(_railPadding),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(_railOuterRadius),
              border: Border.all(
                color: AppColors.borderSubtle,
                width: 0.75,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(innerRadius),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final double ms = _controller.value * _springDurationMs;
                  final pose = _evaluatePose(ms, disableMotion);

                  final double rawLeftPx = (pose.left * segmentWidth)
                      .clamp(0.0, math.max(0.0, innerWidth - segmentWidth))
                      .toDouble();
                  final double rawRightPx = (pose.right * segmentWidth)
                      .clamp(
                        math.min(innerWidth, rawLeftPx + segmentWidth * 0.72),
                        innerWidth,
                      )
                      .toDouble();
                  final double thumbWidth =
                      math.max(0.0, rawRightPx - rawLeftPx);

                  return Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      if (thumbWidth > 0)
                        Positioned(
                          left: rawLeftPx,
                          top: 0,
                          bottom: 0,
                          width: thumbWidth,
                          child: DecoratedBox(
                            key: const ValueKey('task_filter_sliding_thumb'),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(innerRadius),
                            ),
                          ),
                        ),
                      Row(
                        children: List.generate(count, (index) {
                          final filter = widget.filters[index];
                          final segLeft = index * segmentWidth;
                          final segRight = (index + 1) * segmentWidth;
                          final double overlap = segmentWidth > 0
                              ? (math.min(rawRightPx, segRight) -
                                          math.max(rawLeftPx, segLeft))
                                      .clamp(0.0, segmentWidth) /
                                  segmentWidth
                              : (index == _targetIndex ? 1.0 : 0.0);
                          final isSelected = index == _targetIndex;
                          final textColor = Color.lerp(
                            AppColors.textMuted,
                            Colors.white,
                            overlap,
                          )!;

                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: isSelected,
                              label: filter,
                              child: InkWell(
                                key: (widget.itemKeys != null &&
                                        index < widget.itemKeys!.length)
                                    ? widget.itemKeys![index]
                                    : null,
                                onTap: () => widget.onFilterSelected(filter),
                                borderRadius:
                                    BorderRadius.circular(innerRadius),
                                splashColor: Colors.transparent,
                                highlightColor: Colors.transparent,
                                child: SizedBox.expand(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: context.rSpacing(4),
                                    ),
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          filter,
                                          maxLines: 1,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: context.rFont(
                                              10.5,
                                              min: 9.0,
                                              max: 12.0,
                                            ),
                                            height: 1.15,
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.lerp(
                                              FontWeight.w500,
                                              FontWeight.w700,
                                              overlap,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
