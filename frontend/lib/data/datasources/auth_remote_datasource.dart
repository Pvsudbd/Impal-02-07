import '../../core/network/api_client.dart';

class AuthRemoteDatasource {
  /// Login — returns { token, user } atau throws Exception dengan pesan error
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    final response = await ApiClient.post(
      '/api/auth/login',
      {
        'email': email,
        'password': password,
        'rememberMe': rememberMe,
      },
    );

    if (response['status'] == 'success') {
      return response;
    } else {
      throw Exception(response['message'] ?? 'Login failed');
    }
  }

  /// Register — returns idUser atau throws Exception dengan pesan error
  static Future<String> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await ApiClient.post(
      '/api/auth/register',
      {
        'name': name,
        'email': email,
        'password': password,
      },
    );

    if (response['status'] == 'success') {
      return (response['idUser'] ?? response['idStudent'])?.toString() ?? '';
    } else {
      throw Exception(response['message'] ?? 'Registration failed');
    }
  }

  /// Requests a 6-digit recovery OTP for [destination] (email or phone).
  static Future<Map<String, dynamic>> forgotPassword({
    required String destination,
  }) async {
    final response = await ApiClient.post(
      '/api/auth/forgot-password',
      {'destination': destination},
    );
    if (response['status'] == 'success') {
      return response;
    }
    throw Exception(response['message'] ?? 'Failed to send recovery code');
  }

  /// Verifies 6-digit [otp] and returns short-lived `resetToken`.
  static Future<String> verifyOtp({
    required String destination,
    required String otp,
  }) async {
    final response = await ApiClient.post(
      '/api/auth/verify-otp',
      {'destination': destination, 'otp': otp},
    );
    if (response['status'] == 'success') {
      return (response['resetToken'] ?? '').toString();
    }
    throw Exception(response['message'] ?? 'Invalid or expired verification code');
  }

  /// Resets password using [resetToken] obtained from [verifyOtp].
  static Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    final response = await ApiClient.post(
      '/api/auth/reset-password',
      {'resetToken': resetToken, 'newPassword': newPassword},
    );
    if (response['status'] != 'success') {
      throw Exception(response['message'] ?? 'Failed to reset password');
    }
  }
}
