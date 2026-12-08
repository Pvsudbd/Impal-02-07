import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/datasources/auth_remote_datasource.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import 'login_page.dart';
import 'widgets/auth_card_wrapper.dart';
import 'widgets/auth_text_field.dart';
import 'widgets/password_strength_card.dart';

class ResetPasswordPage extends StatefulWidget {
  final String email;
  final String? resetToken;

  const ResetPasswordPage({
    super.key,
    this.email = 'yogaperkakas@gmail.com',
    this.resetToken,
  });

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  late final TextEditingController _newPasswordController;
  late final TextEditingController _confirmPasswordController;

  bool _isLoading = false;

  String? _newPasswordError;
  String? _confirmPasswordError;

  @override
  void initState() {
    super.initState();
    _newPasswordController = TextEditingController();
    _confirmPasswordController = TextEditingController();

    _newPasswordController.addListener(() {
      if (_newPasswordError != null) {
        setState(() => _newPasswordError = null);
      } else {
        setState(() {});
      }
    });

    _confirmPasswordController.addListener(() {
      if (_confirmPasswordError != null) {
        setState(() => _confirmPasswordError = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Password criteria getters
  bool get _hasNoSpace => !_newPasswordController.text.contains(' ');
  bool get _hasMinLength => _newPasswordController.text.length >= 8;
  bool get _hasUpperLower =>
      RegExp(r'[a-z]').hasMatch(_newPasswordController.text) &&
      RegExp(r'[A-Z]').hasMatch(_newPasswordController.text);
  bool get _hasNumSymbol =>
      RegExp(r'[0-9]').hasMatch(_newPasswordController.text) &&
      RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(_newPasswordController.text);

  bool get _isPasswordValid =>
      _hasNoSpace && _hasMinLength && _hasUpperLower && _hasNumSymbol;

  bool get _isMatch =>
      _confirmPasswordController.text.isNotEmpty &&
      _newPasswordController.text == _confirmPasswordController.text;

  void _navigateBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      _navigateToSignIn();
    }
  }

  void _navigateToSignIn() {
    Navigator.pushAndRemoveUntil(
      context,
      AuthFadeRoute(page: const Login()),
      (route) => false,
    );
  }

  Future<void> _handleSavePassword() async {
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    String? newPassErr;
    String? confirmPassErr;

    if (newPassword.isEmpty) {
      newPassErr = 'New password is required';
    } else if (!_hasNoSpace) {
      newPassErr = 'Password cannot contain spaces';
    } else if (!_isPasswordValid) {
      newPassErr = 'Password does not meet all security criteria';
    }

    if (confirmPassword.isEmpty) {
      confirmPassErr = 'Please confirm your new password';
    } else if (newPassword != confirmPassword) {
      confirmPassErr = 'Passwords do not match';
    }

    setState(() {
      _newPasswordError = newPassErr;
      _confirmPasswordError = confirmPassErr;
    });

    if (newPassErr != null || confirmPassErr != null) {
      return;
    }

    final resetToken = widget.resetToken?.trim() ?? '';
    if (resetToken.isEmpty) {
      setState(() {
        _newPasswordError =
            'Verification session expired. Please request a new OTP code.';
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      await AuthRemoteDatasource.resetPassword(
        resetToken: resetToken,
        newPassword: newPassword,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);

      PopUpPemberitahuan.passwordUpdated(context);
      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        AuthFadeRoute(page: const Login()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _newPasswordError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = context.isDesktop;

    final topNavBar = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _navigateBack,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const Text(
          'Create New Password',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 14,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 36),
      ],
    );

    return AuthCardWrapper(
      topNavBar: topNavBar,
      onDesktopBack: _navigateBack,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isDesktop) const SizedBox(height: 8),

          // Hero Lock Icon & Title
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x59EF4444),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.lock_reset_rounded,
                    size: 32,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Reset Your Password',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isDesktop ? 26 : 21,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: isDesktop ? 360 : 320,
                  child: const Text(
                    'Please create a new password. Make sure it satisfies all security criteria below.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w400,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // New Password Field
          AuthTextField(
            label: 'New Password',
            hintText: 'Enter new password...',
            controller: _newPasswordController,
            isPassword: true,
            errorText: _newPasswordError,
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          ),

          const SizedBox(height: 16),

          // Confirm New Password Header with Live Match Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Confirm New Password',
                style: TextStyle(
                  color: Color(0xFFD1D5DB),
                  fontSize: 13,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_confirmPasswordController.text.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _isMatch
                        ? const Color(0x2D10B981)
                        : const Color(0x2DEF4444),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _isMatch
                          ? const Color(0x5910B981)
                          : const Color(0x59EF4444),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isMatch
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 11,
                        color: _isMatch
                            ? const Color(0xFF6EE7B7)
                            : const Color(0xFFF87171),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isMatch ? 'Match' : 'Mismatch',
                        style: TextStyle(
                          color: _isMatch
                              ? const Color(0xFF6EE7B7)
                              : const Color(0xFFF87171),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Confirm New Password Field
          AuthTextField(
            hintText: 'Re-enter new password...',
            controller: _confirmPasswordController,
            isPassword: true,
            errorText: _confirmPasswordError,
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          ),

          const SizedBox(height: 16),

          // Password Strength & Criteria Checklist
          PasswordStrengthCard(password: _newPasswordController.text),

          const SizedBox(height: 24),

          // Save Password Button
          AppButton(
            text: 'Save Password & Sign In',
            isLoading: _isLoading,
            suffixIcon: const Text(
              '➔',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: _handleSavePassword,
          ),

          const SizedBox(height: 20),

          // Remember your previous password? Back to Sign In
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                const Text(
                  'Remember your previous password? ',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w400,
                  ),
                ),
                InkWell(
                  onTap: _navigateToSignIn,
                  child: const Text(
                    'Back to Sign In',
                    style: TextStyle(
                      color: AppColors.primaryAccent,
                      fontSize: 12,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
