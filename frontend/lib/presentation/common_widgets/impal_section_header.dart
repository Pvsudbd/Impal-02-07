import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_context.dart';

/// Shared section header row for top-level mobile tab sections
/// (`Today's schedule`, `Timeline`, `Team's Schedule`).
/// Enforces identical font scaling, line height, and row height (min 36dp)
/// so headings stay pixel-aligned across tabs.
class ImpalSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const ImpalSectionHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textWhite,
                fontSize: context.rFont(18, min: 16, max: 20),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                height: 1.25,
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
