import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../detail_card_smart_priority.dart';
import '../models/smart_priority_model.dart';

class SmartPriorityTaskCard extends StatelessWidget {
  final SmartPriorityModel item;
  final VoidCallback onTap;
  final bool isExpanded;
  final bool showExpandChevron;
  final bool isLast;

  const SmartPriorityTaskCard({
    super.key,
    required this.item,
    required this.onTap,
    this.isExpanded = false,
    this.showExpandChevron = true,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableMotion ? Duration.zero : const Duration(milliseconds: 240);

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: isExpanded
            ? Border.all(
                color: item.levelColor.withValues(alpha: 0.55),
                width: 1.2,
              )
            : Border.all(
                color: Colors.white.withValues(alpha: 0.04),
                width: 1,
              ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: item.levelColor.withValues(alpha: 0.1),
          highlightColor: item.levelColor.withValues(alpha: 0.05),
          child: Padding(
            padding: EdgeInsets.all(context.rSpacing(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Single Top Row: #Rank + Task Title | Score % + Priority Pill + Chevron
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '#${item.rank}',
                      style: TextStyle(
                        color: item.levelColor,
                        fontSize: context.rFont(13.5, min: 12, max: 15),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    SizedBox(width: context.rSpacing(8)),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.rFont(14.5, min: 13, max: 16),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                    ),
                    SizedBox(width: context.rSpacing(8)),
                    Text(
                      '${item.score.toStringAsFixed(0)}%',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(14.5, min: 13, max: 16),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    SizedBox(width: context.rSpacing(6)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: item.levelColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.levelLabel,
                        style: TextStyle(
                          color: item.levelTextColor,
                          fontSize: context.rFont(9.5, min: 8.5, max: 11),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (showExpandChevron) ...[
                      SizedBox(width: context.rSpacing(4)),
                      AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0.0,
                        duration: animDuration,
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: context.rIcon(18),
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),

                SizedBox(height: context.rSpacing(10)),

                // Sub-box: Parameters (Time Left & Course Weight)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rSpacing(12),
                    vertical: context.rSpacing(9),
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B303D),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Time Left (Deadline)',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize:
                                    context.rFont(10.5, min: 9.5, max: 12),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: context.rSpacing(2)),
                            Text(
                              item.timeLeftText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFE2E8F0),
                                fontSize: context.rFont(12, min: 10.5, max: 13.5),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 26,
                        color: Colors.white.withValues(alpha: 0.07),
                      ),
                      SizedBox(width: context.rSpacing(12)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Course Weight',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize:
                                    context.rFont(10.5, min: 9.5, max: 12),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: context.rSpacing(2)),
                            Text(
                              item.courseWeightText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFE2E8F0),
                                fontSize: context.rFont(12, min: 10.5, max: 13.5),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Inline Expandable XAI Accordion (One-at-a-Time)
                AnimatedSize(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: isExpanded
                      ? Column(
                          key: ValueKey('smart_priority_expanded_${item.id}'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(height: context.rSpacing(12)),
                            Divider(
                              color: Colors.white.withValues(alpha: 0.08),
                              height: 1,
                            ),
                            SizedBox(height: context.rSpacing(12)),
                            SmartPriorityExplainabilityDetails(item: item),
                          ],
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
