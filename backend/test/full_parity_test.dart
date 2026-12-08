import 'dart:convert';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'package:backend/config/db.dart';
import 'package:backend/controllers/agenda/agenda_controller.dart';
import 'package:backend/controllers/auth/auth_controller.dart';
import 'package:backend/controllers/course/course_controller.dart';
import 'package:backend/controllers/group/group_controller.dart';
import 'package:backend/controllers/notifications/notification_controller.dart';
import 'package:backend/controllers/profile/profile_controller.dart';
import 'package:backend/controllers/smart_priority/smart_priority_controller.dart';
import 'package:backend/controllers/task/task_controller.dart';
import 'package:backend/middleware/auth/auth_middleware.dart';

void main() {
  final runId = DateTime.now().millisecondsSinceEpoch;
  final primaryEmail = 'parity_user_$runId@example.com';
  final outsiderEmail = 'parity_outsider_$runId@example.com';
  const password = 'Password123';

  final createdUserIds = <String>[];
  final createdGroupIds = <String>[];
  final createdCourseIds = <String>[];

  late String primaryUserId;
  late String primaryToken;
  late String outsiderToken;

  Request jsonRequest(
    String method,
    String path, {
    Object? body,
    String? token,
  }) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null) {
      headers['authorization'] = 'Bearer $token';
    }
    return Request(
      method,
      Uri.parse('http://localhost:3000$path'),
      headers: headers,
      body: body != null ? jsonEncode(body) : null,
    );
  }

  Future<Response> authed(Handler handler, Request req) async {
    return await checkAuthMiddleware()(handler)(req);
  }

  setUpAll(() async {
    Database.init();
    Database.getPool();

    Future<(String, String)> regAndLogin(String name, String email) async {
      final reg = await AuthController.register(
        jsonRequest('POST', '/api/auth/register', body: {
          'name': name,
          'email': email,
          'password': password,
        }),
      );
      expect(reg.statusCode, equals(201));
      final uid = (jsonDecode(await reg.readAsString()) as Map<String, dynamic>)['idUser'] as String;
      createdUserIds.add(uid);

      final login = await AuthController.login(
        jsonRequest('POST', '/api/auth/login', body: {
          'email': email,
          'password': password,
        }),
      );
      expect(login.statusCode, equals(200));
      final tok = (jsonDecode(await login.readAsString()) as Map<String, dynamic>)['token'] as String;
      return (uid, tok);
    }

    (primaryUserId, primaryToken) = await regAndLogin('Parity User', primaryEmail);
    (_, outsiderToken) = await regAndLogin('Parity Outsider', outsiderEmail);
  });

  tearDownAll(() async {
    try {
      for (final gid in createdGroupIds) {
        await Database.query('DELETE FROM group_tags WHERE id_group = :gid', {'gid': gid});
        await Database.query(
          'DELETE FROM group_sub_task WHERE id_group_task IN (SELECT id_group_task FROM group_task WHERE id_group = :gid)',
          {'gid': gid},
        );
        await Database.query('DELETE FROM group_task WHERE id_group = :gid', {'gid': gid});
        await Database.query('DELETE FROM group_milestone WHERE id_group = :gid', {'gid': gid});
        await Database.query('DELETE FROM meeting_schedule WHERE id_group = :gid', {'gid': gid});
        await Database.query('DELETE FROM group_member WHERE id_group = :gid', {'gid': gid});
        await Database.query('DELETE FROM "groups" WHERE id_group = :gid', {'gid': gid});
      }
      for (final cid in createdCourseIds) {
        await Database.query('DELETE FROM course_schedule WHERE id_course = :cid', {'cid': cid});
        await Database.query('DELETE FROM task WHERE id_course = :cid', {'cid': cid});
        await Database.query('DELETE FROM course WHERE id_course = :cid', {'cid': cid});
      }
      for (final uid in createdUserIds) {
        await Database.query('DELETE FROM password_reset_otps WHERE id_user = :uid', {'uid': uid});
        await Database.query('DELETE FROM notification WHERE id_user = :uid', {'uid': uid});
        await Database.query('DELETE FROM task WHERE id_user = :uid', {'uid': uid});
        await Database.query(
          'DELETE FROM course_schedule WHERE id_agenda IN (SELECT id_agenda FROM agenda WHERE id_user = :uid)',
          {'uid': uid},
        );
        await Database.query(
          'DELETE FROM personal_schedule WHERE id_agenda IN (SELECT id_agenda FROM agenda WHERE id_user = :uid)',
          {'uid': uid},
        );
        await Database.query('DELETE FROM agenda WHERE id_user = :uid', {'uid': uid});
        await Database.query('DELETE FROM user_preferences WHERE id_user = :uid', {'uid': uid});
        await Database.query('DELETE FROM users WHERE id_user = :uid', {'uid': uid});
      }
    } finally {
      await Database.close();
    }
  });

  group('Stage 1–5 Full FE/BE Parity Integration Tests', () {
    test('Smart Priority merges personal tasks & assigned group tasks + recalculates', () async {
      final now = DateTime.now().toUtc();
      final pTaskRes = await authed(
        TaskController.createTask,
        jsonRequest(
          'POST',
          '/api/tasks',
          token: primaryToken,
          body: {
            'title': 'Personal Critical Essay',
            'deadline': now.add(const Duration(hours: 12)).toIso8601String(),
            'gradeWeight': 40,
            'isFuzzyAuto': true,
            'isAlertEnabled': false,
          },
        ),
      );
      expect(pTaskRes.statusCode, equals(201));
      final pTaskJson = (jsonDecode(await pTaskRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(pTaskJson['isAlertEnabled'], isFalse);

      final grpRes = await authed(
        GroupController.createGroup,
        jsonRequest(
          'POST',
          '/api/groups',
          token: primaryToken,
          body: {
            'groupName': 'Parity Smart Group $runId',
            'description': 'Integration team',
          },
        ),
      );
      expect(grpRes.statusCode, equals(201));
      final grpData = (jsonDecode(await grpRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      final idGroup = grpData['idGroup'] as String;
      createdGroupIds.add(idGroup);

      final gtRes = await authed(
        (r) => GroupController.createGroupTask(r, idGroup),
        jsonRequest(
          'POST',
          '/api/groups/$idGroup/tasks',
          token: primaryToken,
          body: {
            'title': 'Assigned Team Architecture Doc',
            'deadline': now.add(const Duration(days: 2)).toIso8601String(),
            'gradeWeight': 50,
            'isFuzzyAuto': true,
            'idAssignedTo': primaryUserId,
            'isAlertEnabled': false,
            'rubricComponentId': 'comp_1',
            'rubricComponentName': 'Tubes Tahap 2',
          },
        ),
      );
      expect(gtRes.statusCode, equals(201));
      final gtData = (jsonDecode(await gtRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(gtData['isAlertEnabled'], isFalse);
      expect(gtData['rubricComponentId'], equals('comp_1'));
      expect(gtData['rubricComponentName'], equals('Tubes Tahap 2'));

      final spRes = await authed(
        SmartPriorityController.getSmartPriority,
        jsonRequest('GET', '/api/smart-priority', token: primaryToken),
      );
      expect(spRes.statusCode, equals(200));
      final spBody = jsonDecode(await spRes.readAsString()) as Map<String, dynamic>;
      final items = (spBody['data'] as List).cast<Map<String, dynamic>>();

      expect(items.any((i) => i['source'] == 'personal' && i['title'] == 'Personal Critical Essay'), isTrue);
      expect(items.any((i) => i['source'] == 'team' && i['title'] == 'Assigned Team Architecture Doc'), isTrue);
      for (final item in items) {
        expect(item['firedRules'], isA<List>());
        expect((item['score'] as num) > 0, isTrue);
      }

      final recalcRes = await authed(
        SmartPriorityController.recalculateAll,
        jsonRequest('POST', '/api/smart-priority/recalculate', token: primaryToken),
      );
      expect(recalcRes.statusCode, equals(200));
    });

    test('Course Rubrics CRUD enforces 100% weight cap & duplicate checks', () async {
      final courseRes = await authed(
        CourseController.createCourse,
        jsonRequest(
          'POST',
          '/api/courses',
          token: primaryToken,
          body: {
            'courseName': 'RPL Terapan $runId',
            'credits': 3,
            'components': [
              {'id': 'c_uts', 'name': 'UTS', 'weightPercent': 40},
            ],
          },
        ),
      );
      expect(courseRes.statusCode, equals(201));
      final courseData = (jsonDecode(await courseRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      final idCourse = courseData['idCourse'] as String;
      createdCourseIds.add(idCourse);

      final getRubricRes = await authed(
        (r) => CourseController.getRubrics(r, idCourse),
        jsonRequest('GET', '/api/courses/$idCourse/rubrics', token: primaryToken),
      );
      expect(getRubricRes.statusCode, equals(200));
      final initialList = ((jsonDecode(await getRubricRes.readAsString()) as Map<String, dynamic>)['data'] as List);
      expect(initialList.length, equals(1));

      final addOkRes = await authed(
        (r) => CourseController.addRubricComponent(r, idCourse),
        jsonRequest(
          'POST',
          '/api/courses/$idCourse/rubrics',
          token: primaryToken,
          body: {'id': 'c_uas', 'name': 'UAS', 'weightPercent': 50},
        ),
      );
      expect(addOkRes.statusCode, equals(201));

      final dupRes = await authed(
        (r) => CourseController.addRubricComponent(r, idCourse),
        jsonRequest(
          'POST',
          '/api/courses/$idCourse/rubrics',
          token: primaryToken,
          body: {'name': 'uts', 'weightPercent': 10},
        ),
      );
      expect(dupRes.statusCode, equals(409));

      final exceedRes = await authed(
        (r) => CourseController.addRubricComponent(r, idCourse),
        jsonRequest(
          'POST',
          '/api/courses/$idCourse/rubrics',
          token: primaryToken,
          body: {'name': 'Tubes Extra', 'weightPercent': 20},
        ),
      );
      expect(exceedRes.statusCode, equals(400));

      final updRes = await authed(
        (r) => CourseController.updateRubricComponent(r, idCourse, 'c_uas'),
        jsonRequest(
          'PUT',
          '/api/courses/$idCourse/rubrics/c_uas',
          token: primaryToken,
          body: {'name': 'UAS Final', 'weightPercent': 60},
        ),
      );
      expect(updRes.statusCode, equals(200));

      final delRes = await authed(
        (r) => CourseController.deleteRubricComponent(r, idCourse, 'c_uts'),
        jsonRequest('DELETE', '/api/courses/$idCourse/rubrics/c_uts', token: primaryToken),
      );
      expect(delRes.statusCode, equals(200));
    });

    test('Group lookup by inviteCode + Team Tags CRUD + BOLA protection', () async {
      final grpRes = await authed(
        GroupController.createGroup,
        jsonRequest(
          'POST',
          '/api/groups',
          token: primaryToken,
          body: {'groupName': 'Tag Team $runId'},
        ),
      );
      expect(grpRes.statusCode, equals(201));
      final grpData = (jsonDecode(await grpRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      final idGroup = grpData['idGroup'] as String;
      final inviteCode = grpData['inviteCode'] as String;
      createdGroupIds.add(idGroup);

      final lookupMember = await authed(
        GroupController.lookupGroup,
        jsonRequest('GET', '/api/groups/lookup?inviteCode=$inviteCode', token: primaryToken),
      );
      expect(lookupMember.statusCode, equals(200));
      final lookupMemberData = (jsonDecode(await lookupMember.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(lookupMemberData['alreadyJoined'], isTrue);

      final lookupOutsider = await authed(
        GroupController.lookupGroup,
        jsonRequest('GET', '/api/groups/lookup?inviteCode=$inviteCode', token: outsiderToken),
      );
      expect(lookupOutsider.statusCode, equals(200));
      final lookupOutsiderData = (jsonDecode(await lookupOutsider.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(lookupOutsiderData['alreadyJoined'], isFalse);

      final tagCreate = await authed(
        (r) => GroupController.createGroupTag(r, idGroup),
        jsonRequest(
          'POST',
          '/api/groups/$idGroup/tags',
          token: primaryToken,
          body: {
            'id': 'tt_$runId',
            'label': 'Sprint-1',
            'backgroundColor': 0xFFE8EDFF,
            'textColor': 0xFF335CFF,
          },
        ),
      );
      expect(tagCreate.statusCode, equals(201));

      final tagDup = await authed(
        (r) => GroupController.createGroupTag(r, idGroup),
        jsonRequest(
          'POST',
          '/api/groups/$idGroup/tags',
          token: primaryToken,
          body: {'label': 'sprint-1'},
        ),
      );
      expect(tagDup.statusCode, equals(409));

      final tagBola = await authed(
        (r) => GroupController.listGroupTags(r, idGroup),
        jsonRequest('GET', '/api/groups/$idGroup/tags', token: outsiderToken),
      );
      expect(tagBola.statusCode, equals(403));

      final tagList = await authed(
        (r) => GroupController.listGroupTags(r, idGroup),
        jsonRequest('GET', '/api/groups/$idGroup/tags', token: primaryToken),
      );
      expect(tagList.statusCode, equals(200));
      expect(((jsonDecode(await tagList.readAsString()) as Map<String, dynamic>)['data'] as List).length, equals(1));

      final tagDel = await authed(
        (r) => GroupController.deleteGroupTag(r, idGroup, 'tt_$runId'),
        jsonRequest('DELETE', '/api/groups/$idGroup/tags/tt_$runId', token: primaryToken),
      );
      expect(tagDel.statusCode, equals(200));
    });

    test('Schedule repeat (is_repeat) & Personal Task rubric metadata persist cleanly', () async {
      final createPers = await authed(
        AgendaController.createAgenda,
        jsonRequest(
          'POST',
          '/api/agenda',
          token: primaryToken,
          body: {
            'title': 'Weekly Sync',
            'type': 'External',
            'agendaType': 'PERSONAL',
            'timeStart': '10:00',
            'timeEnd': '11:00',
            'date': '2026-12-10',
            'category': 'External',
            'repeat': true,
          },
        ),
      );
      expect(createPers.statusCode, equals(201));
      final persData = (jsonDecode(await createPers.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      final idAgenda = persData['id'] as String;
      expect(persData['repeat'], isTrue);
      expect(persData['is_repeat'], isTrue);

      final updPers = await authed(
        (r) => AgendaController.updateAgenda(r, idAgenda),
        jsonRequest(
          'PUT',
          '/api/agenda/$idAgenda',
          token: primaryToken,
          body: {'repeat': false},
        ),
      );
      expect(updPers.statusCode, equals(200));
      final updPersData = (jsonDecode(await updPers.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(updPersData['repeat'], isFalse);

      final createTaskRes = await authed(
        TaskController.createTask,
        jsonRequest(
          'POST',
          '/api/tasks',
          token: primaryToken,
          body: {
            'title': 'Rubric Linked Task',
            'deadline': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
            'gradeWeight': 30,
            'rubricCourseId': 'rc_1',
            'rubricComponentId': 'comp_uts',
            'rubricComponentName': 'UTS',
          },
        ),
      );
      expect(createTaskRes.statusCode, equals(201));
      final taskData = (jsonDecode(await createTaskRes.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(taskData['rubricCourseId'], equals('rc_1'));
      expect(taskData['rubricComponentId'], equals('comp_uts'));
      expect(taskData['rubricComponentName'], equals('UTS'));
    });

    test('Extended Profile (phone, bio, avatar, stats) & Change Password work E2E', () async {
      final updProf = await authed(
        ProfileController.updateProfile,
        jsonRequest(
          'PUT',
          '/api/profile',
          token: primaryToken,
          body: {
            'name': 'Parity User Updated',
            'phone': '+6281234567890',
            'bio': 'Backend & Flutter parity check.',
          },
        ),
      );
      expect(updProf.statusCode, equals(200));
      final profData = (jsonDecode(await updProf.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(profData['phone'], equals('+6281234567890'));
      expect(profData['bio'], equals('Backend & Flutter parity check.'));
      expect((profData['statistics'] as Map).containsKey('sksCount'), isTrue);
      expect((profData['statistics'] as Map).containsKey('onTimeRatePercent'), isTrue);

      final putAvatar = await authed(
        ProfileController.updateAvatar,
        jsonRequest(
          'PUT',
          '/api/profile/avatar',
          token: primaryToken,
          body: {'avatarUrl': 'https://example.com/avatar.png'},
        ),
      );
      expect(putAvatar.statusCode, equals(200));
      expect(
        ((jsonDecode(await putAvatar.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>)['avatarUrl'],
        equals('https://example.com/avatar.png'),
      );

      final delAvatar = await authed(
        ProfileController.deleteAvatar,
        jsonRequest('DELETE', '/api/profile/avatar', token: primaryToken),
      );
      expect(delAvatar.statusCode, equals(200));
      expect(
        ((jsonDecode(await delAvatar.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>)['avatarUrl'],
        isNull,
      );

      final badPwd = await authed(
        ProfileController.changePassword,
        jsonRequest(
          'PUT',
          '/api/profile/password',
          token: primaryToken,
          body: {'currentPassword': 'WrongPassword', 'newPassword': 'NewPassword123'},
        ),
      );
      expect(badPwd.statusCode, isNot(equals(200)));

      final okPwd = await authed(
        ProfileController.changePassword,
        jsonRequest(
          'PUT',
          '/api/profile/password',
          token: primaryToken,
          body: {'currentPassword': password, 'newPassword': 'Password456'},
        ),
      );
      expect(okPwd.statusCode, equals(200));
    });

    test('Auth Recovery OTP flow resets password & rejects OTP reuse', () async {
      final forgotRes = await AuthController.forgotPassword(
        jsonRequest('POST', '/api/auth/forgot-password', body: {'destination': primaryEmail}),
      );
      expect(forgotRes.statusCode, equals(200));
      final devOtp = (jsonDecode(await forgotRes.readAsString()) as Map<String, dynamic>)['devOtp'] as String?;
      expect(devOtp, isNotNull);
      expect(devOtp!.length, equals(6));

      final badVerify = await AuthController.verifyOtp(
        jsonRequest('POST', '/api/auth/verify-otp', body: {'destination': primaryEmail, 'otp': '000000'}),
      );
      expect(badVerify.statusCode, equals(400));

      final okVerify = await AuthController.verifyOtp(
        jsonRequest('POST', '/api/auth/verify-otp', body: {'destination': primaryEmail, 'otp': devOtp}),
      );
      expect(okVerify.statusCode, equals(200));
      final resetToken = (jsonDecode(await okVerify.readAsString()) as Map<String, dynamic>)['resetToken'] as String;

      final resetRes = await AuthController.resetPassword(
        jsonRequest('POST', '/api/auth/reset-password', body: {
          'resetToken': resetToken,
          'newPassword': 'RecoveredPassword789',
        }),
      );
      expect(resetRes.statusCode, equals(200));

      final loginNew = await AuthController.login(
        jsonRequest('POST', '/api/auth/login', body: {
          'email': primaryEmail,
          'password': 'RecoveredPassword789',
        }),
      );
      expect(loginNew.statusCode, equals(200));

      final reuseRes = await AuthController.resetPassword(
        jsonRequest('POST', '/api/auth/reset-password', body: {
          'resetToken': resetToken,
          'newPassword': 'AnotherPassword999',
        }),
      );
      expect(reuseRes.statusCode, equals(400));
    });

    test('Notifications integer is_read compatibility works end-to-end', () async {
      final createNotif = await authed(
        NotificationController.createOrSyncNotifications,
        jsonRequest(
          'POST',
          '/api/notifications/sync',
          token: primaryToken,
          body: {
            'items': [
              {
                'id': 'notif_$runId',
                'category': 'task_deadline',
                'category_label': 'Task',
                'status_tag': 'Urgent',
                'title': 'Parity Notification',
                'description': 'Testing integer is_read',
                'action_label': 'View Task',
                'action_type': 'task',
                'target_id': 'task_$runId',
              },
            ],
          },
        ),
      );
      expect(createNotif.statusCode, anyOf(equals(200), equals(201)));

      final listBefore = await authed(
        NotificationController.getNotifications,
        jsonRequest('GET', '/api/notifications', token: primaryToken),
      );
      expect(listBefore.statusCode, equals(200));
      final beforeData = (jsonDecode(await listBefore.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect((beforeData['unread_count'] as int) >= 1, isTrue);

      final readAllRes = await authed(
        NotificationController.markAllAsRead,
        jsonRequest('PATCH', '/api/notifications/read-all', token: primaryToken),
      );
      expect(readAllRes.statusCode, equals(200));

      final listAfter = await authed(
        NotificationController.getNotifications,
        jsonRequest('GET', '/api/notifications', token: primaryToken),
      );
      expect(listAfter.statusCode, equals(200));
      final afterData = (jsonDecode(await listAfter.readAsString()) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(afterData['unread_count'], equals(0));
    });
  });
}
