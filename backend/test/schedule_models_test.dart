import 'package:backend/models/agenda/course_schedule.dart';
import 'package:backend/models/agenda/personal_schedule.dart';
import 'package:test/test.dart';

void main() {
  group('CourseSchedule serialization', () {
    test('toJson includes computed date matching weekday instead of defaulting all courses to today', () {
      final course = CourseSchedule(
        agendaId: 'cs-1',
        idUser: 'user-1',
        title: 'Software Testing',
        startTime: DateTime(1970, 1, 1, 9, 30),
        endTime: DateTime(1970, 1, 1, 11, 30),
        agendaType: 'COURSE',
        idCourse: 'course-1',
        courseName: 'Software Testing',
        day: 'Senin',
        room: 'KTT B-106',
      );

      final json = course.toJson();
      expect(json['type'], equals('Lecture'));
      expect(json['date'], isNotNull);

      final parsed = DateTime.parse(json['date'] as String);
      expect(parsed.weekday, equals(DateTime.monday));
    });
  });

  group('PersonalSchedule serialization', () {
    test('toJson preserves External type even when location mentions zoom, meet, or team', () {
      final externalWithZoom = PersonalSchedule(
        agendaId: 'ps-1',
        idUser: 'user-1',
        title: 'Public Seminar',
        startTime: DateTime(1970, 1, 1, 13, 0),
        endTime: DateTime(1970, 1, 1, 15, 0),
        agendaType: 'PERSONAL',
        date: DateTime(2026, 11, 27),
        category: 'External',
        location: 'https://zoom.us/j/123456',
        notes: 'Tech talk',
      );

      final json = externalWithZoom.toJson();
      expect(json['type'], equals('External'));
      expect(json['meetingUrl'], equals('https://zoom.us/j/123456'));
    });

    test('toJson keeps Meeting type when category is Meeting', () {
      final meeting = PersonalSchedule(
        agendaId: 'ps-2',
        idUser: 'user-1',
        title: 'Team Sync',
        startTime: DateTime(1970, 1, 1, 19, 0),
        endTime: DateTime(1970, 1, 1, 20, 0),
        agendaType: 'PERSONAL',
        date: DateTime(2026, 11, 27),
        category: 'Meeting',
        location: 'Discord',
      );

      final json = meeting.toJson();
      expect(json['type'], equals('Meeting'));
    });
  });
}

