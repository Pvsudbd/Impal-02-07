import 'package:flutter/material.dart';
import '../../../../core/services/session_logout_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/page_transitions.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../auth/forgot_password_page.dart';
import '../auth/login_page.dart';
import '../auth/terms_privacy_page.dart';
import '../smart_system/models/course_rubric_repository.dart';
import '../smart_system/smart_priority_page.dart';
import 'edit_profile_page.dart';
import 'models/user_profile_model.dart';
import 'widgets/desktop/desktop_profile_settings_view.dart';
import 'widgets/profile_account_integration_group.dart';
import 'widgets/profile_fuzzy_card.dart';
import 'widgets/profile_hero_card.dart';
import 'widgets/profile_settings_group.dart';
import 'widgets/profile_stats_row.dart';
import '../team/models/team_repository.dart';
import '../task/models/task_repository.dart';
import '../team/models/team_task_repository.dart';

// Aliases for backwards compatibility with Figma exports
typedef Profile = ProfilePage;
typedef ProfileSettingsPage = ProfilePage;

/// Full Profile & Settings screen.
///
/// Features:
/// - Academic Profile Hero Card (Avatar, Verified Badge, Name, NIM, Tel-U details)
/// - 4-Column Academic Statistics Row (Done, Pending, MK/SKS, On-Time rate)
/// - Reminders & Schedule grouped settings (Deadline alerts, briefing time, sound)
/// - Intelligent System (AI Fuzzy Inference status)
/// - Sign Out confirmation action
class ProfilePage extends StatefulWidget {
  final String userName;
  final bool isStandalone;
  final VoidCallback? onBack;

