import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:uuid/uuid.dart';
import '../../config/db.dart';
import '../../models/auth/user_model.dart';

class AuthController {
  static const _uuid = Uuid();
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const _jsonHeaders = {'Content-Type': 'application/json'};

  // POST /api/auth/login
  static Future<Response> login(Request req) async {
    try {
      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final rawIdentifier = decoded['identifier'] ??
          decoded['email'] ??
          decoded['username'] ??
          decoded['name'];
      final identifier = rawIdentifier is String ? rawIdentifier : null;
      final password = decoded['password'] as String?;
      final rawRemember = decoded['rememberMe'] ?? decoded['remember_me'];
      final rememberMe =
          rawRemember == true || rawRemember == 1 || rawRemember == 'true';

      if (identifier == null ||
          identifier.trim().isEmpty ||
          password == null ||
          password.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Username/email dan password wajib diisi.',
          }),
          headers: _jsonHeaders,
        );
      }

      final candidates = await UserModel.findByEmailOrName(identifier);
      UserModel? user;
      for (final candidate in candidates) {
        final hash = candidate.passwordHash;
        if (hash != null && BCrypt.checkpw(password, hash)) {
          user = candidate;
          break;
        }
      }
      if (user == null) {
        return Response(
          401,
          body: jsonEncode({
            'status': 'error',
            'message': 'Username/email atau password salah.',
          }),
          headers: _jsonHeaders,
        );
      }

      // Generate JWT
      final jwt = JWT({
        'idUser': user.idUser,
        'idStudent': user.idUser, // backward compatibility
        'email': user.email,
        'name': user.name,
      });

      final token = jwt.sign(
        SecretKey(Database.jwtSecret),
        expiresIn:
            rememberMe ? const Duration(days: 30) : const Duration(days: 1),
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Login berhasil.',
          'rememberMe': rememberMe,
          'token': token,
          'user': user.toJson(),
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] Login error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Terjadi kesalahan pada server saat login.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // POST /api/auth/register
  static Future<Response> register(Request req) async {
    try {
      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final name = decoded['name'] as String?;
      final email = decoded['email'] as String?;
      final password = decoded['password'] as String?;

      if (name == null ||
          name.trim().isEmpty ||
          email == null ||
          email.trim().isEmpty ||
          password == null ||
          password.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Semua field wajib diisi (name, email, password).',
          }),
          headers: _jsonHeaders,
        );
      }

      final cleanName = name.trim();
      final cleanEmail = email.trim().toLowerCase();

      if (cleanName.length > 100) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Nama lengkap maksimal 100 karakter.',
          }),
          headers: _jsonHeaders,
        );
      }

      if (cleanEmail.length > 100 || !_emailRegex.hasMatch(cleanEmail)) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format email tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      if (password.length < 6) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Password minimal harus 6 karakter.',
          }),
          headers: _jsonHeaders,
        );
      }

      if (password.contains(RegExp(r'\s'))) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Password tidak boleh mengandung spasi.',
          }),
          headers: _jsonHeaders,
        );
      }

      final existing = await UserModel.findByEmail(cleanEmail);
      if (existing != null) {
        return Response(
          409,
          body: jsonEncode({
            'status': 'error',
            'message': 'Email sudah terdaftar.',
          }),
          headers: _jsonHeaders,
        );
      }

      final idUser = _uuid.v4();
      final passwordHash = BCrypt.hashpw(password, BCrypt.gensalt());

      await UserModel.create(
        idUser: idUser,
        name: cleanName,
        email: cleanEmail,
        passwordHash: passwordHash,
      );

      return Response(
        201,
        body: jsonEncode({
          'status': 'success',
          'message': 'Registrasi berhasil.',
          'idUser': idUser,
          'idStudent': idUser, // backward compatibility
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] Register error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Terjadi kesalahan pada server saat registrasi.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // GET /api/auth/me (Protected)
  static Future<Response> getMe(Request req) async {
    try {
      final userPayload =
          (req.context['user'] ?? req.context['student']) as Map<String, dynamic>?;
      if (userPayload == null) {
        return Response(
          401,
          body: jsonEncode({'status': 'error', 'message': 'Unauthorized'}),
          headers: _jsonHeaders,
        );
      }

      final idUser = (userPayload['idUser'] ?? userPayload['idStudent']) as String;
      final user = await UserModel.findById(idUser);

      if (user == null) {
        return Response.notFound(
          jsonEncode({'status': 'error', 'message': 'User tidak ditemukan.'}),
          headers: _jsonHeaders,
        );
      }

      return Response.ok(
        jsonEncode({'status': 'success', 'user': user.toJson()}),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] getMe error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal mengambil data pengguna.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // ─── PASSWORD RECOVERY (FORGOT -> VERIFY OTP -> RESET) ────────────────────

  static Future<String?> _findUserIdByDestination(String rawDestination) async {
    final trimmed = rawDestination.trim();
    if (trimmed.isEmpty) return null;

    final byEmail = await UserModel.findByEmail(trimmed.toLowerCase());
    if (byEmail != null) return byEmail.idUser;

    final hasPhoneColRes = await Database.query(
      '''
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'phone'
      LIMIT 1
      ''',
      {},
    );
    if (hasPhoneColRes.rows.isNotEmpty) {
      final normalizedDigits = trimmed.replaceAll(RegExp(r'[\s\-]'), '');
      final res = await Database.query(
        '''
        SELECT id_user FROM users
        WHERE phone IS NOT NULL
          AND (phone = :raw OR REPLACE(REPLACE(phone, ' ', ''), '-', '') = :digits)
        LIMIT 1
        ''',
        {'raw': trimmed, 'digits': normalizedDigits},
      );
      if (res.rows.isNotEmpty) {
        return res.rows.first.assoc()['id_user']?.toString();
      }
    }
    return null;
  }

  // POST /api/auth/forgot-password
  static Future<Response> forgotPassword(Request req) async {
    try {
      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final destination =
          (decoded['destination'] ?? decoded['email'] ?? decoded['phone'])
              ?.toString()
              .trim();
      if (destination == null || destination.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Email atau nomor telepon wajib diisi.',
          }),
          headers: _jsonHeaders,
        );
      }

      final idUser = await _findUserIdByDestination(destination);
      if (idUser == null) {
        // Generic success response prevents user enumeration
        return Response.ok(
          jsonEncode({
            'status': 'success',
            'message':
                'Jika akun terdaftar, kode OTP pemulihan telah dikirim.',
          }),
          headers: _jsonHeaders,
        );
      }

      final recentRes = await Database.query(
        '''
        SELECT created_at
        FROM password_reset_otps
        WHERE id_user = :idUser
          AND created_at > NOW() - INTERVAL '30 seconds'
        ORDER BY created_at DESC
        LIMIT 1
        ''',
        {'idUser': idUser},
      );
      if (recentRes.rows.isNotEmpty) {
        return Response(
          429,
          body: jsonEncode({
            'status': 'error',
            'message':
                'Mohon tunggu 30 detik sebelum meminta kode OTP baru.',
          }),
          headers: _jsonHeaders,
        );
      }

      final rng = math.Random.secure();
      final otp = (100000 + rng.nextInt(900000)).toString();
      final otpHash = BCrypt.hashpw(otp, BCrypt.gensalt());
      final idOtp = _uuid.v4();

      await Database.query(
        '''
        INSERT INTO password_reset_otps (
          id_otp, id_user, destination, otp_hash, expires_at, attempts, created_at
        )
        VALUES (
          :idOtp, :idUser, :destination, :otpHash, NOW() + INTERVAL '5 minutes', 0, NOW()
        )
        ''',
        {
          'idOtp': idOtp,
          'idUser': idUser,
          'destination': destination,
          'otpHash': otpHash,
        },
      );

      final isProduction =
          Platform.environment['APP_ENV']?.toLowerCase() == 'production';
      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Kode OTP pemulihan telah dikirim.',
          if (!isProduction) 'devOtp': otp,
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] forgotPassword error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal memproses permintaan pemulihan password.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // POST /api/auth/verify-otp
  static Future<Response> verifyOtp(Request req) async {
    try {
      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final destination =
          (decoded['destination'] ?? decoded['email'] ?? decoded['phone'])
              ?.toString()
              .trim();
      final otp = (decoded['otp'] ?? decoded['code'])?.toString().trim();

      if (destination == null ||
          destination.isEmpty ||
          otp == null ||
          otp.length != 6) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Tujuan dan kode OTP 6 digit wajib diisi.',
          }),
          headers: _jsonHeaders,
        );
      }

      final idUser = await _findUserIdByDestination(destination);
      if (idUser == null) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Kode OTP tidak valid atau sudah kedaluwarsa.',
          }),
          headers: _jsonHeaders,
        );
      }

      final otpRes = await Database.query(
        '''
        SELECT id_otp, otp_hash, attempts
        FROM password_reset_otps
        WHERE id_user = :idUser
          AND used_at IS NULL
          AND expires_at > NOW()
        ORDER BY created_at DESC
        LIMIT 1
        ''',
        {'idUser': idUser},
      );
      if (otpRes.rows.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Kode OTP tidak valid atau sudah kedaluwarsa.',
          }),
          headers: _jsonHeaders,
        );
      }

      final row = otpRes.rows.first.assoc();
      final idOtp = row['id_otp']?.toString() ?? '';
      final otpHash = row['otp_hash']?.toString() ?? '';
      final attempts = int.tryParse(row['attempts']?.toString() ?? '0') ?? 0;

      if (attempts >= 5) {
        return Response(
          429,
          body: jsonEncode({
            'status': 'error',
            'message':
                'Terlalu banyak percobaan OTP gagal. Silakan minta kode baru.',
          }),
          headers: _jsonHeaders,
        );
      }

      final isValid = BCrypt.checkpw(otp, otpHash);
      if (!isValid) {
        await Database.query(
          'UPDATE password_reset_otps SET attempts = attempts + 1 WHERE id_otp = :idOtp',
          {'idOtp': idOtp},
        );
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Kode OTP salah.',
          }),
          headers: _jsonHeaders,
        );
      }

      final resetJwt = JWT({
        'purpose': 'password_reset',
        'idUser': idUser,
        'idOtp': idOtp,
      });
      final resetToken = resetJwt.sign(
        SecretKey(Database.jwtSecret),
        expiresIn: const Duration(minutes: 10),
      );

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Kode OTP berhasil diverifikasi.',
          'resetToken': resetToken,
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] verifyOtp error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal memverifikasi kode OTP.',
        }),
        headers: _jsonHeaders,
      );
    }
  }

  // POST /api/auth/reset-password
  static Future<Response> resetPassword(Request req) async {
    try {
      final bodyText = await req.readAsString();
      if (bodyText.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Request body tidak boleh kosong',
          }),
          headers: _jsonHeaders,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map<String, dynamic>) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Format JSON tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final resetToken =
          (decoded['resetToken'] ?? decoded['reset_token'])?.toString().trim();
      final newPassword = (decoded['newPassword'] ??
              decoded['new_password'] ??
              decoded['password'])
          ?.toString();

      if (resetToken == null ||
          resetToken.isEmpty ||
          newPassword == null ||
          newPassword.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'resetToken dan newPassword wajib diisi.',
          }),
          headers: _jsonHeaders,
        );
      }

      if (newPassword.length < 6) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Password minimal harus 6 karakter.',
          }),
          headers: _jsonHeaders,
        );
      }
      if (newPassword.contains(RegExp(r'\s'))) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Password tidak boleh mengandung spasi.',
          }),
          headers: _jsonHeaders,
        );
      }

      final JWT verified;
      try {
        verified = JWT.verify(resetToken, SecretKey(Database.jwtSecret));
      } on JWTException {
        return Response(
          401,
          body: jsonEncode({
            'status': 'error',
            'message': 'Token reset password tidak valid atau kedaluwarsa.',
          }),
          headers: _jsonHeaders,
        );
      }

      final payload = verified.payload;
      if (payload is! Map || payload['purpose'] != 'password_reset') {
        return Response(
          401,
          body: jsonEncode({
            'status': 'error',
            'message': 'Token reset password tidak valid.',
          }),
          headers: _jsonHeaders,
        );
      }

      final idUser = payload['idUser']?.toString() ?? '';
      final idOtp = payload['idOtp']?.toString() ?? '';
      if (idUser.isEmpty || idOtp.isEmpty) {
        return Response(
          401,
          body: jsonEncode({
            'status': 'error',
            'message': 'Token reset password tidak lengkap.',
          }),
          headers: _jsonHeaders,
        );
      }

      final newHash = BCrypt.hashpw(newPassword, BCrypt.gensalt());
      final updated = await Database.transaction((tx) async {
        final otpCheck = await tx.query(
          '''
          SELECT id_otp
          FROM password_reset_otps
          WHERE id_otp = :idOtp
            AND id_user = :idUser
            AND used_at IS NULL
            AND expires_at > NOW()
          LIMIT 1
          ''',
          {'idOtp': idOtp, 'idUser': idUser},
        );
        if (otpCheck.rows.isEmpty) return false;

        await tx.query(
          'UPDATE password_reset_otps SET used_at = NOW() WHERE id_otp = :idOtp',
          {'idOtp': idOtp},
        );
        await tx.query(
          'UPDATE users SET password_hash = :newHash, updated_at = NOW() WHERE id_user = :idUser',
          {'idUser': idUser, 'newHash': newHash},
        );
        return true;
      });

      if (!updated) {
        return Response.badRequest(
          body: jsonEncode({
            'status': 'error',
            'message': 'Sesi OTP sudah digunakan atau kedaluwarsa.',
          }),
          headers: _jsonHeaders,
        );
      }

      return Response.ok(
        jsonEncode({
          'status': 'success',
          'message': 'Password berhasil diatur ulang. Silakan login kembali.',
        }),
        headers: _jsonHeaders,
      );
    } on FormatException {
      return Response.badRequest(
        body: jsonEncode({
          'status': 'error',
          'message': 'Format JSON tidak valid.',
        }),
        headers: _jsonHeaders,
      );
    } catch (e, stack) {
      print('[AUTH] resetPassword error: $e\n$stack');
      return Response.internalServerError(
        body: jsonEncode({
          'status': 'error',
          'message': 'Gagal mengatur ulang password.',
        }),
        headers: _jsonHeaders,
      );
    }
  }
}
