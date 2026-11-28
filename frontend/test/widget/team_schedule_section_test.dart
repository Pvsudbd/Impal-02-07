import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_schedule_card.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_model.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_schedule_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TeamScheduleSection Card Width Tests', () {
    late ScheduleRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repository = ScheduleRepository();
      repository.init();
    });

    testWidgets('Multiple schedule cards in TeamScheduleSection use SnapPeek width to show neighbor',
        (tester) async {
      final testMeeting1 = ScheduleModel(
        id: 'team_meet_test_1',
        title: 'Weekly Standup IMPAL',
        type: 'Meeting',
        teamName: 'Kelompok IMPAL',
        location: 'Online / Google Meet',
        date: DateTime.now(),
        timeStart: '10:00',
        timeEnd: '11:00',
      );
      final testMeeting2 = ScheduleModel(
        id: 'team_meet_test_2',
        title: 'Sprint Planning IMPAL',
        type: 'Meeting',
        teamName: 'Kelompok IMPAL',
        location: 'Discord',
        date: DateTime.now(),
        timeStart: '15:00',
        timeEnd: '16:00',
      );
      await repository.addSchedule(testMeeting1);
      await repository.addSchedule(testMeeting2);

      tester.view.physicalSize = const Size(390 * 2.0, 844 * 2.0);
      tester.view.devicePixelRatio = 2.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TeamScheduleSection(
                isDashboard: true,
                teamName: 'Kelompok IMPAL',
                onActionTap: () {},
                onEditSchedule: (_) {},
                onDeleteSchedule: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Screen width: 390. Horizontal padding: 20 * 2 = 40 (availableWidth = 350).
      // When multiple schedules exist, SnapPeek sizes cards narrower (< 350) so
      // the neighboring schedule card visibly peeks on the right.
      final scheduleCardFinder = find.byType(ImpalScheduleCard);
      expect(scheduleCardFinder, findsAtLeastNWidgets(2));

      final firstCardSize = tester.getSize(scheduleCardFinder.first);
      final lastCardSize = tester.getSize(scheduleCardFinder.last);
      final expectedSnapWidth =
          ImpalHorizontalScheduleList.resolveSnapPeekCardWidth(350.0, 2);
      expect(expectedSnapWidth, lessThan(350.0));
      expect(expectedSnapWidth, greaterThanOrEqualTo(240.0));
      // First card includes 12dp right margin; last card has no trailing margin.
      expect(firstCardSize.width, equals(expectedSnapWidth + 12.0));
      expect(lastCardSize.width, equals(expectedSnapWidth));

      // Cleanup
      await repository.deleteSchedule('team_meet_test_1');
      await repository.deleteSchedule('team_meet_test_2');
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('Single schedule card in TeamScheduleSection fills full availableWidth',
        (tester) async {
      final singleMeeting = ScheduleModel(
        id: 'team_meet_single_1',
        title: 'Single Sprint Review',
        type: 'Meeting',
        teamName: 'Kelompok Alpha',
        location: 'Room 101',
        date: DateTime.now(),
        timeStart: '14:00',
        timeEnd: '15:00',
      );

      tester.view.physicalSize = const Size(390 * 2.0, 844 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TeamScheduleSection(
                isDashboard: true,
                teamName: 'Kelompok Alpha',
                meetings: [singleMeeting],
                onActionTap: () {},
                onEditSchedule: (_) {},
                onDeleteSchedule: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scheduleCardFinder = find.byType(ImpalScheduleCard);
      expect(scheduleCardFinder, findsOneWidget);
      expect(tester.getSize(scheduleCardFinder.first).width, equals(350.0));
    });

    testWidgets('HomeScheduleSection uses SnapPeek carousel with visible neighbor and no dots',
        (tester) async {
      final now = DateTime.now();
      await repository.addSchedule(ScheduleModel(
        id: 'home_snap_1',
        title: 'Morning Algorithms Class',
        type: 'Lecture',
        location: 'Room A',
        date: now,
        timeStart: '08:00',
        timeEnd: '09:30',
      ));
      await repository.addSchedule(ScheduleModel(
        id: 'home_snap_2',
        title: 'Afternoon UI Review',
        type: 'Meeting',
        location: 'Room B',
        date: now,
        timeStart: '13:00',
        timeEnd: '14:00',
      ));

      tester.view.physicalSize = const Size(390 * 2.0, 844 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: HomeScheduleSection(
                fallbackSchedules: const <ScheduleItem>[],
                onSeeAll: () {},
                onEditSchedule: (_) {},
                onDeleteSchedule: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder =
          find.byKey(const ValueKey('today_schedules_horizontal_scroll'));
      expect(scrollFinder, findsOneWidget);

      final cards = find.byType(ImpalScheduleCard);
      expect(cards, findsAtLeastNWidgets(2));
      final firstSize = tester.getSize(cards.first);
      expect(firstSize.width, lessThan(350.0));

      // Drag left and verify snapping settles cleanly on scroll view.
      await tester.drag(scrollFinder, const Offset(-220, 0));
      await tester.pumpAndSettle();
      final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
      expect(scrollView.controller!.offset, greaterThan(0.0));

      await repository.deleteSchedule('home_snap_1');
      await repository.deleteSchedule('home_snap_2');
    });
  });
}