  const ProfilePage({
    super.key,
    this.userName = 'Yoga Perkasa Didik',
    this.isStandalone = true,
    this.onBack,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final UserProfileRepository _repo = UserProfileRepository();
  final TaskRepository _taskRepo = TaskRepository();
  final TeamTaskRepository _teamTaskRepo = TeamTaskRepository();
  final CourseRubricRepository _courseRepo = CourseRubricRepository();
  String? _currentUserId;
  UserProfileModel? _cachedLiveProfile;

  @override
  void initState() {
    super.initState();
    _repo.init(userName: widget.userName);
    _taskRepo.init();
    _teamTaskRepo.init();
    _courseRepo.init();
    _repo.addListener(_onRepoChanged);
    _taskRepo.addListener(_onRepoChanged);
    _teamTaskRepo.addListener(_onRepoChanged);
    _courseRepo.addListener(_onRepoChanged);
    _teamTaskRepo.resolveCurrentUserId().then((id) {
      if (!mounted || id == null || id.isEmpty) return;
      setState(() {
        _currentUserId = id;
        _cachedLiveProfile = null;
      });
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
    if (_cachedLiveProfile != null) return _cachedLiveProfile!;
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

    final courses = _courseRepo.courses;
    final courseCount = courses.length;
    final sksCount = courses.fold<int>(0, (sum, c) => sum + c.credits);

    return _cachedLiveProfile = base.copyWith(
      tasksDoneCount: doneCount,
      tasksPendingCount: pendingCount,
      courseCount: courseCount,
      sksCount: sksCount,
      onTimeRatePercent: onTimePercent,
    );
  }

  void _onRepoChanged() {
    if (mounted) {
      setState(() => _cachedLiveProfile = null);
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<UserProfileModel>(
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          currentProfile: _repo.profile,
          onProfileSaved: (p) => _repo.updateProfile(p),
        ),
      ),
    );

    if (updated != null && mounted) {
      _repo.updateProfile(updated);
    }
  }

  void _showChangePasswordModal(BuildContext context) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var isSubmitting = false;
    String? errorText;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Container(
            width: 344,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: const Color(0xFF323846),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                width: 1,
                color: const Color(0xFF3B4150),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 35,
                  offset: Offset(0, 20),
                  spreadRadius: -4,
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFA6144),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFA6144).withValues(alpha: 0.45),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.lock_outline_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Change Password',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _repo.profile.email,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFD1D5DB),
                      fontSize: 12,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('mobile_change_current_password'),
                    controller: currentCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'Current Password',
                      labelStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF282D37),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('mobile_change_new_password'),
                    controller: newCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      labelStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF282D37),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey('mobile_change_confirm_password'),
                    controller: confirmCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'Confirm New Password',
                      labelStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 12),
                      filled: true,
                      fillColor: const Color(0xFF282D37),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
                      style: const TextStyle(
                        color: Color(0xFFF87171),
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: const Color(0xFF8E95A5),
                              foregroundColor: Colors.white,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            key: const ValueKey('mobile_change_password_submit'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFA6144),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final curr = currentCtrl.text;
                                    final next = newCtrl.text;
                                    final conf = confirmCtrl.text;
                                    if (curr.isEmpty || next.isEmpty || conf.isEmpty) {
                                      setModalState(() => errorText = 'All fields are required.');
                                      return;
                                    }
                                    if (next.length < 6 || next.contains(RegExp(r'\s'))) {
                                      setModalState(() => errorText = 'New password min 6 chars without spaces.');
                                      return;
                                    }
                                    if (next != conf) {
                                      setModalState(() => errorText = 'Passwords do not match.');
                                      return;
                                    }
                                    setModalState(() {
                                      isSubmitting = true;
                                      errorText = null;
                                    });
                                    final res = await _repo.changePassword(
                                      currentPassword: curr,
                                      newPassword: next,
                                    );
                                    if (!ctx.mounted) return;
                                    if (res.success) {
                                      Navigator.of(ctx).pop();
                                      if (mounted) {
                                        PopUpPemberitahuan.passwordUpdated(context);
                                      }
                                    } else {
                                      setModalState(() {
                                        isSubmitting = false;
                                        errorText = res.message;
                                      });
                                    }
                                  },
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Update',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ForgotPassword(
                              initialEmail: _repo.profile.email,
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Continue to Reset Password',
                        style: TextStyle(
                          color: Color(0xFFFF7D65),
                          fontSize: 11.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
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
    ).whenComplete(() {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Sign Out',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: 'Inter',
          ),
        ),
        content: const Text(
          'Are you sure you want to log out of your account?',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 14,
            fontFamily: 'Inter',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await SessionLogoutService.logout();
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  AuthFadeRoute(page: const Login()),
                );
              }
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _withLiveStats(_repo.profile);
    if (context.isDesktop) {
      return const Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: SafeArea(
          child: DesktopProfileSettingsView(
            key: ValueKey('desktop_profile_settings_view'),
          ),
        ),
      );
    }
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final scrollContent = CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(20),
            context.rSpacing(14),
            context.rSpacing(20),
            context.rSpacing(24),
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // 1. Top Bar: Back button, Left-aligned Title & Subtitle (matching HomeHeader), Edit action
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: widget.onBack ??
                                () => Navigator.of(context).maybePop(),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.bgCard,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                  width: 1,
                                ),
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Profile & Settings',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: context.rFont(22, min: 18, max: 26),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: context.rSpacing(3)),
                              Text(
                                'Profile',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.primaryAccent,
                                  fontSize:
                                      context.rFont(12.5, min: 11, max: 14),
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: InkWell(
                      onTap: _openEditProfile,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        child: Text(
                          'Edit',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: context.rFont(13.5, min: 12, max: 15),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: context.rSpacing(16)),

              // 2. Profile Hero Card
              ProfileHeroCard(profile: profile),
              SizedBox(height: context.rSpacing(14)),

              // 3. Stats Row (Done, Pending, MK/SKS, On-time)
              ProfileStatsRow(profile: profile),
              SizedBox(height: context.rSpacing(20)),

              // 4. Reminders & Alerts Group (Unified Master Alert Setting)
              ProfileSettingsGroup(
                profile: profile,
                onToggleDeadlineAlerts: (val) =>
                    _repo.toggleDeadlineAlerts(val),
                onSaveAlertSettings: (
                    {required enabled, required timings, required mode}) {
                  _repo.updateDeadlineAlertSettings(
                    enabled: enabled,
                    timings: timings,
                    mode: mode,
                  );
                },
              ),
              SizedBox(height: context.rSpacing(18)),

              // 5. Intelligent System AI Fuzzy Card
              ProfileFuzzyCard(
                isActive: profile.isFuzzyModelActive,
                isScoreExplainabilityActive: profile.scoreExplainabilityEnabled,
                onToggleScoreExplainability: (val) {
                  _repo.toggleScoreExplainability(val);
                  if (val) {
                    PopUpPemberitahuan.show(
                      context,
                      title: 'XAI Enabled',
                      message:
                          'Score Explainability is active. You can now inspect mathematical calculations.',
                      icon: Icons.lightbulb_rounded,
                      iconBgColor: PopUpPemberitahuan.positiveColor,
                    );
                  } else {
                    PopUpPemberitahuan.show(
                      context,
                      title: 'XAI Disabled',
                      message:
                          'Score Explainability is disabled. Mathematical calculations are now hidden.',
                      icon: Icons.lightbulb_outline_rounded,
                      iconBgColor: PopUpPemberitahuan.negativeColor,
                    );
                  }
                },
                onFuzzyModelTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SmartPriorityPage(userName: profile.fullName),
                    ),
                  );
                },
              ),
              SizedBox(height: context.rSpacing(18)),

              // 6. Account & Integration Section
              ProfileAccountIntegrationGroup(
                email: profile.email,
                onChangePassword: () => _showChangePasswordModal(context),
                onTermsPrivacy: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TermsPrivacyPage(),
                    ),
                  );
                },
              ),
              SizedBox(height: context.rSpacing(22)),

              // 7. Log Out Account Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => _showLogoutDialog(context),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: Color(0xFFFA6144),
                      width: 1.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    backgroundColor:
                        const Color(0xFFFA6144).withValues(alpha: 0.08),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.logout_rounded,
                        size: 19,
                        color: Color(0xFFFA6144),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Log Out Account',
                        style: TextStyle(
                          color: const Color(0xFFFA6144),
                          fontSize: context.rFont(14, min: 12.5, max: 15.5),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.rSpacing(14)),

              // 8. Footer Branding Text
              Text(
                'Smart Task Manager v2.0 • Team 7 IMPAL Telkom University',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: context.rFont(10.5, min: 9.5, max: 12),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.2,
                ),
              ),
              SizedBox(height: context.rSpacing(24)),
            ]),
          ),
        ),
      ],
    );

    final scaffoldContent = scrollContent;

    if (isMobile) {
      return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: SafeArea(top: true, bottom: true, child: scaffoldContent),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E222B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410, maxHeight: 844),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 40,
                      offset: Offset(0, 20),
                    ),
                  ],
                ),
                child: scaffoldContent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
