import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Standard collapsible section for optional form fields (`Additional Details`).
/// Follows `form_design_rules.md`: 48dp min tap target, 220ms AnimatedCrossFade,
/// and reduced-motion support.
class FormAdditionalDetailsSection extends StatelessWidget {
  final bool isExpanded;
  final VoidCallback onToggle;
  final List<String> summaryParts;
  final Widget child;
  final Key? toggleKey;
  final double titleFontSize;
  final double subtitleFontSize;

  const FormAdditionalDetailsSection({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    this.summaryParts = const [],
    required this.child,
    this.toggleKey,
    this.titleFontSize = 13,
    this.subtitleFontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    final disableMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final subtitle =
        summaryParts.isEmpty ? 'Optional' : summaryParts.join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: toggleKey,
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: isExpanded || summaryParts.isNotEmpty
                          ? AppColors.primaryAccent
                          : AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'Additional Details',
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontSize: titleFontSize,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: summaryParts.isNotEmpty
                                    ? AppColors.primaryAccent
                                    : AppColors.textMuted,
                                fontSize: subtitleFontSize,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: isExpanded
                            ? AppColors.primaryAccent
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: disableMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          crossFadeState: isExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: child,
          secondChild: const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }
}
