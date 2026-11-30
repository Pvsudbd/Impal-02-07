import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/responsive_context.dart';
import '../features/dashboard/home_page.dart';
import '../features/schedule/schedule_form_page.dart';
import '../features/smart_system/models/smart_priority_repository.dart';
import '../features/smart_system/widgets/course_rubric_modals.dart';
import '../features/task/create_task.dart';
import '../features/team/pop_up_create_meeting.dart';

/// Floating Capsule Dock (rounded all corners, 5 icon-only items including
/// AI Smart Priority) paired with a standalone orange `+` Quick-Create circle.
///
/// - Tab indices: `0: Home`, `1: Task`, `2: Team`, `3: Schedule`, `4: AI Smart Priority`.
/// - When tapping AI Smart Priority (`4`), calls [onSmartPriorityTap] if supplied;
///   otherwise navigates via [HomePage(initialTab: 5)] so the bottom navigation bar
///   remains visible and active on the AI Smart Priority slot.
class ImpalBottomNavBar extends StatelessWidget {
  final int currentTab;
  final ValueChanged<int> onTabSelected;
  final VoidCallback? onSmartPriorityTap;
  final VoidCallback? onAddTap;
  final String userName;
  final Color barColor;
  final Color pocketColor;

  const ImpalBottomNavBar({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
    this.onSmartPriorityTap,
    this.onAddTap,
    this.userName = 'Jarvis',
    this.barColor = AppColors.bgCard,
    this.pocketColor = AppColors.bgPrimary,
  });

  static const int _navTabCount = 4;
  static const int _totalDockSlots = 5;

