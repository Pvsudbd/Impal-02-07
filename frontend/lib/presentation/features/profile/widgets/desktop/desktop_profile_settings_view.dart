import 'package:flutter/material.dart';

import '../../../../../core/services/session_logout_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/page_transitions.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../../core/widgets/desktop_slide_drawer_pane.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../auth/login_page.dart';
import '../../../smart_system/models/course_rubric_repository.dart';
import '../../../smart_system/smart_priority_page.dart';
import '../../../task/models/task_repository.dart';
import '../../../team/models/team_repository.dart';
import '../../../team/models/team_task_repository.dart';
import '../../models/user_profile_model.dart';
import '../daily_briefing_settings_modal.dart';
import '../deadline_alert_settings_modal.dart';
import '../profile_account_integration_group.dart';
import '../profile_fuzzy_card.dart';
import '../profile_hero_card.dart';
import '../profile_settings_group.dart';
import '../profile_stats_row.dart';
import 'desktop_alert_settings_modal.dart';
import 'desktop_daily_briefing_modal.dart';
import 'desktop_profile_modals.dart';

enum _DesktopProfileDrawerKind {
  none,
  taskAlerts,
  scheduleAlerts,
  teamAlerts,
  dailyBriefing,
  termsPrivacy,
}

/// FigCraft `Desktop - Profile & Settings` (`node 5976`, `1440×980`) workspace enriched with mobile features.
class DesktopProfileSettingsView extends StatefulWidget {
  final String searchQuery;
  final String? fallbackUserName;
  final VoidCallback? onOpenSmartPriority;

  const DesktopProfileSettingsView({
    super.key,
    this.searchQuery = '',
    this.fallbackUserName,
    this.onOpenSmartPriority,
  });

  @override
  State<DesktopProfileSettingsView> createState() =>
      _DesktopProfileSettingsViewState();
}

