import 'package:shared_preferences/shared_preferences.dart';

/// In-memory session cache for JWT token and user identifier so repositories
/// do not repeatedly invoke `SharedPreferences.getInstance()` on every API call.
class AuthSessionCache {
  AuthSessionCache._();

  static final AuthSessionCache instance = AuthSessionCache._();

  String? _token;
  String? _userId;

  Future<String?> getToken() async {
    if (_token != null && _token!.isNotEmpty) return _token;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('auth_token') ?? prefs.getString('jwt_token');
    if (raw != null && raw.isNotEmpty) {
      _token = raw;
    }
    return _token;
  }

  Future<String> getUserId() async {
    if (_userId != null && _userId!.isNotEmpty) return _userId!;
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

  void setSession({String? token, String? userId}) {
    if (token != null) {
      _token = token.isNotEmpty ? token : null;
    }
    if (userId != null) {
      _userId = userId.isNotEmpty ? userId : null;
    }
  }

  void clear() {
    _token = null;
    _userId = null;
  }
}
