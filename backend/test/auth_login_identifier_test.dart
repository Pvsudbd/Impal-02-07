import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'package:backend/config/db.dart';
import 'package:backend/controllers/auth/auth_controller.dart';

void main() {
  final runId = DateTime.now().millisecondsSinceEpoch;
  final name = 'Login Name User $runId';
  final email = 'login_name_user_$runId@example.com';
  const password = 'Password123';

  final createdUserIds = <String>[];

  Request jsonRequest(String method, String path, {Object? body}) {
    return Request(
      method,
      Uri.parse('http://localhost:3000$path'),
      headers: const {'Content-Type': 'application/json'},
      body: body != null ? jsonEncode(body) : null,
    );
  }

  setUpAll(() async {
    Database.init();
    Database.getPool();

    final reg = await AuthController.register(
      jsonRequest('POST', '/api/auth/register', body: {
        'name': name,
        'email': email,
        'password': password,
      }),
    );
    expect(reg.statusCode, equals(201));
    final body = jsonDecode(await reg.readAsString()) as Map<String, dynamic>;
    createdUserIds.add(body['idUser'] as String);
  });

  tearDownAll(() async {
    try {
      for (final uid in createdUserIds) {
        await Database.query(
          'DELETE FROM user_preferences WHERE id_user = :uid',
          {'uid': uid},
        );
        await Database.query(
          'DELETE FROM users WHERE id_user = :uid',
          {'uid': uid},
        );
      }
    } finally {
      await Database.close();
    }
  });

  test('login succeeds using exact name via email field', () async {
    final res = await AuthController.login(
      jsonRequest('POST', '/api/auth/login', body: {
        'email': name,
        'password': password,
      }),
    );
    expect(res.statusCode, equals(200));

    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['status'], equals('success'));
    expect((body['token'] as String?)?.isNotEmpty, isTrue);
    final user = body['user'] as Map<String, dynamic>;
    expect(user['email'], equals(email));
    expect(user['name'], equals(name));
  });

  test('login succeeds using case-insensitive trimmed name via identifier field', () async {
    final res = await AuthController.login(
      jsonRequest('POST', '/api/auth/login', body: {
        'identifier': '  ${name.toUpperCase()}  ',
        'password': password,
      }),
    );
    expect(res.statusCode, equals(200));

    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['status'], equals('success'));
    expect((body['token'] as String?)?.isNotEmpty, isTrue);
  });

  test('login succeeds using email', () async {
    final res = await AuthController.login(
      jsonRequest('POST', '/api/auth/login', body: {
        'email': email,
        'password': password,
      }),
    );
    expect(res.statusCode, equals(200));

    final body = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(body['status'], equals('success'));
    expect((body['token'] as String?)?.isNotEmpty, isTrue);
  });

  test('login with name and wrong password returns 401', () async {
    final res = await AuthController.login(
      jsonRequest('POST', '/api/auth/login', body: {
        'email': name,
        'password': 'WrongPassword123',
      }),
    );
    expect(res.statusCode, equals(401));
  });
}
