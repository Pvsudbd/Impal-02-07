import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_liquid_toggle.dart';
import '../../../common_widgets/impal_section_header.dart';
import '../models/user_profile_model.dart';
import 'daily_briefing_settings_modal.dart';
import 'deadline_alert_settings_modal.dart';

/// Grouped settings cards for Reminders & Alerts preferences.
/// Unified into a single card container with dividers, matching the
/// visual structure of AI Fuzzy and Account & Integration sections:
/// 1. Task Deadlines
/// 2. Schedule Alerts
/// 3. Team Alerts
/// 4. Daily Morning Briefing
class ProfileSettingsGroup extends StatelessWidget {
  final UserProfileModel profile;
  final ValueChanged<bool>? onToggleDeadlineAlerts;
  final void Function({
    required bool enabled,
    required List<String> timings,
    required AlertSoundVibrationMode mode,
  })? onSaveAlertSettings;
  final void Function({
    required AlertCategoryType category,
    required bool enabled,
    required List<String> timings,
    required AlertSoundVibrationMode mode,
  })? onSaveCategoryAlertSettings;
  final Widget? sectionHeader;
  final void Function(AlertCategoryType category)? onOpenCategoryModal;
  final VoidCallback? onOpenDailyBriefingModal;
  final Key? taskRowKey;
  final Key? taskSwitchKey;
  final Key? scheduleRowKey;
  final Key? scheduleSwitchKey;
  final Key? teamRowKey;
  final Key? teamSwitchKey;
  final Key? briefingRowKey;
  final Key? briefingSwitchKey;

  const ProfileSettingsGroup({
    super.key,
    required this.profile,
    this.onToggleDeadlineAlerts,
    this.onSaveAlertSettings,
    this.onSaveCategoryAlertSettings,
    this.sectionHeader,
    this.onOpenCategoryModal,
    this.onOpenDailyBriefingModal,
    this.taskRowKey,
    this.taskSwitchKey,
    this.scheduleRowKey,
    this.scheduleSwitchKey,
    this.teamRowKey,
    this.teamSwitchKey,
    this.briefingRowKey,
    this.briefingSwitchKey,
  });

