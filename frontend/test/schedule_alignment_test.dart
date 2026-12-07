import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/desktop/desktop_stats_panel.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_model.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_repository.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/schedule_page.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/desktop/desktop_team_schedule_banner.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_schedule_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _fmtClock(DateTime dt) =>
    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ScheduleRepository().resetToDefault();
    TeamTaskRepository().resetToDefaults();
    TeamRepository().clear();
  });

  testWidgets('Group TeamScheduleSection & DesktopTeamScheduleBanner show only Upcoming and Ongoing (no Overdue)', (tester) async {
    final now = DateTime.now();
    final meetings = [
      ScheduleModel(
        id: 'cihuy_od',
        title: 'Cihuy Past Meeting',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        location: 'Discord',
        date: now,
        timeStart: _fmtClock(now.subtract(const Duration(hours: 3))),
        timeEnd: _fmtClock(now.subtract(const Duration(hours: 2))),
      ),
      ScheduleModel(
        id: 'cihuy_on',
        title: 'Cihuy Ongoing Meeting',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        location: 'Discord',
        date: now,
        timeStart: _fmtClock(now.subtract(const Duration(minutes: 20))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 40))),
      ),
      ScheduleModel(
        id: 'cihuy_up',
        title: 'Cihuy Upcoming Meeting',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        location: 'Google Meet',
        date: now.add(const Duration(days: 1)),
        timeStart: '19:00',
        timeEnd: '20:30',
      ),
    ];

    // Mobile Group Dashboard TeamScheduleSection
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TeamScheduleSection(
            isDashboard: true,
            teamName: 'Cihuy Otomotif',
            teamCode: 'CHY01',
            meetings: meetings,
            onActionTap: () {},
            onEditSchedule: (_) {},
            onDeleteSchedule: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cihuy Past Meeting'), findsNothing);
    expect(find.text('Cihuy Ongoing Meeting'), findsOneWidget);
    expect(find.text('Cihuy Upcoming Meeting'), findsOneWidget);

    // Desktop Group Dashboard DesktopTeamScheduleBanner
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopTeamScheduleBanner(
            meetings: meetings,
            excludeOverdue: true,
            showCreateMeetingButton: true,
            onJoinMeetingTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cihuy Past Meeting'), findsNothing);
    expect(find.text('Cihuy Ongoing Meeting'), findsOneWidget);
    expect(find.text('Cihuy Upcoming Meeting'), findsOneWidget);
  });

  testWidgets('Team List shows today-only schedules from every joined team', (tester) async {
    final now = DateTime.now();
    TeamRepository().teamsNotifier.value = const [
      TeamModel(id: 'grp-1', name: 'Cihuy Otomotif', inviteCode: 'CHY01', memberColors: [Color(0xFF63CDDA)]),
      TeamModel(id: 'grp-2', name: 'IMPAL Squad', inviteCode: 'IMP07', memberColors: [Color(0xFF778BEB)]),
    ];

    ScheduleRepository().schedulesNotifier.value = [
      ScheduleModel(
        id: 'tl_today_1',
        title: 'Cihuy Sync Hari Ini',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        location: 'Discord',
        date: now,
        timeStart: _fmtClock(now.add(const Duration(minutes: 30))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 90))),
      ),
      ScheduleModel(
        id: 'tl_today_2',
        title: 'IMPAL Standup Hari Ini',
        type: 'Meeting',
        teamName: 'IMPAL Squad',
        location: 'Meet',
        date: now,
        timeStart: _fmtClock(now.add(const Duration(minutes: 120))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 180))),
      ),
      ScheduleModel(
        id: 'tl_tomorrow',
        title: 'Besok Tidak Muncul Di Team List',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        location: 'Discord',
        date: now.add(const Duration(days: 1)),
        timeStart: '10:00',
        timeEnd: '11:00',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TeamScheduleSection(
            isDashboard: false,
            onActionTap: () {},
            onEditSchedule: (_) {},
            onDeleteSchedule: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cihuy Sync Hari Ini'), findsOneWidget);
    expect(find.text('IMPAL Standup Hari Ini'), findsOneWidget);
    expect(find.text('Besok Tidak Muncul Di Team List'), findsNothing);
  });

  testWidgets('SchedulePage displays Personal, Lecture, and Team meetings together', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await ScheduleRepository().init();
    final now = DateTime.now();
    ScheduleRepository().schedulesNotifier.value = [
      ScheduleModel(
        id: 'sched_lect',
        title: 'Software Testing Lecture',
        type: 'Lecture',
        date: now,
        timeStart: _fmtClock(now.add(const Duration(minutes: 15))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 75))),
      ),
      ScheduleModel(
        id: 'sched_ext',
        title: 'Dentist Appointment',
        type: 'External',
        date: now,
        timeStart: _fmtClock(now.add(const Duration(minutes: 90))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 150))),
      ),
    ];

    await TeamTaskRepository().addMeeting(
      'Cihuy Otomotif',
      ScheduleModel(
        id: 'sched_team',
        title: 'Cihuy Prototype Review',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        date: now.add(const Duration(days: 1)),
        timeStart: '19:00',
        timeEnd: '20:00',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: SchedulePage(isStandalone: true)));
    await tester.pumpAndSettle();

    expect(find.text('Software Testing Lecture'), findsOneWidget);
    expect(find.text('Dentist Appointment'), findsOneWidget);
    expect(find.text('Cihuy Prototype Review'), findsOneWidget);
    // Allow ScheduleRepository._persist 400ms debounce timer to complete.
    await tester.pump(const Duration(milliseconds: 500));
  });

  test('Add Schedule with Meeting + Team assigns into that specific TeamSchedule', () async {
    TeamRepository().teamsNotifier.value = const [
      TeamModel(
        id: 'uuid-cihuy-123',
        name: 'Cihuy Otomotif',
        inviteCode: 'CHY01',
        memberColors: [Color(0xFF63CDDA)],
      ),
    ];

    final now = DateTime.now();
    final meeting = ScheduleModel(
      id: 'add_sched_meet_1',
      title: 'Cihuy Planning via Add Schedule',
      type: 'Meeting',
      teamName: 'Cihuy Otomotif',
      location: 'Discord',
      date: now,
      timeStart: '20:00',
      timeEnd: '21:30',
    );

    await ScheduleRepository().addSchedule(meeting);

    expect(
      TeamTaskRepository().getMeetings('Cihuy Otomotif').any((m) => m.id == 'add_sched_meet_1'),
      isTrue,
    );
    expect(
      TeamTaskRepository().getMeetings('uuid-cihuy-123').any((m) => m.id == 'add_sched_meet_1'),
      isTrue,
    );
    expect(
      TeamTaskRepository().getMeetings('CHY01').any((m) => m.id == 'add_sched_meet_1'),
      isTrue,
    );
    expect(
      ScheduleRepository().schedulesNotifier.value.any((s) => s.id == 'add_sched_meet_1'),
      isTrue,
    );
  });

  testWidgets('HomeScheduleSection & DesktopStatsPanel show today schedules without Overdue', (tester) async {
    final now = DateTime.now();
    ScheduleRepository().schedulesNotifier.value = [
      ScheduleModel(
        id: 'home_od',
        title: 'Overdue Morning Session',
        type: 'Lecture',
        date: now,
        timeStart: _fmtClock(now.subtract(const Duration(hours: 3))),
        timeEnd: _fmtClock(now.subtract(const Duration(hours: 1))),
      ),
      ScheduleModel(
        id: 'home_on',
        title: 'Ongoing Now Session',
        type: 'Lecture',
        date: now,
        timeStart: _fmtClock(now.subtract(const Duration(minutes: 15))),
        timeEnd: _fmtClock(now.add(const Duration(minutes: 45))),
      ),
      ScheduleModel(
        id: 'home_tmrw',
        title: 'Tomorrow Class Excluded',
        type: 'Lecture',
        date: now.add(const Duration(days: 1)),
        timeStart: '09:00',
        timeEnd: '11:00',
      ),
    ];

    // Mobile HomeScheduleSection
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeScheduleSection(
            fallbackSchedules: const [],
            onSeeAll: () {},
            onEditSchedule: (_) {},
            onDeleteSchedule: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ongoing Now Session'), findsOneWidget);
    expect(find.text('Overdue Morning Session'), findsNothing);
    expect(find.text('Tomorrow Class Excluded'), findsNothing);

    // Desktop DesktopStatsPanel Today's Schedule
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 350,
              child: DesktopStatsPanel(
                avgProgressPercent: 50,
                pendingCount: 1,
                completedCount: 1,
                urgentDeadlineCount: 0,
                collegeTaskCount: 1,
                personalTaskCount: 1,
                fallbackSchedule: const ScheduleItem(
                  courseCode: 'Fallback',
                  time: '09:00 - 10:00',
                  location: 'KTT',
                  status: 'Upcoming',
                ),
                onSmartPriorityTap: () {},
                onScheduleSeeAllTap: () {},
                onEditSchedule: (_) {},
                onDeleteSchedule: (_) {},
                onToggleScheduleAlert: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ongoing Now Session'), findsOneWidget);
    expect(find.text('Overdue Morning Session'), findsNothing);
    expect(find.text('Tomorrow Class Excluded'), findsNothing);
  });

  test('ScheduleModel.fromMap converts UTC ISO date to local and maps Lecture day fallback', () {
    final utcIso = DateTime.utc(2026, 11, 26, 18, 0).toIso8601String();
    final utcModel = ScheduleModel.fromMap({
      'id': 'utc_meet',
      'title': 'Late Night Sync',
      'type': 'Meeting',
      'date': utcIso,
      'timeStart': '01:00',
      'timeEnd': '02:00',
    });
    final expectedLocal = DateTime.parse(utcIso).toLocal();
    expect(utcModel.date.year, expectedLocal.year);
    expect(utcModel.date.month, expectedLocal.month);
    expect(utcModel.date.day, expectedLocal.day);

    final nextMonday = DateTime.now().add(
      Duration(days: (DateTime.monday - DateTime.now().weekday + 7) % 7),
    );
    final lectureModel = ScheduleModel.fromMap({
      'id': 'lect_mon',
      'title': 'Algoritma & Struktur Data',
      'type': 'Lecture',
      'day': 'Senin',
      'timeStart': '08:00',
      'timeEnd': '10:00',
    });
    expect(lectureModel.date.year, nextMonday.year);
    expect(lectureModel.date.month, nextMonday.month);
    expect(lectureModel.date.day, nextMonday.day);
  });

  test('ScheduleRepository.deleteSchedule & updateSchedule sync team meeting removal', () async {
    TeamRepository().teamsNotifier.value = const [
      TeamModel(
        id: 'grp-cihuy',
        name: 'Cihuy Otomotif',
        inviteCode: 'CHY01',
        memberColors: [Color(0xFF63CDDA)],
      ),
      TeamModel(
        id: 'grp-impal',
        name: 'IMPAL Squad',
        inviteCode: 'IMP07',
        memberColors: [Color(0xFF778BEB)],
      ),
    ];

    final now = DateTime.now();
    final teamOnlyMeeting = ScheduleModel(
      id: 'team_only_1',
      title: 'Sprint Sync Cihuy',
      type: 'Meeting',
      teamName: 'Cihuy Otomotif',
      date: now,
      timeStart: '19:00',
      timeEnd: '20:00',
    );
    await TeamTaskRepository().addMeeting(
      'Cihuy Otomotif',
      teamOnlyMeeting,
      syncToScheduleRepo: false,
    );
    expect(
      TeamTaskRepository().allMeetings.any((m) => m.id == 'team_only_1'),
      isTrue,
    );

    // Deleting without passing teamName still finds teamName via TeamTaskRepository fallback
    await ScheduleRepository().deleteSchedule('team_only_1');
    expect(
      TeamTaskRepository().allMeetings.any((m) => m.id == 'team_only_1'),
      isFalse,
    );

    // Updating a team meeting to switch team removes it from old team and adds to new team
    final original = ScheduleModel(
      id: 'team_move_1',
      title: 'Cross-team Sync',
      type: 'Meeting',
      teamName: 'Cihuy Otomotif',
      date: now,
      timeStart: '15:00',
      timeEnd: '16:00',
    );
    await ScheduleRepository().addSchedule(original);
    expect(
      TeamTaskRepository().getMeetings('Cihuy Otomotif').any((m) => m.id == 'team_move_1'),
      isTrue,
    );

    await ScheduleRepository().updateSchedule(
      original.copyWith(teamName: 'IMPAL Squad'),
    );
    expect(
      TeamTaskRepository().getMeetings('Cihuy Otomotif').any((m) => m.id == 'team_move_1'),
      isFalse,
    );
    expect(
      TeamTaskRepository().getMeetings('IMPAL Squad').any((m) => m.id == 'team_move_1'),
      isTrue,
    );
  });

  testWidgets('Team List shows clear today-only empty message when no meetings today', (tester) async {
    final now = DateTime.now();
    TeamRepository().addTeam(
      const TeamModel(id: 'grp-1', name: 'Cihuy Otomotif', inviteCode: 'CHY01', memberColors: [Color(0xFF63CDDA)]),
    );
    ScheduleRepository().schedulesNotifier.value = [
      ScheduleModel(
        id: 'future_only',
        title: 'Tomorrow Cihuy Meeting',
        type: 'Meeting',
        teamName: 'Cihuy Otomotif',
        date: now.add(const Duration(days: 1)),
        timeStart: '10:00',
        timeEnd: '11:00',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TeamScheduleSection(
            isDashboard: false,
            onActionTap: () {},
            onEditSchedule: (_) {},
            onDeleteSchedule: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No team schedules for today'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopTeamScheduleBanner(
            meetings: ScheduleRepository().schedulesNotifier.value,
            todayOnly: true,
            onJoinMeetingTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No team schedules for today'), findsOneWidget);
  });
}

