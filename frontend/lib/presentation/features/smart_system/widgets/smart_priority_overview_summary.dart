import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_schedule_card.dart';
import '../../../common_widgets/impal_section_header.dart';
import '../../task/widgets/task_filter_bar.dart';

/// Section showing AI Smart Priority summary counters ('High', 'Medium', 'Courses')
/// and the compact Mamdani Engine On/Off toggle pill at the far right of the
/// first subtitle, matching [TaskTimelineSummary] height and rhythm.
class SmartPriorityOverviewSummary extends StatelessWidget {
  static const double filterBarSpacing = 8.0;
  static const double cardHeight =
      ImpalScheduleCard.standardHorizontalCardHeight -
          TaskFilterBar.standardHeight -
          filterBarSpacing;

  final bool isEngineActive;
  final VoidCallback onToggleEngine;
  final int highCount;
  final int mediumCount;
  final int courseCount;
  final bool isHighSelected;
  final bool isMediumSelected;
  final bool isCoursesSelected;
  final VoidCallback onHighTap;
  final VoidCallback onMediumTap;
  final VoidCallback onCoursesTap;

  const SmartPriorityOverviewSummary({
    super.key,
    required this.isEngineActive,
    required this.onToggleEngine,
    required this.highCount,
    required this.mediumCount,
    required this.courseCount,
    required this.isHighSelected,
    required this.isMediumSelected,
    required this.isCoursesSelected,
    required this.onHighTap,
    required this.onMediumTap,
    required this.onCoursesTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ImpalSectionHeader(
          title: 'Priority Overview',
          trailing: _MamdaniTogglePill(
            isActive: isEngineActive,
            onTap: onToggleEngine,
          ),
        ),
        SizedBox(height: context.rSpacing(10)),
        Row(
          children: [
            Expanded(
              child: _TactileSmartCounterCard(
                count: highCount,
                label: 'High',
                isSelected: isHighSelected,
                onTap: onHighTap,
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileSmartCounterCard(
                count: mediumCount,
                label: 'Medium',
                isSelected: isMediumSelected,
                onTap: onMediumTap,
              ),
            ),
            SizedBox(width: context.rSpacing(10)),
            Expanded(
              child: _TactileSmartCounterCard(
                count: courseCount,
                label: 'Courses',
                isSelected: isCoursesSelected,
                onTap: onCoursesTap,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MamdaniTogglePill extends StatelessWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _MamdaniTogglePill({
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isActive ? const Color(0xFF10B981) : AppColors.textMuted;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('smart_mamdani_toggle_pill'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 120,
          padding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(10),
            vertical: context.rSpacing(5),
          ),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFF10B981).withValues(alpha: 0.16)
                : AppColors.bgCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? const Color(0xFF10B981).withValues(alpha: 0.6)
                  : AppColors.borderSubtle,
              width: 1,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: context.rSpacing(6)),
                Text(
                  isActive ? 'Mamdani On' : 'Mamdani Off',
                  style: TextStyle(
                    color: isActive ? Colors.white : AppColors.textMuted,
                    fontSize: context.rFont(11, min: 10, max: 12.5),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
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

class _TactileSmartCounterCard extends StatefulWidget {
  final int count;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TactileSmartCounterCard({
    required this.count,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_TactileSmartCounterCard> createState() =>
      _TactileSmartCounterCardState();
}

class _TactileSmartCounterCardState extends State<_TactileSmartCounterCard> {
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
              minHeight: SmartPriorityOverviewSummary.cardHeight,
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