  void _openSmartPriority(BuildContext context) {
    if (onSmartPriorityTap != null) {
      onSmartPriorityTap!();
      return;
    }
    if (currentTab == 4) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomePage(
          userName: userName,
          initialTab: 5,
        ),
      ),
      (route) => false,
    );
  }

  String get _userInitials {
    final trimmed = userName.trim();
    if (trimmed.isEmpty) return 'JS';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.length >= 2
        ? trimmed.substring(0, 2).toUpperCase()
        : trimmed.toUpperCase();
  }

  String _getPlusTooltip(int safeTab) {
    switch (safeTab) {
      case 1:
        return 'Add Task';
      case 3:
        return 'Add Schedule';
      case 4:
        return 'Add Course';
      default:
        return 'Quick Create';
    }
  }

  void _handleAddTap(BuildContext context, int safeTab) {
    if (onAddTap != null) {
      onAddTap!();
      return;
    }
    switch (safeTab) {
      case 1:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CreateTaskPage(userInitials: _userInitials),
          ),
        );
        return;
      case 3:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const ScheduleFormPage(),
          ),
        );
        return;
      case 4:
        CourseEditorDialog.show(context);
        return;
      default:
        _showQuickCreateSheet(context);
    }
  }

  void _showQuickCreateSheet(BuildContext rootContext) {
    showModalBottomSheet<void>(
      context: rootContext,
      backgroundColor: AppColors.bgPrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Quick Create',
                  style: TextStyle(
                    color: AppColors.textWhite,
                    fontSize: rootContext.rFont(17, min: 15, max: 19),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _QuickCreateTile(
                  tileKey: const ValueKey('quick_create_task_tile'),
                  icon: Icons.add_task_rounded,
                  accentColor: AppColors.primary,
                  title: 'New Task',
                  subtitle: 'Create a college or personal deadline',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    Navigator.of(rootContext).push(
                      MaterialPageRoute(
                        builder: (_) => const CreateTaskPage(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _QuickCreateTile(
                  tileKey: const ValueKey('quick_create_schedule_tile'),
                  icon: Icons.event_available_rounded,
                  accentColor: const Color(0xFF5B93FF),
                  title: 'New Schedule',
                  subtitle: 'Add class, meeting, or reminder slot',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    Navigator.of(rootContext).push(
                      MaterialPageRoute(
                        builder: (_) => const ScheduleFormPage(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                _QuickCreateTile(
                  tileKey: const ValueKey('quick_create_meeting_tile'),
                  icon: Icons.groups_rounded,
                  accentColor: const Color(0xFF10B981),
                  title: 'New Team Meeting',
                  subtitle: 'Schedule collaboration session with team',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    PopUpCreateMeeting.show(rootContext);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final bool isCompact = context.screenWidth <= 360.0;
    final double dockHeight = isCompact ? 54.0 : 58.0;
    final double iconRowHeight = dockHeight - 10.0;
    final double gap = isCompact ? 10.0 : 12.0;
    final double horizontalMargin = isCompact ? 14.0 : 18.0;
    final double bottomMargin = bottomPadding > 0 ? bottomPadding + 8.0 : 14.0;
    final int safeTab = currentTab.clamp(0, _totalDockSlots - 1);

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalMargin,
          4.0,
          horizontalMargin,
          bottomMargin,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _DockedBottomNavCard(
                currentTab: safeTab,
                dockHeight: dockHeight,
                iconRowHeight: iconRowHeight,
                barColor: barColor,
                disableMotion: disableMotion,
                onTabSelected: onTabSelected,
                onSmartPriorityTap: () => _openSmartPriority(context),
              ),
            ),
            SizedBox(width: gap),
            _PlusActionCircleButton(
              size: dockHeight,
              tooltip: _getPlusTooltip(safeTab),
              onTap: () => _handleAddTap(context, safeTab),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _getActiveIcon(int index) {
    switch (index) {
      case 0:
        return Icons.home_rounded;
      case 1:
        return Icons.checklist_rounded;
      case 2:
        return Icons.groups_rounded;
      case 3:
      default:
        return Icons.calendar_month_rounded;
    }
  }

  static IconData _getInactiveIcon(int index) {
    switch (index) {
      case 0:
        return Icons.home_outlined;
      case 1:
        return Icons.checklist_rounded;
      case 2:
        return Icons.groups_outlined;
      case 3:
      default:
        return Icons.calendar_month_outlined;
    }
  }

  static String _getTabSemanticsLabel(int index) {
    switch (index) {
      case 0:
        return 'Home';
      case 1:
        return 'Task';
      case 2:
        return 'Team';
      case 3:
      default:
        return 'Schedule';
    }
  }
}

class _DockedBottomNavCard extends StatelessWidget {
  final int currentTab;
  final double dockHeight;
  final double iconRowHeight;
  final Color barColor;
  final bool disableMotion;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onSmartPriorityTap;

  const _DockedBottomNavCard({
    required this.currentTab,
    required this.dockHeight,
    required this.iconRowHeight,
    required this.barColor,
    required this.disableMotion,
    required this.onTabSelected,
    required this.onSmartPriorityTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: dockHeight,
      padding: const EdgeInsets.all(5.0),
      decoration: BoxDecoration(
        color: barColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.borderSubtle,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SizedBox(
        height: iconRowHeight,
        child: LayoutBuilder(
                builder: (context, constraints) {
                  final double slotWidth =
                      constraints.maxWidth / ImpalBottomNavBar._totalDockSlots;

                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: currentTab.toDouble()),
                    duration: disableMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    builder: (context, animValue, _) {
                      final double activeLeft = animValue * slotWidth;

                      return Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Positioned(
                            left: activeLeft,
                            top: 0,
                            bottom: 0,
                            width: slotWidth,
                            child: Container(
                              key: const ValueKey('impal_nav_floating_button'),
                              height: iconRowHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.primaryGradientStart,
                                    AppColors.primary,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppColors.primary.withValues(alpha: 0.35),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (int index = 0;
                                  index < ImpalBottomNavBar._navTabCount;
                                  index++)
                                Expanded(
                                  child: Semantics(
                                    button: true,
                                    selected: index == currentTab,
                                    label: ImpalBottomNavBar._getTabSemanticsLabel(
                                      index,
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        key: ValueKey('impal_nav_tab_$index'),
                                        onTap: () => onTabSelected(index),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        splashColor: Colors.transparent,
                                        highlightColor: Colors.transparent,
                                        child: SizedBox(
                                          height: iconRowHeight,
                                          child: Center(
                                            child: Icon(
                                              index == currentTab
                                                  ? ImpalBottomNavBar
                                                      ._getActiveIcon(index)
                                                  : ImpalBottomNavBar
                                                      ._getInactiveIcon(index),
                                              color: Color.lerp(
                                                AppColors.textMuted,
                                                Colors.white,
                                                (1.0 - (animValue - index).abs())
                                                    .clamp(0.0, 1.0),
                                              ),
                                              size: index == currentTab
                                                  ? 23
                                                  : 21,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              // 5th slot inside the left dock: AI Smart Priority
                              Expanded(
                                child: ListenableBuilder(
                                  listenable: SmartPriorityRepository.instance,
                                  builder: (context, _) {
                                    final isEngineActive =
                                        SmartPriorityRepository
                                            .instance.isEngineActive;
                                    final bool isSelected = currentTab == 4;
                                    final double closeness =
                                        (1.0 - (animValue - 4).abs())
                                            .clamp(0.0, 1.0);
                                    final Color baseIconColor = isEngineActive
                                        ? AppColors.textBody
                                        : AppColors.textMuted;
                                    final Color iconColor = Color.lerp(
                                      baseIconColor,
                                      Colors.white,
                                      closeness,
                                    )!;
                                    final Color dotBorderColor = Color.lerp(
                                      barColor,
                                      AppColors.primary,
                                      closeness,
                                    )!;
                                    return Semantics(
                                      button: true,
                                      selected: isSelected,
                                      label: 'AI Smart Priority',
                                      child: Tooltip(
                                        message: isEngineActive
                                            ? 'AI Smart Priority (Mamdani Active)'
                                            : 'AI Smart Priority',
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            key: const ValueKey(
                                              'impal_nav_smart_priority_button',
                                            ),
                                            onTap: onSmartPriorityTap,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            splashColor: Colors.transparent,
                                            highlightColor: Colors.transparent,
                                            child: SizedBox(
                                              height: iconRowHeight,
                                              child: Center(
                                                child: Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    Icon(
                                                      (isEngineActive ||
                                                              isSelected)
                                                          ? Icons
                                                              .psychology_rounded
                                                          : Icons
                                                              .psychology_outlined,
                                                      color: iconColor,
                                                      size: isSelected ? 24 : 23,
                                                    ),
                                                    Positioned(
                                                      right: -2,
                                                      top: -1,
                                                      child: Container(
                                                        width: 8,
                                                        height: 8,
                                                        decoration:
                                                            BoxDecoration(
                                                          color: isEngineActive
                                                              ? const Color(
                                                                  0xFF10B981,
                                                                )
                                                              : const Color(
                                                                  0xFF64748B,
                                                                ),
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color:
                                                                dotBorderColor,
                                                            width: 1.5,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}

class _PlusActionCircleButton extends StatelessWidget {
  final double size;
  final String tooltip;
  final VoidCallback onTap;

  const _PlusActionCircleButton({
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('impal_nav_add_button'),
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryGradientStart,
                    AppColors.primary,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.42),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickCreateTile extends StatelessWidget {
  final Key tileKey;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickCreateTile({
    required this.tileKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderSubtle, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: accentColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: AppColors.textMuted,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
