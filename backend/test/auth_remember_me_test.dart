import 'dart:convert';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'package:backend/config/db.dart';
import 'package:backend/controllers/auth/auth_controller.dart';

void main() {
  final runId = DateTime.now().millisecondsSinceEpoch;
  final testEmail = 'remember_me_$runId@example.com';
  const password = 'Password123';
  final createdUserIds = <String>[];

  Request postJson(String path, Map<String, dynamic> body) {
    return Request(
      'POST',
      Uri.parse('http://localhost:3000$path'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
  }

  setUpAll(() async {
    Database.init();
    Database.getPool();

    final regRes = await AuthController.register(
      postJson('/api/auth/register', {
        'name': 'Remember Me Tester',
        'email': testEmail,
        'password': password,
      }),
    );
    expect(regRes.statusCode, equals(201));
    final regJson = jsonDecode(await regRes.readAsString()) as Map<String, dynamic>;
    final idUser = (regJson['idUser'] ?? regJson['idStudent'])?.toString();
    if (idUser != null && idUser.isNotEmpty) {
      createdUserIds.add(idUser);
    }
  });

  tearDownAll(() async {
    for (final id in createdUserIds) {
      await Database.query(
        'DELETE FROM user_preferences WHERE id_user = :id',
        {'id': id},
      );
      await Database.query(
        'DELETE FROM users WHERE id_user = :id',
        {'id': id},
      );
    }
    await Database.close();
  });

  test('AuthController.login issues 30-day JWT when rememberMe=true and 1-day JWT when false', () async {
    final shortRes = await AuthController.login(
      postJson('/api/auth/login', {
        'email': testEmail,
        'password': password,
        'rememberMe': false,
      }),
    );
    expect(shortRes.statusCode, equals(200));
    final shortJson = jsonDecode(await shortRes.readAsString()) as Map<String, dynamic>;
    expect(shortJson['rememberMe'], isFalse);

    final shortJwt = JWT.verify(
      shortJson['token'] as String,
      SecretKey(Database.jwtSecret),
    );
    final shortPayload = shortJwt.payload as Map<String, dynamic>;
    final shortTtl = (shortPayload['exp'] as int) - (shortPayload['iat'] as int);
    expect(shortTtl, equals(const Duration(days: 1).inSeconds));

    final longRes = await AuthController.login(
      postJson('/api/auth/login', {
        'email': testEmail,
        'password': password,
        'rememberMe': true,
      }),
    );
    expect(longRes.statusCode, equals(200));
    final longJson = jsonDecode(await longRes.readAsString()) as Map<String, dynamic>;
    expect(longJson['rememberMe'], isTrue);

    final longJwt = JWT.verify(
      longJson['token'] as String,
      SecretKey(Database.jwtSecret),
    );
    final longPayload = longJwt.payload as Map<String, dynamic>;
    final longTtl = (longPayload['exp'] as int) - (longPayload['iat'] as int);
    expect(longTtl, equals(const Duration(days: 30).inSeconds));
  });
}

