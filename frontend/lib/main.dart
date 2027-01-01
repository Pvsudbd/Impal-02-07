import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/auth_session_cache.dart';
import 'core/services/swipe_hint_service.dart';
import 'core/utils/web_back_guard.dart';
import 'presentation/features/auth/login_page.dart';
import 'presentation/features/dashboard/home_page.dart';

/// Custom ScrollBehavior enabling mouse drag, touch, and trackpad across all platforms.
class ImpalScrollBehavior extends MaterialScrollBehavior {
  const ImpalScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WebBackGuard.init();
  final prefs = await SharedPreferences.getInstance();
  await SwipeHintService.instance.initialize(prefs: prefs);
  final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
  final savedToken =
      (prefs.getString('auth_token') ?? prefs.getString('jwt_token') ?? '')
          .trim();
  final savedUser = prefs.getString('auth_user') ?? 'Jarvis';
  final savedUserId = (prefs.getString('auth_user_id') ??
          prefs.getString('id_user') ??
          prefs.getString('user_id') ??
          '')
      .trim();

  final hasPersistentLogin = isLoggedIn && savedToken.isNotEmpty;
  if (hasPersistentLogin) {
    AuthSessionCache.instance.setSession(
      token: savedToken,
      userId: savedUserId,
      persistSession: true,
    );
  }

  // Also check URL hash fragment (e.g. #/home)
  final fragment = Uri.base.fragment;
  final shouldOpenHome = hasPersistentLogin || fragment.contains('home');

  runApp(MyApp(
    initialHome: shouldOpenHome ? HomePage(userName: savedUser) : const Login(),
  ));
}

class MyApp extends StatelessWidget {
  final Widget initialHome;

  const MyApp({super.key, required this.initialHome});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: WebBackGuard.navigatorKey,
      navigatorObservers: [WebBackGuard.observer],
      debugShowCheckedModeBanner: false,
      title: 'IMPAL To-Do List',
      scrollBehavior: const ImpalScrollBehavior(),
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF282D37),
        canvasColor: const Color(0xFF282D37),
        fontFamily: 'Inter',
      ),
      home: initialHome,
    );
  }
}

