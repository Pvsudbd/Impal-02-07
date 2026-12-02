import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_schedule_card.dart';
import '../../../common_widgets/impal_section_header.dart';
import '../../task/widgets/task_filter_bar.dart';

/// Section showing Schedule category counters ('Lecture', 'Meeting', 'External')
/// in 3 side-by-side tactile cards, matching [TaskTimelineSummary] height and
/// rhythm so [HomeParallaxScroll] aligns consistently across main tabs.
class ScheduleOverviewSummary extends StatelessWidget {
  static const double filterBarSpacing = 8.0;
  static const double cardHeight =
      ImpalScheduleCard.standardHorizontalCardHeight -
          TaskFilterBar.standardHeight -
          filterBarSpacing;

  final int lectureCount;
  final int meetingCount;
  final int externalCount;
  final String? selectedCategory;
  final ValueChanged<String?>? onCategorySelected;

  const ScheduleOverviewSummary({
    super.key,
    required this.lectureCount,
    required this.meetingCount,
    required this.externalCount,
    this.selectedCategory,
    this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const ImpalSectionHeader(title: 'Schedule Overview'),
        SizedBox(height: context.rSpacing(10)),
        Row(
          children: [
            Expanded(
              child: _TactileScheduleCounterCard(
                count: lectureCount,
                label: 'Lecture',
                isSelected: selectedCategory == 'lecture',
                onTap: () => onCategorySelected?.call(
                  selectedCategory == 'lecture' ? null : 'lecture',
                ),
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileScheduleCounterCard(
                count: meetingCount,
                label: 'Meeting',
                isSelected: selectedCategory == 'meeting',
                onTap: () => onCategorySelected?.call(
                  selectedCategory == 'meeting' ? null : 'meeting',
                ),
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileScheduleCounterCard(
                count: externalCount,
                label: 'External',
                isSelected: selectedCategory == 'external',
                onTap: () => onCategorySelected?.call(
                  selectedCategory == 'external' ? null : 'external',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TactileScheduleCounterCard extends StatefulWidget {
  final int count;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TactileScheduleCounterCard({
    required this.count,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_TactileScheduleCounterCard> createState() =>
      _TactileScheduleCounterCardState();
}

class _TactileScheduleCounterCardState
    extends State<_TactileScheduleCounterCard> {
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
              minHeight: ScheduleOverviewSummary.cardHeight,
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