class _DesktopProfileSettingsViewState
    extends State<DesktopProfileSettingsView> {
  final UserProfileRepository _repo = UserProfileRepository();
  final TaskRepository _taskRepo = TaskRepository();
  final TeamTaskRepository _teamTaskRepo = TeamTaskRepository();
  final CourseRubricRepository _courseRepo = CourseRubricRepository();
  String? _currentUserId;
  _DesktopProfileDrawerKind _activeDrawer = _DesktopProfileDrawerKind.none;
  _DesktopProfileDrawerKind _lastDrawer = _DesktopProfileDrawerKind.none;

  @override
  void initState() {
    super.initState();
    if (widget.fallbackUserName != null &&
        widget.fallbackUserName!.trim().isNotEmpty) {
      _repo.init(userName: widget.fallbackUserName);
    }
    _taskRepo.init();
    _teamTaskRepo.init();
    _courseRepo.init();
    _repo.addListener(_onRepoChanged);
    _taskRepo.addListener(_onRepoChanged);
    _teamTaskRepo.addListener(_onRepoChanged);
    _courseRepo.addListener(_onRepoChanged);
    _teamTaskRepo.resolveCurrentUserId().then((id) {
      if (!mounted || id == null || id.isEmpty) return;
      setState(() => _currentUserId = id);
    });
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    _taskRepo.removeListener(_onRepoChanged);
    _teamTaskRepo.removeListener(_onRepoChanged);
    _courseRepo.removeListener(_onRepoChanged);
    super.dispose();
  }

  UserProfileModel _withLiveStats(UserProfileModel base) {
    final now = DateTime.now();
    final visibleTasks = _teamTaskRepo.mergeVisibleTasksForUser(
      userName: base.fullName,
      userId: _currentUserId,
      baseTasks: _taskRepo.tasks,
      teams: TeamRepository().teams,
    );

    int doneCount = 0;
    int pendingCount = 0;
    int overduePending = 0;
    for (final t in visibleTasks) {
      if (t.isCompleted) {
        doneCount++;
      } else {
        pendingCount++;
        if (t.deadlineDate.isBefore(now)) overduePending++;
      }
    }

    final totalEvaluated = doneCount + overduePending;
    final onTimePercent = totalEvaluated == 0
        ? (doneCount > 0 ? 100 : 0)
        : ((doneCount / totalEvaluated) * 100).round().clamp(0, 100);

    final hasLiveTasks = visibleTasks.isNotEmpty;
    final courses = _courseRepo.courses;
    final hasLiveCourses = courses.isNotEmpty;

    return base.copyWith(
      tasksDoneCount: hasLiveTasks ? doneCount : base.tasksDoneCount,
      tasksPendingCount: hasLiveTasks ? pendingCount : base.tasksPendingCount,
      courseCount: hasLiveCourses ? courses.length : base.courseCount,
      sksCount: hasLiveCourses
          ? courses.fold<int>(0, (sum, c) => sum + c.credits)
          : base.sksCount,
      onTimeRatePercent: hasLiveTasks ? onTimePercent : base.onTimeRatePercent,
    );
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  bool _matchesQuery(String searchableText) {
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchableText.toLowerCase().contains(q);
  }

  void _openChangePasswordModal(UserProfileModel profile) {
    DesktopChangePasswordModal.show(
      context,
      email: profile.email,
    );
  }

  void _toggleDrawer(_DesktopProfileDrawerKind kind) {
    setState(() {
      if (_activeDrawer == kind) {
        _activeDrawer = _DesktopProfileDrawerKind.none;
      } else {
        _activeDrawer = kind;
        _lastDrawer = kind;
      }
    });
  }

  void _closeDrawer() {
    if (mounted && _activeDrawer != _DesktopProfileDrawerKind.none) {
      setState(() => _activeDrawer = _DesktopProfileDrawerKind.none);
    }
  }

  void _openTermsModal() {
    _toggleDrawer(_DesktopProfileDrawerKind.termsPrivacy);
  }

  void _openCategoryAlertModal(
    UserProfileModel profile,
    AlertCategoryType category,
  ) {
    DeadlineAlertSettingsModal.show(
      context,
      profile: profile,
      category: category,
    );
  }

  void _openDailyBriefingModal(UserProfileModel profile) {
    DailyBriefingSettingsModal.show(
      context,
      profile: profile,
      onSaved: () {
        if (mounted) setState(() {});
      },
    );
  }

  Widget _buildDrawerPanel(UserProfileModel profile) {
    final effectiveKind = _activeDrawer != _DesktopProfileDrawerKind.none
        ? _activeDrawer
        : _lastDrawer;

    switch (effectiveKind) {
      case _DesktopProfileDrawerKind.taskAlerts:
        return DesktopAlertSettingsModal(
          key: const ValueKey('desktop_profile_drawer_task_alerts'),
          profile: profile,
          category: AlertCategoryType.taskDeadline,
          embeddedPanel: true,
          onClose: _closeDrawer,
        );
      case _DesktopProfileDrawerKind.scheduleAlerts:
        return DesktopAlertSettingsModal(
          key: const ValueKey('desktop_profile_drawer_schedule_alerts'),
          profile: profile,
          category: AlertCategoryType.schedule,
          embeddedPanel: true,
          onClose: _closeDrawer,
        );
      case _DesktopProfileDrawerKind.teamAlerts:
        return DesktopAlertSettingsModal(
          key: const ValueKey('desktop_profile_drawer_team_alerts'),
          profile: profile,
          category: AlertCategoryType.team,
          embeddedPanel: true,
          onClose: _closeDrawer,
        );
      case _DesktopProfileDrawerKind.dailyBriefing:
        return DesktopDailyBriefingModal(
          key: const ValueKey('desktop_profile_drawer_daily_briefing'),
          profile: profile,
          embeddedPanel: true,
          onClose: _closeDrawer,
          onSaved: () {
            if (mounted) setState(() {});
          },
        );
      case _DesktopProfileDrawerKind.termsPrivacy:
      case _DesktopProfileDrawerKind.none:
        return DesktopTermsPrivacyModal(
          key: const ValueKey('desktop_profile_drawer_terms_privacy'),
          embeddedPanel: true,
          onClose: _closeDrawer,
        );
    }
  }

  void _openSmartPriority(UserProfileModel profile) {
    if (widget.onOpenSmartPriority != null) {
      widget.onOpenSmartPriority!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SmartPriorityPage(userName: profile.fullName),
      ),
    );
  }

  void _handleXaiToggle(bool value) {
    _repo.toggleScoreExplainability(value);
    PopUpPemberitahuan.show(
      context,
      title: value ? 'XAI Enabled' : 'XAI Disabled',
      message: value
          ? 'Explainable AI scoring reasons are now shown across priority cards.'
          : 'Explainable AI pop-up explanations have been turned off.',
      icon: Icons.auto_awesome_rounded,
      iconBgColor: value
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.negativeColor,
    );
  }

  Future<void> _showLogoutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.bgSidebar,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.borderSubtle),
          ),
          title: const Text(
            'Sign Out',
            style: TextStyle(
              color: AppColors.textWhite,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: const Text(
            'Are you sure you want to sign out from your IMPAL student session?',
            style: TextStyle(color: AppColors.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('desktop_confirm_signout_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Sign Out',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await SessionLogoutService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      AuthFadeRoute(page: const Login()),
      (route) => false,
    );
  }

  Widget _desktopSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppColors.textWhite,
        fontSize: context.rFont(14, min: 13, max: 15),
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _withLiveStats(_repo.profile);

    final showHero = _matchesQuery(
      'profile hero avatar active student ${profile.fullName} ${profile.email} ${profile.bio} edit profile',
    );
    final showStats = _matchesQuery(
      'academic stats bento ${profile.tasksDoneCount} done ${profile.tasksPendingCount} pending ${profile.courseCount} mk ${profile.sksCount} sks ${profile.onTimeRatePercent}% on-time',
    );
    final showIntelligent = _matchesQuery(
      'intelligent system fuzzy inference model mamdani min-max centroid defuzzification score explainability xai active',
    );
    final showReminders = _matchesQuery(
      'reminders schedule task deadlines schedule alerts lecture external team alerts meeting daily morning briefing 07:00 wib',
    );
    final showAccount = _matchesQuery(
      'account integration security email change password bcrypt terms privacy policy academic agreement mamdani disclaimer log out sign out smart task manager',
    );

    final hasAnyMatch = showHero ||
        showStats ||
        showIntelligent ||
        showReminders ||
        showAccount;

    if (!hasAnyMatch) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: EdgeInsets.all(context.rSpacing(24)),
          decoration: BoxDecoration(
            color: AppColors.bgSidebar,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.manage_search_rounded,
                size: context.rIcon(40),
                color: AppColors.textMuted,
              ),
              SizedBox(height: context.rSpacing(12)),
              Text(
                'No matching settings',
                style: TextStyle(
                  color: AppColors.textWhite,
                  fontSize: context.rFont(16, min: 14, max: 18),
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: context.rSpacing(6)),
              Text(
                'No settings found matching "${widget.searchQuery}".',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: context.rFont(13, min: 12, max: 14),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final leftColumnWidgets = <Widget>[
      if (showHero)
        ProfileHeroCard(
          profile: profile,
          verifiedBadgeKey: const Key('desktop_hero_verified_badge'),
          bioBoxKey: const Key('desktop_hero_bio_box'),
          onEditProfileTap: () => DesktopEditProfileModal.show(
            context,
            profile: profile,
          ),
        ),
      if (showStats) ProfileStatsRow(profile: profile),
      if (showIntelligent)
        ProfileFuzzyCard(
          sectionHeader:
              _desktopSectionHeader(context, 'Intelligent System (AI Fuzzy)'),
          fuzzyRowKey: const Key('desktop_fuzzy_model_row'),
          xaiRowKey: const Key('desktop_xai_row'),
          xaiSwitchKey: const Key('desktop_xai_switch'),
          isScoreExplainabilityActive: profile.scoreExplainabilityEnabled,
          onFuzzyModelTap: () => _openSmartPriority(profile),
          onToggleScoreExplainability: _handleXaiToggle,
        ),
    ];

    final rightPanelWidgets = <Widget>[
      if (showReminders)
        ProfileSettingsGroup(
          profile: profile,
          sectionHeader:
              _desktopSectionHeader(context, 'Reminders & Schedule'),
          taskRowKey: const Key('desktop_alert_row_task'),
          taskSwitchKey: const Key('desktop_alert_switch_task'),
          scheduleRowKey: const Key('desktop_alert_row_schedule'),
          scheduleSwitchKey: const Key('desktop_alert_switch_schedule'),
          teamRowKey: const Key('desktop_alert_row_team'),
          teamSwitchKey: const Key('desktop_alert_switch_team'),
          briefingRowKey: const Key('desktop_daily_briefing_row'),
          briefingSwitchKey: const Key('desktop_daily_briefing_switch'),
          sendTestRowKey: const Key('desktop_send_test_notification_row'),
          onOpenCategoryModal: (category) =>
              _openCategoryAlertModal(profile, category),
          onOpenDailyBriefingModal: () => _openDailyBriefingModal(profile),
        ),
      if (showAccount)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileAccountIntegrationGroup(
              email: profile.email,
              sectionHeader:
                  _desktopSectionHeader(context, 'Account & Integration'),
              changePasswordKey:
                  const Key('desktop_open_change_password_button'),
              termsPrivacyKey: const Key('desktop_open_terms_button'),
              onChangePassword: () => _openChangePasswordModal(profile),
              onTermsPrivacy: _openTermsModal,
            ),
            SizedBox(height: context.rSpacing(16)),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                key: const Key('desktop_profile_logout_button'),
                onPressed: _showLogoutDialog,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary, width: 1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(Icons.logout_rounded, size: context.rIcon(16)),
                label: Text(
                  'Log Out Account',
                  style: TextStyle(
                    fontSize: context.rFont(13, min: 12, max: 14.5),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: context.rSpacing(12)),
            Center(
              child: Text(
                'Smart Task Manager v2.0 • Team 7 IMPAL Telkom University',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textSubtle,
                  fontSize: context.rFont(11, min: 10, max: 12),
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ],
        ),
    ];

    return DesktopSlideDrawerPane(
      isOpen: _activeDrawer != _DesktopProfileDrawerKind.none,
      content: LayoutBuilder(
        builder: (context, constraints) {
          final isTwoColumn = constraints.maxWidth >= 860 &&
              leftColumnWidgets.isNotEmpty &&
              rightPanelWidgets.isNotEmpty;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              context.rSpacing(32),
              context.rSpacing(24),
              context.rSpacing(32),
              context.rSpacing(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile & Settings',
                  style: TextStyle(
                    color: AppColors.textWhite,
                    fontSize: context.rFont(22, min: 20, max: 24),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: context.rSpacing(18)),
                if (isTwoColumn)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _SeparatedColumn(
                          gap: context.rSpacing(16),
                          children: leftColumnWidgets,
                        ),
                      ),
                      SizedBox(width: context.rSpacing(24)),
                      Expanded(
                        child: _SeparatedColumn(
                          gap: context.rSpacing(16),
                          children: rightPanelWidgets,
                        ),
                      ),
                    ],
                  )
                else
                  _SeparatedColumn(
                    gap: context.rSpacing(16),
                    children: [
                      ...leftColumnWidgets,
                      ...rightPanelWidgets,
                    ],
                  ),
              ],
            ),
          );
        },
      ),
      drawer: _buildDrawerPanel(profile),
    );
  }
}

class _SeparatedColumn extends StatelessWidget {
  final double gap;
  final List<Widget> children;

  const _SeparatedColumn({
    required this.gap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) SizedBox(height: gap),
        ],
      ],
    );
  }
}
