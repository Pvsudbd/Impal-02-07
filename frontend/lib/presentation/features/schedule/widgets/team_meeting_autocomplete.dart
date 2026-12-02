import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_motion_bottom_sheet.dart';
import '../../team/models/team_repository.dart';

/// Team name input with free typing and a right-corner dropdown arrow
/// that opens a bottom-sheet picker of joined teams.
class TeamMeetingAutocomplete extends StatelessWidget {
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

  Future<void> _openTeamDropdown(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final joinedTeams = TeamRepository().joinedTeamNames;
    final currentText = teamController.text.trim().toLowerCase();

    final selected = await showImpalModalBottomSheet<String>(
      context: context,
      initialChildSize: 0.48,
      maxChildSize: 0.72,
      snapSizes: const [0.48, 0.72],
      builder: (sheetContext, scrollController) => SingleChildScrollView(
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(
          sheetContext.rSpacing(20),
          sheetContext.rSpacing(8),
          sheetContext.rSpacing(20),
          sheetContext.rSpacing(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Team',
              style: TextStyle(
                color: AppColors.textWhite,
                fontSize: sheetContext.rFont(18, min: 16, max: 20),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: sheetContext.rSpacing(14)),
            if (joinedTeams.isEmpty)
              Padding(
                padding:
                    EdgeInsets.symmetric(vertical: sheetContext.rSpacing(24)),
                child: Center(
                  child: Text(
                    'No joined teams yet. You can type a team name manually.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: sheetContext.rFont(13, min: 11.5, max: 14.5),
                      fontFamily: 'Inter',
                    ),
                  ),
                ),
              )
            else
              for (int i = 0; i < joinedTeams.length; i++) ...[
                if (i > 0) SizedBox(height: sheetContext.rSpacing(8)),
                _TeamDropdownOptionTile(
                  name: joinedTeams[i],
                  isSelected: joinedTeams[i].toLowerCase() == currentText,
                  onTap: () => Navigator.of(sheetContext).pop(joinedTeams[i]),
                ),
              ],
          ],
        ),
      ),
    );

    if (selected != null) {
      teamController.text = selected;
      onTeamChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        InkWell(
          onTap: () => onToggleTeamMeeting(!isTeamMeeting),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: isTeamMeeting,
                    activeColor: AppColors.primary,
                    checkColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    side: const BorderSide(
                      color: AppColors.textMuted,
                      width: 1.5,
                    ),
                    onChanged: (val) => onToggleTeamMeeting(val ?? false),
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
        if (isTeamMeeting) ...[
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
            controller: teamController,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Select or enter team name...',
              hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              filled: true,
              fillColor: AppColors.bgCard,
              suffixIcon: IconButton(
                key: const ValueKey('team_meeting_dropdown_btn'),
                tooltip: 'Select team',
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textMuted,
                  size: 22,
                ),
                onPressed: () => _openTeamDropdown(context),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onChanged: (_) => onTeamChanged(),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Please enter or select a team name';
              }
              return null;
            },
          ),
        ],
      ],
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
          : AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(14),
            vertical: context.rSpacing(10),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.borderSubtle,
              width: isSelected ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textWhite,
                    fontSize: context.rFont(14, min: 12.5, max: 15.5),
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_rounded,
                  color: AppColors.primary,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
