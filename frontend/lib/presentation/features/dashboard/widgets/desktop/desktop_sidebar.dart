import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../notifikasi/models/notification_repository.dart';
import '../../../notifikasi/notifikasi_page.dart';
import '../../../notifikasi/widgets/desktop_notification_popover.dart';

/// Destination identifiers for the desktop left navigation rail.
enum DesktopNavDestination {
  dashboard,
  schedule,
  tasks,
  teamMembers,
  smartPriority,
}

/// Collapsible left navigation sidebar matching FigCraft
/// `Desktop - Homepage Dashboard` (260dp) and `Desktop - Minimized Sidebar` (80dp).
class DesktopSidebar extends StatefulWidget {
  final DesktopNavDestination? activeDestination;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;
  final ValueChanged<DesktopNavDestination> onDestinationSelected;
  final String userName;
  final int scheduleCount;
  final int pendingTaskCount;
  final int teamCount;
  final VoidCallback onProfileTap;
  final VoidCallback onLogoutTap;

  const DesktopSidebar({
    super.key,
    this.activeDestination,
    required this.isCollapsed,
    required this.onToggleCollapse,
    required this.onDestinationSelected,
    required this.userName,
    this.scheduleCount = 1,
    this.pendingTaskCount = 10,
    this.teamCount = 4,
    required this.onProfileTap,
    required this.onLogoutTap,
  });

