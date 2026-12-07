import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../notifikasi/widgets/notification_bell_button.dart';
import '../../profile/profile_page.dart';
import '../models/team_member_model.dart';

/// Top header and team info bar for the team dashboard screen.
class TeamDashboardHeader extends StatelessWidget {
  final String userName;
  final String teamName;
  final String teamCode;
  final List<Color> memberColors;
  final List<TeamMemberModel> members;
  final bool showBackButton;
  final VoidCallback? onBack;
  final VoidCallback? onMembersTap;
  final VoidCallback? onGroupTap;

  const TeamDashboardHeader({
    super.key,
    required this.userName,
    required this.teamName,
    required this.teamCode,
    required this.memberColors,
    this.members = const [],
    this.showBackButton = true,
    this.onBack,
    this.onMembersTap,
    this.onGroupTap,
  });

  String _getUserInitials(String name) {
    if (name.trim().isEmpty) return 'JS';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = _getUserInitials(userName);
    const double avatarSize = 22;
    const double avatarStep = 16;
    const int maxVisibleAvatars = 5;
    final totalMembers = members.isNotEmpty ? members.length : memberColors.length;
    final visibleCount = totalMembers > maxVisibleAvatars
        ? maxVisibleAvatars
        : totalMembers;
    final extraCount = totalMembers - visibleCount;
    final avatarsWidth = visibleCount == 0
        ? 0.0
        : avatarSize + (visibleCount - 1) * avatarStep;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showBackButton) ...[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderSubtle, width: 1),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      key: const ValueKey('team_dashboard_header_group_btn'),
                      onTap: onGroupTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              teamName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: context.rFont(22, min: 18, max: 26),
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (onGroupTap != null) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppColors.textMuted,
                              size: context.rIcon(20),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: context.rSpacing(3)),
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        // Invisible subtitle sizer matching HomeHeader's exact line height
                        SizedBox(
                          width: double.infinity,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: 0,
                              child: Text(
                                'Team',
                                style: TextStyle(
                                  color: AppColors.primaryAccent,
                                  fontSize: context.rFont(12.5, min: 11, max: 14),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.15,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (visibleCount > 0)
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: OverflowBox(
                                minHeight: avatarSize,
                                maxHeight: avatarSize,
                                alignment: Alignment.centerLeft,
                                child: GestureDetector(
                                  onTap: onMembersTap,
                                  behavior: HitTestBehavior.opaque,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: avatarsWidth,
                                        height: avatarSize,
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            for (int i = 0; i < visibleCount; i++)
                                              Positioned(
                                                left: i * avatarStep,
                                                child: _buildAvatarCircle(
                                                  i < members.length
                                                      ? members[i].avatarColor
                                                      : memberColors[i],
                                                  initials: i < members.length
                                                      ? members[i].initials
                                                      : null,
                                                  size: avatarSize,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (extraCount > 0) ...[
                                        const SizedBox(width: 4),
                                        Text(
                                          '+$extraCount',
                                          style: const TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 11,
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.w700,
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
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const NotificationBellButton(),
        const SizedBox(width: 10),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProfilePage(userName: userName),
                ),
              );
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderSubtle, width: 1),
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13.5,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarCircle(
    Color bgColor, {
    String? initials,
    double size = 22,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.bgPrimary,
          width: 1.5,
        ),
      ),
      child: Center(
        child: initials != null && initials.isNotEmpty
            ? Text(
                initials,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.38,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              )
            : Icon(
                Icons.person,
                size: size * 0.60,
                color: Colors.white.withValues(alpha: 0.95),
              ),
      ),
    );
  }
}
