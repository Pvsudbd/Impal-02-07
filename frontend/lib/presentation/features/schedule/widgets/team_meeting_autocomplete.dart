import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../team/models/team_model.dart';
import '../../team/models/team_repository.dart';

/// Team name input with free typing and a right-corner dropdown arrow
/// that expands an inline fold-down dropdown of joined teams.
class TeamMeetingAutocomplete extends StatefulWidget {
  final bool isTeamMeeting;
  final TextEditingController teamController;
  final ValueChanged<bool> onToggleTeamMeeting;
  final VoidCallback onTeamChanged;

  const TeamMeetingAutocomplete({
    super.key,
    required this.isTeamMeeting,
    required this.teamController,
    required this.onToggleTeamMeeting,
    required this.onTeamChanged,
  });

  @override
  State<TeamMeetingAutocomplete> createState() =>
      _TeamMeetingAutocompleteState();
}

class _TeamMeetingAutocompleteState extends State<TeamMeetingAutocomplete> {
  bool _isDropdownOpen = false;

  void _toggleDropdown() {
    FocusScope.of(context).unfocus();
    setState(() => _isDropdownOpen = !_isDropdownOpen);
  }

  void _selectTeam(String name) {
    widget.teamController.text = name;
    widget.onTeamChanged();
    setState(() => _isDropdownOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    return ValueListenableBuilder<List<TeamModel>>(
      valueListenable: TeamRepository().teamsNotifier,
      builder: (context, notifierTeams, _) {
        final effectiveTeams =
            notifierTeams.isNotEmpty ? notifierTeams : TeamRepository().teams;
        final joinedTeams = effectiveTeams
            .map((t) => t.name.trim())
            .where((n) => n.isNotEmpty)
            .toSet()
            .toList();
        final currentText = widget.teamController.text.trim().toLowerCase();

        return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        InkWell(
          onTap: () => widget.onToggleTeamMeeting(!widget.isTeamMeeting),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: widget.isTeamMeeting,
                    activeColor: AppColors.primary,
                    checkColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    side: const BorderSide(
                      color: AppColors.textMuted,
                      width: 1.5,
                    ),
                    onChanged: (val) =>
                        widget.onToggleTeamMeeting(val ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Team Meeting',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.isTeamMeeting) ...[
          const SizedBox(height: 12),
          const Text(
            'Team Name',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('team_meeting_name_input'),
            controller: widget.teamController,
            onChanged: (_) => widget.onTeamChanged(),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Select or enter team name...',
              hintStyle:
                  const TextStyle(color: AppColors.textMuted, fontSize: 13),
              filled: true,
              fillColor: AppColors.bgCard,
              suffixIcon: IconButton(
                key: const ValueKey('team_meeting_dropdown_btn'),
                tooltip: 'Select team',
                icon: AnimatedRotation(
                  turns: _isDropdownOpen ? 0.5 : 0.0,
                  duration: disableMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textMuted,
                  ),
                ),
                onPressed: _toggleDropdown,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: _isDropdownOpen
                      ? AppColors.primary
                      : AppColors.borderSubtle,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: disableMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _isDropdownOpen
                ? Container(
                    key: const ValueKey('team_meeting_dropdown_panel'),
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF242832),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.borderSubtle,
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: joinedTeams.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Text(
                              'No joined teams yet. You can type a team name manually.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: context.rFont(12.5, min: 11, max: 14),
                                fontFamily: 'Inter',
                              ),
                            ),
                          )
                        : ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 210),
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              itemCount: joinedTeams.length,
                              separatorBuilder: (_, __) => Divider(
                                height: 1,
                                color: Colors.white.withValues(alpha: 0.06),
                              ),
                              itemBuilder: (context, index) {
                                final name = joinedTeams[index];
                                final isSelected =
                                    name.toLowerCase() == currentText;
                                return _TeamDropdownOptionTile(
                                  name: name,
                                  isSelected: isSelected,
                                  onTap: () => _selectTeam(name),
                                );
                              },
                            ),
                          ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ],
    );
      },
    );
  }
}

class _TeamDropdownOptionTile extends StatelessWidget {
  final String name;
  final bool isSelected;
  final VoidCallback onTap;

  const _TeamDropdownOptionTile({
    required this.name,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(
                Icons.groups_rounded,
                size: 18,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(13.5, min: 12, max: 15),
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
