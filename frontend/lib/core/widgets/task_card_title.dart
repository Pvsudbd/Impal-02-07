import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Shared task card title widget used on both Home and Task pages.
///
/// For team tasks, displays `<title> - <teamName>` inline so the assigned team
/// is readable next to the title without taking an extra subtitle line.
class TaskCardTitle extends StatelessWidget {
  final String title;
  final String? teamName;
  final bool isTeamTask;
  final bool isCompleted;

  const TaskCardTitle({
    super.key,
    required this.title,
    this.teamName,
    this.isTeamTask = false,
    this.isCompleted = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = isCompleted ? const Color(0xFF7E8696) : Colors.white;
    final cleanTeam = teamName?.trim() ?? '';
    final showInlineTeam = isTeamTask &&
        cleanTeam.isNotEmpty &&
        !title.trim().toLowerCase().endsWith(' - ${cleanTeam.toLowerCase()}');

    final baseStyle = TextStyle(
      color: titleColor,
      decoration: isCompleted ? TextDecoration.lineThrough : null,
      decorationColor: const Color(0xFF7E8696),
      fontSize: 15,
      fontFamily: 'Inter',
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    );

    if (!showInlineTeam) {
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTeamWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth * 0.45
            : 110.0;
        return Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: baseStyle,
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxTeamWidth),
                child: Text(
                  ' - $cleanTeam',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: baseStyle.copyWith(
                    color: isCompleted
                        ? const Color(0xFF7E8696)
                        : AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
