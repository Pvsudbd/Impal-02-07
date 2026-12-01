import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/widgets/unfocus_on_tap.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import 'models/desktop_team_directory_models.dart';
import 'models/team_repository.dart';

/// Aliases for backwards compatibility with Figma export & routes
typedef JoinTeam = PopUpJoinTeam;

/// Unified Join Study Team modal dialog for both Mobile and Desktop.
///
/// Mirrors FigCraft `Modal - Join Team (Pop-Up)` (node `7097`) with the
/// 4-character invite code boxes, top-right `[✕]` close button, no Team Found
/// preview card, and full-width `Join Workspace Now` CTA (without Cancel).
class PopUpJoinTeam extends StatefulWidget {
  final String initialCode;
  final ValueChanged<String>? onJoined;

  const PopUpJoinTeam({
    super.key,
    this.initialCode = '',
    this.onJoined,
  });

  /// Helper to show the Join Study Team popup as a modal dialog.
  static Future<String?> show(
    BuildContext context, {
    String initialCode = '',
  }) {
    return showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => PopUpJoinTeam(
        initialCode: initialCode,
      ),
    );
  }

  /// Opens [PopUpJoinTeam], submits to [TeamRepository.joinTeamApi],
  /// and displays the matching feedback banner.
  static Future<bool> showAndJoin(BuildContext context) async {
    final code = await show(context);
    if (!context.mounted || code == null || code.trim().isEmpty) {
      return false;
    }

    final trimmedCode = code.trim().toUpperCase();
    final res = await TeamRepository().joinTeamApi(trimmedCode);
    if (!context.mounted) return false;

    if (res['status'] == 'success') {
      await TeamRepository().fetchTeamsFromApi();
      if (!context.mounted) return false;
      final teamName = res['data']?['group_name']?.toString();
      PopUpPemberitahuan.teamJoined(
        context,
        teamName: teamName,
        inviteCode: trimmedCode,
      );
      return true;
    }

    final errorMsg = res['message']?.toString() ?? 'Failed to join team.';
    if (errorMsg.toLowerCase().contains('already a member') ||
        errorMsg.toLowerCase().contains('already join')) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Already Joined',
        message: 'You have already joined this team.',
      );
    } else {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Join Team Failed',
        message: errorMsg,
      );
    }
    return false;
  }

  @override
  State<PopUpJoinTeam> createState() => _PopUpJoinTeamState();
}

class _PopUpJoinTeamState extends State<PopUpJoinTeam> {
  late final TextEditingController _codeController;
  final FocusNode _focusNode = FocusNode();