  @override
  State<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<DesktopSidebar> {
  bool _isHandleHovered = false;

  String get _initials {
    final trimmed = widget.userName.trim();
    if (trimmed.length >= 2) {
      return trimmed.substring(0, 2).toUpperCase();
    }
    return trimmed.isNotEmpty ? trimmed.toUpperCase() : 'JS';
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = context.animationsDisabled;
    final double targetWidth = widget.isCollapsed ? 80.0 : 240.0;

    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: disableMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: targetWidth,
          decoration: const BoxDecoration(
            color: AppColors.bgPrimary,
            border: Border(
              right: BorderSide(color: AppColors.borderSubtle, width: 1),
            ),
          ),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 240.0,
              maxWidth: 240.0,
              child: SizedBox(
                width: 240.0,
                child: SafeArea(
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 19,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildProfileSquareButton(context),
                        const SizedBox(height: 20),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _NavItem(
                                  icon: widget.activeDestination ==
                                          DesktopNavDestination.dashboard
                                      ? Icons.home_rounded
                                      : Icons.home_outlined,
                                  label: 'Home',
                                  isActive: widget.activeDestination ==
                                      DesktopNavDestination.dashboard,
                                  isCollapsed: widget.isCollapsed,
                                  onTap: () => widget.onDestinationSelected(
                                    DesktopNavDestination.dashboard,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _NavItem(
                                  icon: Icons.checklist_rounded,
                                  label: 'Tasks',
                                  badgeText: '${widget.pendingTaskCount}',
                                  badgeBg: AppColors.skyBadge,
                                  badgeTextColor: AppColors.skyBadgeText,
                                  isActive: widget.activeDestination ==
                                      DesktopNavDestination.tasks,
                                  isCollapsed: widget.isCollapsed,
                                  onTap: () => widget.onDestinationSelected(
                                    DesktopNavDestination.tasks,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _NavItem(
                                  icon: widget.activeDestination ==
                                          DesktopNavDestination.teamMembers
                                      ? Icons.groups_rounded
                                      : Icons.groups_outlined,
                                  label: 'Team Members',
                                  badgeText: '${widget.teamCount}',
                                  badgeBg: AppColors.primary,
                                  badgeTextColor: Colors.white,
                                  isActive: widget.activeDestination ==
                                      DesktopNavDestination.teamMembers,
                                  isCollapsed: widget.isCollapsed,
                                  onTap: () => widget.onDestinationSelected(
                                    DesktopNavDestination.teamMembers,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _NavItem(
                                  icon: widget.activeDestination ==
                                          DesktopNavDestination.schedule
                                      ? Icons.calendar_month_rounded
                                      : Icons.calendar_month_outlined,
                                  label: 'Schedule',
                                  badgeText: '${widget.scheduleCount}',
                                  badgeBg: AppColors.primary,
                                  badgeTextColor: Colors.white,
                                  isActive: widget.activeDestination ==
                                      DesktopNavDestination.schedule,
                                  isCollapsed: widget.isCollapsed,
                                  onTap: () => widget.onDestinationSelected(
                                    DesktopNavDestination.schedule,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _NavItem(
                                  key: const ValueKey(
                                    'desktop_nav_smart_priority',
                                  ),
                                  icon: widget.activeDestination ==
                                          DesktopNavDestination.smartPriority
                                      ? Icons.psychology_rounded
                                      : Icons.psychology_outlined,
                                  label: 'Smart Priority',
                                  isActive: widget.activeDestination ==
                                      DesktopNavDestination.smartPriority,
                                  isCollapsed: widget.isCollapsed,
                                  onTap: () => widget.onDestinationSelected(
                                    DesktopNavDestination.smartPriority,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildNotificationFooter(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

          // Slim edge tab flush on the right border next to Profile
          Positioned(
            right: 0,
            top: 20,
            height: 42,
            child: Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _isHandleHovered = true),
                onExit: (_) => setState(() => _isHandleHovered = false),
                child: Tooltip(
                  message: widget.isCollapsed
                      ? 'Expand sidebar'
                      : 'Collapse sidebar',
                  child: GestureDetector(
                    key: const ValueKey('desktop_sidebar_collapse_btn'),
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onToggleCollapse,
                    child: AnimatedContainer(
                      duration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 140),
                      width: 12,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _isHandleHovered
                            ? AppColors.bgCard
                            : AppColors.bgPrimary,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(8),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: _isHandleHovered
                                ? AppColors.primaryAccent
                                : AppColors.borderSubtle,
                          ),
                          left: BorderSide(
                            color: _isHandleHovered
                                ? AppColors.primaryAccent
                                : AppColors.borderSubtle,
                          ),
                          bottom: BorderSide(
                            color: _isHandleHovered
                                ? AppColors.primaryAccent
                                : AppColors.borderSubtle,
                          ),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.isCollapsed
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                        size: 12,
                        color: _isHandleHovered
                            ? AppColors.primaryAccent
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSquareButton(BuildContext context) {
    final disableMotion = context.animationsDisabled;
    final squareAvatar = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: context.rFont(14, min: 13, max: 16),
          fontFamily: 'Inter',
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );

    final avatarButton = Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('desktop_sidebar_profile_btn'),
        onTap: widget.onProfileTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: squareAvatar,
      ),
    );

    final row = Row(
      children: [
        avatarButton,
        const SizedBox(width: 12),
        Expanded(
          child: IgnorePointer(
            ignoring: widget.isCollapsed,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onProfileTap,
              child: AnimatedOpacity(
                opacity: widget.isCollapsed ? 0.0 : 1.0,
                duration: disableMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hi ${widget.userName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.pendingTaskCount} tasks pending',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 11,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    if (!widget.isCollapsed) return row;
    return Tooltip(
      message:
          'Hi ${widget.userName} (${widget.pendingTaskCount} tasks pending)',
      child: row,
    );
  }

  Widget _buildNotificationFooter(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationRepository.instance,
      builder: (btnContext, _) {
        final unreadCount = NotificationRepository.instance.unreadCount;
        return _NavItem(
          key: const ValueKey('desktop_sidebar_notifications_btn'),
          icon: Icons.notifications_none_rounded,
          label: 'Notifications',
          badgeText: unreadCount > 0
              ? (unreadCount > 99 ? '99+' : '$unreadCount')
              : null,
          badgeBg: AppColors.primary,
          badgeTextColor: Colors.white,
          isActive: false,
          isCollapsed: widget.isCollapsed,
          onTap: () {
            final box = btnContext.findRenderObject() as RenderBox?;
            final overlay =
                Overlay.of(btnContext).context.findRenderObject() as RenderBox?;
            if (box != null && overlay != null) {
              final topLeft =
                  box.localToGlobal(Offset.zero, ancestor: overlay);
              DesktopNotificationPopover.show(
                btnContext,
                anchorRect: topLeft & box.size,
              );
              return;
            }
            Navigator.of(btnContext).push(
              MaterialPageRoute(
                builder: (_) => const NotifikasiPage(),
              ),
            );
          },
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badgeText;
  final Color? badgeBg;
  final Color? badgeTextColor;
  final bool isActive;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _NavItem({
    super.key,
    required this.icon,
    required this.label,
    this.badgeText,
    this.badgeBg,
    this.badgeTextColor,
    required this.isActive,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fgColor = isActive ? AppColors.primary : AppColors.textMuted;
    final disableMotion = context.animationsDisabled;

    final content = SizedBox(
      height: 44,
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              hoverColor: AppColors.bgCard.withValues(alpha: 0.55),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(
                  child: Icon(icon, size: 22, color: fgColor),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: IgnorePointer(
              ignoring: isCollapsed,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: AnimatedOpacity(
                  opacity: isCollapsed ? 0.0 : 1.0,
                  duration: disableMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fgColor,
                            fontSize: context.rFont(13, min: 12, max: 14.5),
                            fontFamily: 'Inter',
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg ?? AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText!,
                            style: TextStyle(
                              color: badgeTextColor ?? Colors.white,
                              fontSize: 11,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return isCollapsed ? Tooltip(message: label, child: content) : content;
  }
}

