import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_schedule_card.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_header.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_model.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_dashboard_header.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_schedule_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('TeamScheduleSection Card Width Tests', () {
    late ScheduleRepository repository;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repository = ScheduleRepository();
      await repository.init();
    });

    testWidgets('Multiple schedule cards in TeamScheduleSection use SnapPeek width to show neighbor',
        (tester) async {
      repository.schedulesNotifier.value = const [];
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final testMeeting1 = ScheduleModel(
        id: 'team_meet_test_1',
        title: 'Weekly Standup IMPAL',
        type: 'Meeting',
        teamName: 'Kelompok IMPAL',
        location: 'Online / Google Meet',
        date: tomorrow,
        timeStart: '10:00',
        timeEnd: '11:00',
      );
      final testMeeting2 = ScheduleModel(
        id: 'team_meet_test_2',
        title: 'Sprint Planning IMPAL',
        type: 'Meeting',
        teamName: 'Kelompok IMPAL',
        location: 'Discord',
        date: tomorrow,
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
                meetings: [testMeeting1, testMeeting2],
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
      await tester.pump(const Duration(milliseconds: 500));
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
        date: DateTime.now().add(const Duration(days: 1)),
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
      final endOfDay = DateTime(now.year, now.month, now.day, 23, 59);
      final s1Start = now.add(const Duration(minutes: 10));
      final s1End = now.add(const Duration(minutes: 40));
      final s2Start = now.add(const Duration(minutes: 60));
      final s2End = now.add(const Duration(minutes: 90));
      String fmt(DateTime dt) =>
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      await repository.addSchedule(ScheduleModel(
        id: 'home_snap_1',
        title: 'Morning Algorithms Class',
        type: 'Lecture',
        location: 'Room A',
        date: now,
        timeStart: s1Start.isBefore(endOfDay) ? fmt(s1Start) : '23:55',
        timeEnd: s1End.isBefore(endOfDay) ? fmt(s1End) : '23:59',
      ));
      await repository.addSchedule(ScheduleModel(
        id: 'home_snap_2',
        title: 'Afternoon UI Review',
        type: 'Meeting',
        location: 'Room B',
        date: now,
        timeStart: s2Start.isBefore(endOfDay) ? fmt(s2Start) : '23:57',
        timeEnd: s2End.isBefore(endOfDay) ? fmt(s2End) : '23:59',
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
      final scrollView = tester.widget<ScrollView>(scrollFinder);
      expect(scrollView.controller!.offset, greaterThan(0.0));

      await repository.deleteSchedule('home_snap_1');
      await repository.deleteSchedule('home_snap_2');
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets(
        'TeamScheduleSection with horizontalPadding: 20.0 matches HomeScheduleSection card width and spacing',
        (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final m1 = ScheduleModel(
        id: 'team_home_parity_1',
        title: 'Sprint Sync',
        type: 'Meeting',
        teamName: 'Kelompok Parity',
        location: 'Room A',
        date: tomorrow,
        timeStart: '09:00',
        timeEnd: '10:00',
      );
      final m2 = ScheduleModel(
        id: 'team_home_parity_2',
        title: 'Design Review',
        type: 'Meeting',
        teamName: 'Kelompok Parity',
        location: 'Room B',
        date: tomorrow,
        timeStart: '11:00',
        timeEnd: '12:00',
      );

      tester.view.physicalSize = const Size(390 * 2.0, 844 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TeamScheduleSection(
              isDashboard: true,
              horizontalPadding: 20.0,
              teamName: 'Kelompok Parity',
              meetings: [m1, m2],
              onActionTap: () {},
              onEditSchedule: (_) {},
              onDeleteSchedule: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cards = find.byType(ImpalScheduleCard);
      expect(cards, findsNWidgets(2));

      // Screen width 390 - 20*2 = 350 content width; spacing = 8.0 (full-bleed Home parity).
      final firstSize = tester.getSize(cards.first);
      final lastSize = tester.getSize(cards.last);
      expect(firstSize.width, equals(350.0 + 8.0));
      expect(lastSize.width, equals(350.0));
      expect(firstSize.height, greaterThanOrEqualTo(ImpalScheduleCard.standardHorizontalCardHeight));
    });

    testWidgets(
        'TeamDashboardHeader height matches HomeHeader and Team\'s schedule aligns with Today\'s schedule',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 2.0, 844 * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: HomeHeader(userName: 'Jarvis'),
                  ),
                  const SizedBox(height: 16),
                  HomeScheduleSection(
                    fallbackSchedules: const [],
                    horizontalPadding: 20.0,
                    onSeeAll: () {},
                    onEditSchedule: (_) {},
                    onDeleteSchedule: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final homeHeaderSize = tester.getSize(find.byType(HomeHeader));
      final todaySchedRect = tester.getRect(find.text("Today's schedule"));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: TeamDashboardHeader(
                      userName: 'Jarvis',
                      teamName: 'Proyek IMPAL',
                      teamCode: '7X29',
                      memberColors: [
                        Color(0xFF63CDDA),
                        Color(0xFFFF7D65),
                        Color(0xFF10B981),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TeamScheduleSection(
                    isDashboard: true,
                    horizontalPadding: 20.0,
                    teamName: 'Proyek IMPAL',
                    meetings: const [],
                    onActionTap: () {},
                    onEditSchedule: (_) {},
                    onDeleteSchedule: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final teamHeaderSize = tester.getSize(find.byType(TeamDashboardHeader));
      final teamSchedRect = tester.getRect(find.text("Team's schedule"));

      expect((teamHeaderSize.height - homeHeaderSize.height).abs(), lessThanOrEqualTo(0.5));
      expect((teamSchedRect.top - todaySchedRect.top).abs(), lessThanOrEqualTo(0.5));
      expect((teamSchedRect.left - todaySchedRect.left).abs(), lessThanOrEqualTo(0.5));
    });
  });
}

