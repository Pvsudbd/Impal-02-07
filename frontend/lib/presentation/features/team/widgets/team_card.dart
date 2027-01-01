import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../models/team_member_model.dart';
import '../models/team_model.dart';
import '../models/team_repository.dart';

/// Card component representing a single team/kelompok in the list.
class TeamCard extends StatelessWidget {
  final TeamModel team;
  final VoidCallback onTap;

  const TeamCard({
    super.key,
    required this.team,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                team.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                team.membersLabel,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              _buildAvatarStack(team),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarStack(TeamModel team) {
    const double size = 24.0;
    const double overlap = 16.0;
    final repo = TeamRepository();
    final cachedMembers = repo.getCachedMembers(repo.lookupKeyForTeam(team));
    final hasCachedMembers = cachedMembers.isNotEmpty;
    final totalCount =
        hasCachedMembers ? cachedMembers.length : team.memberColors.length;
    final visibleCount = totalCount > 5 ? 5 : totalCount;
    final extraCount = totalCount - visibleCount;

    if (visibleCount == 0) return const SizedBox.shrink();

    return SizedBox(
      height: size,
      width: size +
          (visibleCount - 1 + (extraCount > 0 ? 1 : 0)) * overlap,
      child: Stack(
        children: [
          for (int i = 0; i < visibleCount; i++)
            Positioned(
              left: i * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: hasCachedMembers
                      ? (i < TeamMemberModel.distinctPalette.length
                          ? cachedMembers[i].avatarColor
                          : TeamMemberModel.distinctColorFor(
                              cachedMembers[i].name,
                              index: i,
                            ))
                      : team.memberColors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.bgCard, width: 2),
                ),
                alignment: Alignment.center,
                child: hasCachedMembers
                    ? Text(
                        cachedMembers[i].initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                        ),
                      )
                    : const Icon(
                        Icons.person_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
              ),
            ),
          if (extraCount > 0)
            Positioned(
              left: visibleCount * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: const Color(0xFF434A59),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.bgCard, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

