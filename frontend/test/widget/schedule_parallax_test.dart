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
}