  void _openAlertSettingsModal(BuildContext context, AlertCategoryType category) {
    if (onOpenCategoryModal != null) {
      onOpenCategoryModal!(category);
      return;
    }
    DeadlineAlertSettingsModal.show(
      context,
      profile: profile,
      category: category,
      onSave: ({required enabled, required timings, required mode}) {
        if (onSaveCategoryAlertSettings != null) {
          onSaveCategoryAlertSettings!(
            category: category,
            enabled: enabled,
            timings: timings,
            mode: mode,
          );
        } else if (onSaveAlertSettings != null &&
            category == AlertCategoryType.taskDeadline) {
          onSaveAlertSettings!(
            enabled: enabled,
            timings: timings,
            mode: mode,
          );
        } else {
          UserProfileRepository().updateCategoryAlertSettings(
            category: category,
            enabled: enabled,
            timings: timings,
            mode: mode,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        sectionHeader ?? const ImpalSectionHeader(title: 'Reminders & Schedule'),
        SizedBox(height: context.rSpacing(10)),

        // Unified Card Container (Menyatu seperti AI Fuzzy & Account & Integration)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF434A59).withValues(alpha: 0.5),
              width: 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // 1. Task Deadlines Tile
              _buildTile(
                context,
                rowKey: taskRowKey,
                switchKey: taskSwitchKey,
                category: AlertCategoryType.taskDeadline,
                title: 'Task Deadlines',
                summary: profile.taskDeadlineAlerts.summary,
                isEnabled: profile.taskDeadlineAlerts.enabled,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                onToggle: (val) {
                  UserProfileRepository().toggleCategoryAlert(
                    AlertCategoryType.taskDeadline,
                    val,
                  );
                },
              ),

              // Divider 1
              Container(
                width: double.infinity,
                height: 1,
                color: const Color(0xFF434A59).withValues(alpha: 0.35),
              ),

              // 2. Schedule Alerts Tile (Lecture & External)
              _buildTile(
                context,
                rowKey: scheduleRowKey,
                switchKey: scheduleSwitchKey,
                category: AlertCategoryType.schedule,
                title: 'Schedule Alerts',
                summary: profile.scheduleAlertsSummary,
                isEnabled: profile.lectureScheduleAlerts.enabled ||
                    profile.externalScheduleAlerts.enabled,
                borderRadius: BorderRadius.zero,
                onToggle: (val) {
                  final repo = UserProfileRepository();
                  repo.updateScheduleAlertSettings(
                    lectureConfig:
                        profile.lectureScheduleAlerts.copyWith(enabled: val),
                    externalConfig:
                        profile.externalScheduleAlerts.copyWith(enabled: val),
                  );
                },
              ),

              // Divider 2
              Container(
                width: double.infinity,
                height: 1,
                color: const Color(0xFF434A59).withValues(alpha: 0.35),
              ),

              // 3. Team Alerts Tile (Tasks & Meetings)
              _buildTile(
                context,
                rowKey: teamRowKey,
                switchKey: teamSwitchKey,
                category: AlertCategoryType.team,
                title: 'Team Alerts',
                summary: profile.teamAlertsSummary,
                isEnabled: profile.teamTaskAlerts.enabled ||
                    profile.teamMeetingAlerts.enabled,
                borderRadius: BorderRadius.zero,
                onToggle: (val) {
                  final repo = UserProfileRepository();
                  repo.updateTeamAlertSettings(
                    teamTaskConfig:
                        profile.teamTaskAlerts.copyWith(enabled: val),
                    teamMeetingConfig:
                        profile.teamMeetingAlerts.copyWith(enabled: val),
                  );
                },
              ),

              // Divider 3
              Container(
                width: double.infinity,
                height: 1,
                color: const Color(0xFF434A59).withValues(alpha: 0.35),
              ),

              // 4. Daily Morning Briefing Tile
              _buildBriefingTile(
                context,
                rowKey: briefingRowKey,
                switchKey: briefingSwitchKey,
                title: 'Daily Morning Briefing',
                summary: profile.dailyBriefingSummary,
                isEnabled: profile.isDailyBriefingEnabled,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
                onToggle: (val) {
                  UserProfileRepository().toggleDailyBriefing(val);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTile(
    BuildContext context, {
    Key? rowKey,
    Key? switchKey,
    required AlertCategoryType category,
    required String title,
    required String summary,
    required bool isEnabled,
    required BorderRadius borderRadius,
    required ValueChanged<bool> onToggle,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: rowKey,
        onTap: () => _openAlertSettingsModal(context, category),
        borderRadius: borderRadius,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(14),
            vertical: context.rSpacing(13),
          ),
          child: Row(
            children: [
              // Squared container (kotak rounded 10dp) matching Account & Integration
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isEnabled
                      ? category.accentColor.withValues(alpha: 0.18)
                      : const Color(0xFF475569).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  isEnabled
                      ? category.icon
                      : Icons.notifications_off_outlined,
                  size: 20,
                  color: isEnabled
                      ? category.accentColor
                      : const Color(0xFF94A3B8),
                ),
              ),
              SizedBox(width: context.rSpacing(12)),
              // Text Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(13.5, min: 12, max: 15),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isEnabled
                            ? const Color(0xFFFA6144)
                            : AppColors.textMuted,
                        fontSize: context.rFont(11.5, min: 10, max: 13),
                        fontFamily: 'Inter',
                        fontWeight:
                            isEnabled ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Switch
              ImpalLiquidToggle(
                key: switchKey,
                value: isEnabled,
                activeColor: const Color(0xFF10B981),
                onChanged: onToggle,
              ),
              const SizedBox(width: 4),
              // Chevron icon indicating tap-to-open modal
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBriefingTile(
    BuildContext context, {
    Key? rowKey,
    Key? switchKey,
    required String title,
    required String summary,
    required bool isEnabled,
    required BorderRadius borderRadius,
    required ValueChanged<bool> onToggle,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: rowKey,
        onTap: () {
          if (onOpenDailyBriefingModal != null) {
            onOpenDailyBriefingModal!();
            return;
          }
          DailyBriefingSettingsModal.show(context, profile: profile);
        },
        borderRadius: borderRadius,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(14),
            vertical: context.rSpacing(13),
          ),
          child: Row(
            children: [
              // Squared container (kotak rounded 10dp) with warm amber accent
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isEnabled
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
                      : const Color(0xFF475569).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  isEnabled
                      ? Icons.wb_sunny_rounded
                      : Icons.notifications_off_outlined,
                  size: 20,
                  color: isEnabled
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF94A3B8),
                ),
              ),
              SizedBox(width: context.rSpacing(12)),
              // Text Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(13.5, min: 12, max: 15),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isEnabled
                            ? const Color(0xFFF59E0B)
                            : AppColors.textMuted,
                        fontSize: context.rFont(11.5, min: 10, max: 13),
                        fontFamily: 'Inter',
                        fontWeight:
                            isEnabled ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Switch
              ImpalLiquidToggle(
                key: switchKey,
                value: isEnabled,
                activeColor: const Color(0xFF10B981),
                onChanged: onToggle,
              ),
              const SizedBox(width: 4),
              // Chevron icon indicating tap-to-open modal
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
