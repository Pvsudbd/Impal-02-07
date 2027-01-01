import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_schedule_card.dart';
import '../../../common_widgets/impal_section_header.dart';
import 'task_filter_bar.dart';

/// Section showing Timeline priority counters in 3 side-by-side cards.
///
/// Complies with AGENTS.md ResponsiveContext, Tabular Numbers, and TactileBounce
/// micro-interaction from `flutter_motion_studio`.
class TaskTimelineSummary extends StatelessWidget {
  static const double filterBarSpacing = 8.0;
  static const double cardHeight =
      ImpalScheduleCard.standardHorizontalCardHeight -
          TaskFilterBar.standardHeight -
          filterBarSpacing;

  final int highCount;
  final int mediumCount;
  final int lowCount;
  final String? selectedPriority;
  final ValueChanged<String?>? onPrioritySelected;
  final Widget? trailingHeader;

  const TaskTimelineSummary({
    super.key,
    this.highCount = 3,
    this.mediumCount = 1,
    this.lowCount = 2,
    this.selectedPriority,
    this.onPrioritySelected,
    this.trailingHeader,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ImpalSectionHeader(
          title: 'Task Overview',
          trailing: trailingHeader,
        ),
        SizedBox(height: context.rSpacing(10)),
        Row(
          children: [
            Expanded(
              child: _TactileCounterCard(
                count: highCount,
                label: 'High',
                isSelected: selectedPriority?.toLowerCase() == 'high',
                onTap: () => onPrioritySelected?.call(
                  selectedPriority?.toLowerCase() == 'high' ? null : 'High',
                ),
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileCounterCard(
                count: mediumCount,
                label: 'Medium',
                isSelected: selectedPriority?.toLowerCase() == 'medium',
                onTap: () => onPrioritySelected?.call(
                  selectedPriority?.toLowerCase() == 'medium' ? null : 'Medium',
                ),
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileCounterCard(
                count: lowCount,
                label: 'Low',
                isSelected: selectedPriority?.toLowerCase() == 'low',
                onTap: () => onPrioritySelected?.call(
                  selectedPriority?.toLowerCase() == 'low' ? null : 'Low',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TactileCounterCard extends StatefulWidget {
  final int count;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TactileCounterCard({
    required this.count,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_TactileCounterCard> createState() => _TactileCounterCardState();
}

class _TactileCounterCardState extends State<_TactileCounterCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          if (_isPressed) {
            setState(() => _isPressed = false);
            widget.onTap();
          }
        },
        onTapCancel: () {
          if (_isPressed) setState(() => _isPressed = false);
        },
        child: AnimatedScale(
          scale: (!disableMotion && _isPressed) ? 0.95 : 1.0,
          duration: disableMotion
              ? Duration.zero
              : const Duration(milliseconds: 140),
          curve: const Cubic(0.16, 1.0, 0.3, 1.0),
          child: AnimatedContainer(
            duration: disableMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            constraints: const BoxConstraints(
              minHeight: TaskTimelineSummary.cardHeight,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: context.rSpacing(14),
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? AppColors.primaryAccent.withValues(alpha: 0.14)
                  : AppColors.bgCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isSelected
                    ? AppColors.primaryAccent
                    : AppColors.borderSubtle,
                width: 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.count.toString(),
                  style: TextStyle(
                    color: widget.isSelected
                        ? AppColors.primaryAccent
                        : AppColors.textWhite,
                    fontSize: context.rFont(20, min: 17, max: 24),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: TextStyle(
                      color:
                          widget.isSelected ? Colors.white : AppColors.textMuted,
                      fontSize: context.rFont(12, min: 11, max: 14),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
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
