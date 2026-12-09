import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/auth_session_cache.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/utils/top_toast.dart';
import '../../../data/datasources/auth_remote_datasource.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import 'forgot_password_page.dart';
import 'regist_page.dart';
import 'widgets/auth_brand_header.dart';
import 'widgets/auth_card_wrapper.dart';
import 'widgets/auth_text_field.dart';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  bool _rememberMe = false;
  bool _isLoading = false;

  String? _usernameError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController();
    _passwordController = TextEditingController();
    _usernameController.addListener(() {
      if (_usernameError != null) setState(() => _usernameError = null);
    });
    _passwordController.addListener(() {
      if (_passwordError != null) setState(() => _passwordError = null);
    });
    _loadRememberedAccount();
  }

  Future<void> _loadRememberedAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberedEmail = (prefs.getString('remembered_email') ?? '').trim();
    if (!mounted || rememberedEmail.isEmpty) return;
    setState(() {
      if (_usernameController.text.isEmpty) {
        _usernameController.text = rememberedEmail;
      }
      _rememberMe = true;
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (_isLoading) return;
    final email = _usernameController.text.trim();
    final password = _passwordController.text;

    String? userErr;
    String? pwdErr;

    if (email.isEmpty) {
      userErr = 'Username or email is required';
    }
    if (password.isEmpty) {
      pwdErr = 'Password is required';
    } else if (password.contains(' ')) {
      pwdErr = 'Password cannot contain spaces';
    }

    setState(() {
      _usernameError = userErr;
      _passwordError = pwdErr;
    });

    if (userErr != null || pwdErr != null) return;

    setState(() => _isLoading = true);

    try {
      final result = await AuthRemoteDatasource.login(
        email: email,
        password: password,
        rememberMe: _rememberMe,
      );

      final token = result['token'] as String? ?? '';
      final user = result['user'] as Map<String, dynamic>? ?? {};
      final userName = user['name'] as String? ?? email;
      final userId = (user['id_user'] ?? user['id'])?.toString().trim() ?? '';

      final prefs = await SharedPreferences.getInstance();
      await AuthSessionCache.instance.applyLoginPersistence(
        prefs: prefs,
        email: email,
        token: token,
        userName: userName,
        userId: userId,
        rememberMe: _rememberMe,
      );

      if (!mounted) return;

      PopUpPemberitahuan.loginSuccess(
        context,
        username: userName,
      );

      Navigator.pushReplacement(
        context,
        AuthFadeRoute(page: HomePage(userName: userName)),
      );
    } on Exception catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      PopUpPemberitahuan.error(
        context,
        title: 'Login Gagal',
        message: msg,
      );
    } catch (e) {
      if (!mounted) return;
      PopUpPemberitahuan.error(
        context,
        title: 'Login Gagal',
        message: e.toString(),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = context.isDesktop;

    return AuthCardWrapper(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            isDesktop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          // 1. Signature Brand Header
          AuthBrandHeader(
            alignStart: isDesktop,
            subtitle: isDesktop
                ? 'AI-Driven Academic Task & Schedule Prioritization System'
                : 'AI-Driven Academic Task & Schedule\nPrioritization System',
          ),

          // 2. Credentials Form
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AuthTextField(
                label: 'Username or Email',
                controller: _usernameController,
                hintText: 'Enter student ID or email...',
                textInputAction: TextInputAction.next,
                errorText: _usernameError,
                onTap: TopToast.dismiss,
              ),
              const SizedBox(height: 16),
              AuthTextField(
                label: 'Password',
                controller: _passwordController,
                hintText: 'Enter password...',
                isPassword: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSignIn(),
                errorText: _passwordError,
                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                onTap: TopToast.dismiss,
              ),
              const SizedBox(height: 16),

              // 3. Remember Me & Forgot Password
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: _rememberMe
                                    ? const Color(0xFFFA6144)
                                    : const Color(0xFF323846),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: _rememberMe
                                      ? const Color(0xFFFA6144)
                                      : const Color(0xFF4B5563),
                                  width: 1.5,
                                ),
                              ),
                              child: _rememberMe
                                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                                  : null,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                isDesktop ? 'Remember my account' : 'Remember me',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFD1D5DB),
                                  fontSize: 12,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () {
                      Navigator.push(
                        context,
                        AuthFadeRoute(page: const ForgotPassword()),
                      );
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Forgot password?',
                        style: TextStyle(
                          color: Color(0xFFFF7D65),
                          fontSize: 12,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 4. Interactive Sign In Button (anti-double submit & loading label retention)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _isLoading ? null : _handleSignIn,
                  child: Ink(
                    width: double.infinity,
                    height: 48,
                    decoration: ShapeDecoration(
                      color: _isLoading
                          ? const Color(0xFFFA6144).withValues(alpha: 0.7)
                          : const Color(0xFFFA6144),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      shadows: const [
                        BoxShadow(
                          color: Color(0x59EF4444),
                          blurRadius: 18,
                          offset: Offset(0, 8),
                          spreadRadius: 0,
                        )
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isLoading) ...[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        const Text(
                          'Sign In to Dashboard',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.15,
                          ),
                        ),
                        if (!_isLoading) ...[
                          const SizedBox(width: 8),
                          const Text(
                            '➔',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 5. Register Link
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Don’t have an account? ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF8E95A5),
                        fontSize: 12,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          AuthFadeRoute(
                            page: const Register(),
                          ),
                        );
                      },
                      child: const Text(
                        'Register Now',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFFF7D65),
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
        ],
      ),
    );
  }
}
