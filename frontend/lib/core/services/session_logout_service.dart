import 'package:shared_preferences/shared_preferences.dart';
import '../../presentation/features/notifikasi/models/notification_repository.dart';
import '../../presentation/features/profile/models/user_profile_model.dart';
import '../../presentation/features/schedule/models/schedule_repository.dart';
import '../../presentation/features/smart_system/models/course_rubric_repository.dart';
import '../../presentation/features/smart_system/models/smart_priority_repository.dart';
import '../../presentation/features/task/models/tag_repository.dart';
import '../../presentation/features/task/models/task_repository.dart';
import '../../presentation/features/team/models/team_repository.dart';
import '../../presentation/features/team/models/team_task_repository.dart';
import 'auth_session_cache.dart';
import 'reminder_notification_service.dart';

/// Centralizes session, timer, and repository cleanup on user sign-out
/// across all mobile and desktop logout entry points.
class SessionLogoutService {
  SessionLogoutService._();

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', false);
    await prefs.setBool('remember_me', false);
    await prefs.remove('auth_token');
    await prefs.remove('jwt_token');
    await prefs.remove('auth_user');
    await prefs.remove('auth_user_id');
    await prefs.remove('id_user');
    await prefs.remove('id_student');
    await prefs.remove('saved_task_tags_v1');

    AuthSessionCache.instance.clear();
    TeamRepository().clear();
    TaskRepository().clear();
    TeamTaskRepository().clear();
    TaskTagRepository().clear();
    await CourseRubricRepository().clearForLogout();
    SmartPriorityRepository.instance.clearForLogout();
    await ScheduleRepository().clearLocalCache();
    await UserProfileRepository().resetForLogout();
    await NotificationRepository.instance.clearForLogout();
    await ReminderNotificationService().stopAndReset();
  }
}
