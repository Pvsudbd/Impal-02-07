import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_parallax_scroll.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_model.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_repository.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/schedule_page.dart';

void main() {
  testWidgets(
    'ScheduleContentView uses HomeParallaxScroll with ScheduleOverviewSummary and category filter',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = ScheduleRepository();
      final now = DateTime.now();
      repo.schedulesNotifier.value = [
        ScheduleModel(
          id: 'lec-1',
          title: 'Software Testing Lecture',
          date: now,
          timeStart: '08:00',
          timeEnd: '10:00',
          type: 'lecture',
          course: 'IMPAL',
          location: 'TULT 05.01',
        ),
        ScheduleModel(
          id: 'meet-1',
          title: 'Sprint Sync Meeting',
          date: now,
          timeStart: '13:00',
          timeEnd: '14:00',
          type: 'meeting',
          teamName: 'Team Alpha',
        ),
        ScheduleModel(
          id: 'ext-1',
          title: 'Tech Seminar External',
          date: now,
          timeStart: '16:00',
          timeEnd: '17:30',
          type: 'external',
          location: 'Auditorium',
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ScheduleContentView(userName: 'Jarvis'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(HomeParallaxScroll), findsOneWidget);
      expect(
        find.byKey(const ValueKey('schedule_overview_parallax_layer')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('schedule_list_foreground_sheet')),
        findsOneWidget,
      );
      expect(find.text('Schedule Overview'), findsOneWidget);
      expect(find.text('Lecture'), findsOneWidget);
      expect(find.text('Meeting'), findsOneWidget);
      expect(find.text('External'), findsOneWidget);

      expect(find.text('Software Testing Lecture'), findsOneWidget);
      expect(find.text('Sprint Sync Meeting'), findsOneWidget);
      expect(find.text('Tech Seminar External'), findsOneWidget);

      // Tap Lecture summary card to filter only Lecture schedules
      await tester.tap(find.text('Lecture'));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Software Testing Lecture'), findsOneWidget);
      expect(find.text('Sprint Sync Meeting'), findsNothing);
      expect(find.text('Tech Seminar External'), findsNothing);

      // Tap Lecture again to clear filter
      await tester.tap(find.text('Lecture'));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Software Testing Lecture'), findsOneWidget);
      expect(find.text('Sprint Sync Meeting'), findsOneWidget);
      expect(find.text('Tech Seminar External'), findsOneWidget);
    },
  );

  testWidgets(
    'ScheduleContentView shows Today at top in All, Weekly projections in Weekly, and past items in Past',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = ScheduleRepository();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final tomorrow = today.add(const Duration(days: 1));
      final lastWeekSameDay = today.subtract(const Duration(days: 7));

      repo.schedulesNotifier.value = [
        ScheduleModel(
          id: 'past-1',
          title: 'Old One-Off Event',
          date: yesterday,
          timeStart: '09:00',
          timeEnd: '10:00',
          type: 'external',
        ),
        ScheduleModel(
          id: 'today-1',
          title: 'Today Standup',
          date: today,
          timeStart: '10:00',
          timeEnd: '11:00',
          type: 'meeting',
        ),
        ScheduleModel(
          id: 'future-1',
          title: 'Tomorrow Workshop',
          date: tomorrow,
          timeStart: '14:00',
          timeEnd: '15:00',
          type: 'external',
        ),
        ScheduleModel(
          id: 'weekly-1',
          title: 'Weekly Algorithm Class',
          date: lastWeekSameDay,
          timeStart: '08:00',
          timeEnd: '10:00',
          type: 'lecture',
          repeat: true,
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ScheduleContentView(userName: 'Jarvis'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // All tab: Today at top, Tomorrow below, Weekly projected onto Today, Past hidden
      expect(find.text('Today Standup'), findsOneWidget);
      expect(find.text('Weekly Algorithm Class'), findsWidgets);
      expect(find.text('Tomorrow Workshop'), findsOneWidget);
      expect(find.text('Old One-Off Event'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Today Standup')).dy <
            tester.getTopLeft(find.text('Tomorrow Workshop')).dy,
        isTrue,
      );

      // Switch to Weekly tab
      await tester.tap(find.text('Weekly'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Weekly Algorithm Class'), findsOneWidget);
      expect(find.text('Today Standup'), findsNothing);
      expect(find.text('Old One-Off Event'), findsNothing);

      // Switch to Past tab
      await tester.tap(find.text('Past'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Old One-Off Event'), findsOneWidget);
      expect(find.text('Today Standup'), findsNothing);
      expect(find.text('Weekly Algorithm Class'), findsNothing);
    },
  );
}
