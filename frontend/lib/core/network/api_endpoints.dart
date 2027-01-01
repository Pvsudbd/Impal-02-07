import 'package:flutter/foundation.dart';

/// Centralized API Endpoints and Adaptive Base URL configuration
/// for the IMPAL Smart Task Manager Dart Frog & PostgreSQL backend.
abstract class ApiEndpoints {
  /// Adaptive Base URL (port 3000):
  /// - Android Emulator requires `http://10.0.2.2:3000`
  /// - Web / Desktop / iOS Simulator use `http://localhost:3000`
  static String get baseUrl {
    if (kIsWeb) {
      final host = Uri.base.host.isNotEmpty ? Uri.base.host : 'localhost';
      return 'http://$host:3000';
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3000';
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      default:
        return 'http://localhost:3000';
    }
  }

  // --- Auth & Recovery ---
  static const String authLogin = '/api/auth/login';
  static const String authRegister = '/api/auth/register';
  static const String authMe = '/api/auth/me';
  static const String authForgotPassword = '/api/auth/forgot-password';
  static const String authVerifyOtp = '/api/auth/verify-otp';
  static const String authResetPassword = '/api/auth/reset-password';

  // --- Profile & Preferences ---
  static const String profile = '/api/profile';
  static const String profilePassword = '/api/profile/password';
  static const String profileAvatar = '/api/profile/avatar';
  static const String profilePreferences = '/api/profile/preferences';

  // --- Tasks, Tags, Courses & Smart Priority ---
  static const String tasks = '/api/tasks';
  static const String tags = '/api/tags';
  static const String courses = '/api/courses';
  static const String smartPriority = '/api/smart-priority';
  static const String smartPriorityRecalculate = '/api/smart-priority/recalculate';

  // --- Schedules / Agenda ---
  static const String agenda = '/api/agenda';
  static const String courseSchedules = '/api/agenda/course';
  static const String personalSchedules = '/api/agenda/personal';

  // --- Collaboration / Groups ---
  static const String groups = '/api/groups';
  static const String groupLookup = '/api/groups/lookup';
  static const String groupJoin = '/api/groups/join';

  // --- Notifications ---
  static const String notifications = '/api/notifications';
}

