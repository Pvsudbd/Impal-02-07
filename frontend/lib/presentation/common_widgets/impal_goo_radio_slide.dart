import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_context.dart';

/// Option item for [ImpalGooRadioSlide].
class ImpalRadioSlideOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const ImpalRadioSlideOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// Vertical radio group with a shared travelling dot that stretches along the
/// Y-axis while sliding between options, adapted from `GooRadioSlide` in
/// `flutter_motion_studio` (`goo_radio_slide.dart`).
class ImpalGooRadioSlide<T> extends StatefulWidget {
  final List<ImpalRadioSlideOption<T>> options;
  final T selectedValue;
  final ValueChanged<T>? onChanged;
  final bool enabled;
  final Color activeColor;

  const ImpalGooRadioSlide({
    super.key,
    required this.options,
    required this.selectedValue,
    this.onChanged,
    this.enabled = true,
    this.activeColor = AppColors.primaryAccent,
  });

  @override
  State<ImpalGooRadioSlide<T>> createState() => _ImpalGooRadioSlideState<T>();
}

class _ImpalGooRadioSlideState<T> extends State<ImpalGooRadioSlide<T>>
    with SingleTickerProviderStateMixin {
  static const double _cardHeight = 56.0;
  static const double _itemGap = 8.0;
  static const double _rowStride = _cardHeight + _itemGap;
  static const double _horizontalPadding = 14.0;
  static const double _radioSize = 20.0;
  static const double _dotSize = 10.0;

  late int _selectedIndex;
  late double _fromIndex;
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: 1,
  );

  int _resolveIndex(T value) {
    final idx = widget.options.indexWhere((o) => o.value == value);
    return idx >= 0 ? idx : 0;
  }

  double get _position {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return _selectedIndex.toDouble();
    }
    return _fromIndex +
        (_selectedIndex - _fromIndex) *
            Curves.easeInOutCubic.transform(_clock.value);
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _resolveIndex(widget.selectedValue);
    _fromIndex = _selectedIndex.toDouble();
  }

  @override
  void didUpdateWidget(covariant ImpalGooRadioSlide<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIdx = _resolveIndex(widget.selectedValue);
    if (nextIdx != _selectedIndex) {
      _animateTo(nextIdx, notify: false);
    }
  }

  void _animateTo(int index, {required bool notify}) {
    if (index == _selectedIndex) return;
    final from = _position;
    setState(() {
      _fromIndex = from;
      _selectedIndex = index;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1.0;
    } else {
      _clock.forward(from: 0);
    }
    if (notify) {
      widget.onChanged?.call(widget.options[index].value);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) return const SizedBox.shrink();

    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final activeColor = widget.enabled ? widget.activeColor : AppColors.textMuted;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) {
          final stretch = disableMotion
              ? 1.0
              : 1.0 + 1.1 * math.sin(_clock.value * math.pi);
          const dotLeft =
              _horizontalPadding + (_radioSize - _dotSize) / 2.0;
          final dotTop =
              _position * _rowStride + (_cardHeight - _dotSize) / 2.0;

          return Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(widget.options.length, (i) {
                  final option = widget.options[i];
                  final isSelected = i == _selectedIndex;
                  final isLast = i == widget.options.length - 1;

                  return GestureDetector(
                    onTap: widget.enabled
                        ? () => _animateTo(i, notify: true)
                        : null,
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      height: _cardHeight,
                      margin: EdgeInsets.only(bottom: isLast ? 0 : _itemGap),
                      padding: const EdgeInsets.symmetric(
                        horizontal: _horizontalPadding,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF3B4353)
                            : AppColors.bgCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? activeColor.withValues(alpha: 0.75)
                              : const Color(0xFF434A59).withValues(alpha: 0.5),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: _radioSize,
                            height: _radioSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? activeColor
                                    : const Color(0xFF64748B),
                                width: 1.8,
                              ),
                            ),
                          ),
                          SizedBox(width: context.rSpacing(12)),
                          if (option.icon != null) ...[
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? activeColor.withValues(alpha: 0.18)
                                    : const Color(0xFF334155)
                                        .withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                option.icon,
                                size: 18,
                                color: isSelected
                                    ? activeColor
                                    : AppColors.textMuted,
                              ),
                            ),
                            SizedBox(width: context.rSpacing(10)),
                          ],
                          Expanded(
                            child: Text(
                              option.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.enabled
                                    ? Colors.white
                                    : AppColors.textMuted,
                                fontSize: context.rFont(13.5, min: 12, max: 15),
                                fontFamily: 'Inter',
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              Positioned(
                left: dotLeft,
                top: dotTop,
                child: IgnorePointer(
                  child: Transform.scale(
                    scaleY: stretch,
                    scaleX: 1 / math.sqrt(stretch),
                    child: Container(
                      key: const ValueKey('radio-travelling-dot'),
                      width: _dotSize,
                      height: _dotSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: activeColor,
                        boxShadow: [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.45),
                            blurRadius: 7,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
