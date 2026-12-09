import 'package:shared_preferences/shared_preferences.dart';

/// In-memory session cache for JWT token and user identifier so repositories
/// do not repeatedly invoke `SharedPreferences.getInstance()` on every API call.
class AuthSessionCache {
  AuthSessionCache._();

  static final AuthSessionCache instance = AuthSessionCache._();

  String? _token;
  String? _userId;
  bool? _persistSession;

  bool? get shouldPersistSession => _persistSession;

  Future<String?> getToken() async {
    if (_token != null && _token!.isNotEmpty) return _token;
    if (_persistSession == false) return null;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('auth_token') ?? prefs.getString('jwt_token');
    if (raw != null && raw.isNotEmpty) {
      _token = raw;
    }
    return _token;
  }

  Future<String> getUserId() async {
    if (_userId != null && _userId!.isNotEmpty) return _userId!;
    if (_persistSession == false) return '';
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('user_id') ??
        prefs.getString('auth_user_id') ??
        prefs.getString('id_user') ??
        prefs.getString('id_student') ??
        prefs.getString('auth_user') ??
        '';
    if (raw.isNotEmpty) {
      _userId = raw;
    }
    return raw;
  }

  void setSession({String? token, String? userId, bool? persistSession}) {
    if (token != null) {
      _token = token.isNotEmpty ? token : null;
    }
    if (userId != null) {
      _userId = userId.isNotEmpty ? userId : null;
    }
    if (persistSession != null) {
      _persistSession = persistSession;
    }
  }

  /// Stores active session in memory and persists credentials to [prefs]
  /// only when [rememberMe] is enabled.
  Future<void> applyLoginPersistence({
    required SharedPreferences prefs,
    required String email,
    required String token,
    required String userName,
    required String userId,
    required bool rememberMe,
  }) async {
    setSession(token: token, userId: userId, persistSession: rememberMe);
    await prefs.setBool('remember_me', rememberMe);
    if (rememberMe) {
      await prefs.setBool('is_logged_in', true);
      await prefs.setString('auth_token', token);
      await prefs.setString('auth_user', userName);
      await prefs.setString('remembered_email', email);
      if (userId.isNotEmpty) {
        await prefs.setString('auth_user_id', userId);
      } else {
        await prefs.remove('auth_user_id');
      }
    } else {
      await prefs.setBool('is_logged_in', false);
      await prefs.remove('auth_token');
      await prefs.remove('jwt_token');
      await prefs.remove('auth_user');
      await prefs.remove('auth_user_id');
      await prefs.remove('remembered_email');
    }
  }

  void clear() {
    _token = null;
    _userId = null;
    _persistSession = null;
  }
}