  String _lastLookedUpCode = '';
  bool _isLookingUp = false;
  DesktopTeamCardData? _remoteMatchedTeam;
  bool _remoteAlreadyJoined = false;
  bool _remoteNotFound = false;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(
      text: widget.initialCode.trim().toUpperCase(),
    );
    _codeController.addListener(_onCodeChanged);
    _focusNode.addListener(_onFocusChanged);
    if (_codeController.text.trim().length == 4) {
      _triggerLookup(_codeController.text.trim().toUpperCase());
    }
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onCodeChanged() {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length < 4) {
      if (_lastLookedUpCode.isNotEmpty ||
          _isLookingUp ||
          _remoteMatchedTeam != null ||
          _remoteAlreadyJoined ||
          _remoteNotFound) {
        _lastLookedUpCode = '';
        _isLookingUp = false;
        _remoteMatchedTeam = null;
        _remoteAlreadyJoined = false;
        _remoteNotFound = false;
      }
    } else if (code != _lastLookedUpCode) {
      _triggerLookup(code);
    }
    if (mounted) setState(() {});
  }

  Future<void> _triggerLookup(String code) async {
    _lastLookedUpCode = code;
    _isLookingUp = true;
    _remoteMatchedTeam = null;
    _remoteAlreadyJoined = false;
    _remoteNotFound = false;

    final res = await TeamRepository().lookupTeamByCodeApi(code);
    if (!mounted || _codeController.text.trim().toUpperCase() != code) return;

    setState(() {
      _isLookingUp = false;
      if (res == null) return;
      if (res['found'] == true) {
        final name = res['group_name']?.toString().trim() ?? 'Study Team';
        final count = int.tryParse(res['member_count']?.toString() ?? '') ?? 1;
        _remoteAlreadyJoined = res['already_joined'] == true;
        _remoteNotFound = false;
        _remoteMatchedTeam = DesktopTeamCardData(
          id: res['id_group']?.toString() ?? code,
          name: name,
          subtitle: 'Study Group',
          badgeLabel: 'Study Group',
          badgeBgColor: const Color(0xFF47373B),
          badgeTextColor: AppColors.primaryAccent,
          category: TeamDirectoryCategory.mataKuliah,
          members: List.generate(
            count.clamp(1, 20),
            (_) => TeamMemberAvatar(
              initials: name.isNotEmpty ? name[0].toUpperCase() : 'T',
              bgColor: AppColors.primaryAccent,
            ),
          ),
          completedTasks: 0,
          totalTasks: 0,
          progressColor: AppColors.primaryAccent,
          percentTextColor: AppColors.primaryAccent,
          inviteCode: res['invite_code']?.toString() ?? code,
        );
      } else {
        _remoteNotFound = true;
      }
    });
  }

  @override
  void dispose() {
    _codeController.removeListener(_onCodeChanged);
    _focusNode.removeListener(_onFocusChanged);
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  DesktopTeamCardData? _findTeamByCode(String code) {
    if (code.length < 4) return null;
    for (final team in TeamRepository().teams) {
      if (team.inviteCode?.toUpperCase() == code) {
        return DesktopTeamCardData(
          id: team.id,
          name: team.name,
          subtitle: 'Kelompok kolaborasi',
          badgeLabel: 'Mata Kuliah',
          badgeBgColor: const Color(0xFF47373B),
          badgeTextColor: AppColors.primaryAccent,
          category: TeamDirectoryCategory.mataKuliah,
          members: team.memberColors
              .map((c) => TeamMemberAvatar(
                    initials: team.name.isNotEmpty ? team.name[0].toUpperCase() : 'M',
                    bgColor: c,
                  ))
              .toList(),
          completedTasks: 0,
          totalTasks: 0,
          progressColor: AppColors.primaryAccent,
          percentTextColor: AppColors.primaryAccent,
          inviteCode: team.inviteCode ?? code,
        );
      }
    }
    for (final team in DesktopTeamDirectoryFixtures.defaultTeams) {
      if (team.inviteCode.toUpperCase() == code) {
        return team;
      }
    }
    return null;
  }

  bool _isAlreadyJoined(String code) {
    if (code.length < 4) return false;
    return TeamRepository().teams.any(
      (team) => team.inviteCode?.trim().toUpperCase() == code,
    );
  }

  void _handleJoin() {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length < 4) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Invite Code Required',
        message: 'Please enter the 4-character team invite code.',
      );
      return;
    }

    if (_isAlreadyJoined(code)) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Already Joined',
        message: 'You have already joined this team.',
      );
      return;
    }

    widget.onJoined?.call(code);
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = context.isMobile;
    final horizontalPad = isMobile ? 18.0 : 28.0;
    final verticalPad = isMobile ? 18.0 : 24.0;
    final sectionGap = isMobile ? 16.0 : 22.0;
    final code = _codeController.text.trim().toUpperCase();
    final hasFullCode = code.length == 4;
    final matchedTeam = _remoteMatchedTeam ?? _findTeamByCode(code);
    final isAlreadyJoined =
        hasFullCode && (_remoteAlreadyJoined || _isAlreadyJoined(code));
    final isNotFound = hasFullCode && _remoteNotFound && matchedTeam == null;
    final canSubmit = hasFullCode && !isAlreadyJoined && !isNotFound && !_isLookingUp;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableMotion ? Duration.zero : const Duration(milliseconds: 240);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 20 : 24,
      ),
      child: UnfocusOnTap(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isMobile ? 360 : 440),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(isMobile ? 20 : 24),
              border: Border.all(color: AppColors.borderSubtle, width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 30,
                  offset: Offset(0, 15),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderRow(context),
                  SizedBox(height: sectionGap),
                  _buildCodeBoxes(context),
                  RepaintBoundary(
                    child: AnimatedSwitcher(
                      duration: animDuration,
                      reverseDuration: disableMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final slide = Tween<Offset>(
                          begin: const Offset(0, -0.16),
                          end: Offset.zero,
                        ).animate(animation);
                        return ClipRect(
                          child: SizeTransition(
                            sizeFactor: animation,
                            axis: Axis.vertical,
                            alignment: Alignment.topCenter,
                            child: FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: slide,
                                child: child,
                              ),
                            ),
                          ),
                        );
                      },
                      child: hasFullCode
                          ? Padding(
                              key: ValueKey('lookup_banner_visible_$code'),
                              padding: EdgeInsets.only(top: sectionGap),
                              child: _buildTeamLookupBanner(
                                context,
                                code: code,
                                matchedTeam: matchedTeam,
                                isAlreadyJoined: isAlreadyJoined,
                                isLookingUp: _isLookingUp,
                                isNotFound: isNotFound,
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('lookup_banner_hidden'),
                            ),
                    ),
                  ),
                  SizedBox(height: sectionGap),
                  SizedBox(
                    width: double.infinity,
                    height: isMobile ? 44 : 46,
                    child: ElevatedButton(
                      key: const ValueKey('join_team_submit_button'),
                      onPressed: canSubmit ? _handleJoin : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor:
                            AppColors.primary.withValues(alpha: 0.35),
                        foregroundColor: Colors.white,
                        disabledForegroundColor:
                            Colors.white.withValues(alpha: 0.55),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Join Workspace Now',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.rFont(14, min: 13.5, max: 15),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildHeaderRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            'Join Team',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: context.rFont(20, min: 18, max: 22),
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Material(
          color: AppColors.bgPrimary,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: const ValueKey('close_join_team_button'),
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).pop();
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSubtle, width: 1),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeBoxes(BuildContext context) {
    final code = _codeController.text.trim().toUpperCase();
    final isFocused = _focusNode.hasFocus;
    final isMobile = context.isMobile;
    final boxGap = isMobile ? 8.0 : 12.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxBox = isMobile ? 54.0 : 62.0;
        final boxSize =
            ((constraints.maxWidth - (boxGap * 3)) / 4).clamp(44.0, maxBox);
        final totalWidth = (boxSize * 4) + (boxGap * 3);

        return Center(
          child: SizedBox(
            width: totalWidth,
            height: boxSize,
            child: GestureDetector(
              onTap: () => _focusNode.requestFocus(),
              behavior: HitTestBehavior.opaque,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(4, (index) {
                      final char = index < code.length ? code[index] : '';
                      final isActive = isFocused &&
                          (index == code.length ||
                              (code.length == 4 && index == 3));
                      final hasChar = char.isNotEmpty;

                      return Padding(
                        padding: EdgeInsets.only(
                          right: index == 3 ? 0 : boxGap,
                        ),
                        child: Container(
                          width: boxSize,
                          height: boxSize,
                          decoration: BoxDecoration(
                            color: AppColors.bgPrimary,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (hasChar || isActive)
                                  ? AppColors.primary
                                  : AppColors.borderSubtle,
                              width: (hasChar || isActive) ? 1.5 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: hasChar
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      char,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize:
                                            context.rFont(22, min: 19, max: 24),
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (isActive) ...[
                                      const SizedBox(width: 2),
                                      _BlinkingCodeCursor(
                                        key: ValueKey('code_box_cursor_$index'),
                                      ),
                                    ],
                                  ],
                                )
                              : (isActive
                                  ? _BlinkingCodeCursor(
                                      key: ValueKey('code_box_cursor_$index'),
                                    )
                                  : const SizedBox.shrink()),
                        ),
                      );
                    }),
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        key: const ValueKey('join_team_code_input'),
                        controller: _codeController,
                        focusNode: _focusNode,
                        maxLength: 4,
                        textCapitalization: TextCapitalization.characters,
                        autocorrect: false,
                        enableSuggestions: false,
                        buildCounter: (
                          context, {
                          required currentLength,
                          required isFocused,
                          required maxLength,
                        }) =>
                            null,
                        onSubmitted: (_) => _handleJoin(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTeamLookupBanner(
    BuildContext context, {
    required String code,
    required DesktopTeamCardData? matchedTeam,
    bool isAlreadyJoined = false,
    bool isLookingUp = false,
    bool isNotFound = false,
  }) {
    final isFound = matchedTeam != null;
    final Color accentColor;
    final Key bannerKey;
    final IconData badgeIcon;
    final String badgeText;
    final String messageText;
    final Color messageColor;
    final FontWeight messageWeight;

    if (isLookingUp) {
      accentColor = AppColors.primaryAccent;
      bannerKey = const ValueKey('join_team_looking_up_banner');
      badgeIcon = Icons.search_rounded;
      badgeText = 'CHECKING CODE';
      messageText = 'Looking up team with invite code "$code"...';
      messageColor = AppColors.textMuted;
      messageWeight = FontWeight.w400;
    } else if (isAlreadyJoined) {
      accentColor = PopUpPemberitahuan.negativeColor;
      bannerKey = const ValueKey('join_team_already_joined_banner');
      badgeIcon = Icons.info_outline_rounded;
      badgeText = 'ALREADY JOINED';
      messageText = matchedTeam != null
          ? 'You have already joined "${matchedTeam.name}".'
          : 'You have already joined the team with code "$code".';
      messageColor = Colors.white;
      messageWeight = FontWeight.w600;
    } else if (isFound) {
      accentColor = const Color(0xFF10B981);
      bannerKey = const ValueKey('join_team_found_banner');
      badgeIcon = Icons.check_rounded;
      badgeText = 'TEAM FOUND';
      messageText =
          '${matchedTeam.name} (${matchedTeam.badgeLabel} • ${matchedTeam.members.length} Members)';
      messageColor = Colors.white;
      messageWeight = FontWeight.w600;
    } else if (isNotFound) {
      accentColor = PopUpPemberitahuan.negativeColor;
      bannerKey = const ValueKey('join_team_not_found_banner');
      badgeIcon = Icons.error_outline_rounded;
      badgeText = 'TEAM NOT FOUND';
      messageText = 'No team found with invite code "$code".';
      messageColor = Colors.white;
      messageWeight = FontWeight.w500;
    } else {
      accentColor = AppColors.primaryAccent;
      bannerKey = const ValueKey('join_team_not_found_banner');
      badgeIcon = Icons.vpn_key_rounded;
      badgeText = 'TEAM INVITE CODE';
      messageText = 'Invite code "$code" ready. Tap Join Study Team to connect.';
      messageColor = AppColors.textMuted;
      messageWeight = FontWeight.w400;
    }

    return Container(
      key: bannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  badgeIcon,
                  size: 13,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  badgeText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            messageText,
            style: TextStyle(
              color: messageColor,
              fontSize: context.rFont(13, min: 12, max: 14),
              fontFamily: 'Inter',
              fontWeight: messageWeight,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlinkingCodeCursor extends StatefulWidget {
  const _BlinkingCodeCursor({super.key});

  @override
  State<_BlinkingCodeCursor> createState() => _BlinkingCodeCursorState();
}

class _BlinkingCodeCursorState extends State<_BlinkingCodeCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final cursor = Container(
      width: 2.0,
      height: 22.0,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(1),
      ),
    );
    if (disableMotion) return cursor;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: cursor,
        builder: (context, child) => Opacity(
          opacity: _controller.value > 0.45 ? 1.0 : 0.15,
          child: child,
        ),
      ),
    );
  }
}
