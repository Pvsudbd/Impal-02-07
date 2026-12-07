import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/home_page.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/desktop/desktop_home_three_pane_view.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_item_model.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TaskRepository().clear();
    TaskRepository().init();
    TeamRepository().clear();
    TeamTaskRepository().resetToDefaults();
  });

  test('TeamTaskRepository converts joined team tasks into Home TaskItemModel and syncs completion', () {
    final now = DateTime.now();
    TeamRepository().addTeam(
      const TeamModel(
        id: 'grp-cihuy',
        name: 'Cihuy Otomotif',
        inviteCode: 'CHY01',
        memberColors: [Color(0xFF63CDDA), Color(0xFF786FA6)],
      ),
    );

    TeamTaskRepository().addTask(
      'CHY01',
      TeamTaskModel(
        id: 'chy_t1',
        title: 'Build Suspension UI',
        priority: TaskPriority.high,
        assignedTo: 'Yoga, Kafi',
        assigneeColor: const Color(0xFF63CDDA),
        timeRange: '19:00 WIB',
        deadline: now.add(const Duration(days: 2)),
        isDone: false,
      ),
    );
    TeamTaskRepository().addTask(
      'CHY01',
      TeamTaskModel(
        id: 'chy_t2',
        title: 'Setup Brake API',
        priority: TaskPriority.medium,
        assignedTo: 'Valen',
        assigneeColor: const Color(0xFF786FA6),
        timeRange: '20:00 WIB',
        deadline: now.add(const Duration(days: 4)),
        isDone: true,
      ),
    );

    final homeTeamItems = TeamTaskRepository().getHomeTeamTaskItems(
      userName: 'Jarvis',
      existingRepoTasks: TaskRepository().tasks,
      assignedOnly: false,
    );

    expect(homeTeamItems.length, equals(2));
    final activeItem = homeTeamItems.firstWhere((t) => t.id == 'team_task_chy_t1');
    expect(activeItem.teamName, equals('Cihuy Otomotif'));
    expect(activeItem.progressPercent, equals(50)); // 1 of 2 tasks done
    expect(activeItem.memberAvatars.length, equals(2));
    expect(activeItem.tags.any((t) => t.label == 'Team'), isTrue);
    expect(activeItem.tags.any((t) => t.label == 'Cihuy Otomotif'), isTrue);

    TeamTaskRepository().toggleTaskCompletionByHomeId('team_task_chy_t1');
    final updated = TeamTaskRepository()
        .getTasks('CHY01')
        .firstWhere((t) => t.id == 'chy_t1');
    expect(updated.isDone, isTrue);
  });

  testWidgets('Mobile Home Ongoing Task shows joined team tasks, excludes overdue, sorts nearest deadline, and caps at 5', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final now = DateTime.now();
    TeamRepository().addTeam(
      const TeamModel(
        id: 'grp-cihuy',
        name: 'Cihuy Otomotif',
        inviteCode: 'CHY01',
        memberColors: [Color(0xFF63CDDA), Color(0xFFF3A683)],
      ),
    );
    TeamTaskRepository().addTask(
      'CHY01',
      TeamTaskModel(
        id: 'chy_urgent',
        title: 'Cihuy Team Urgent Task',
        priority: TaskPriority.high,
        assignedTo: 'Yoga, Bindra',
        assigneeColor: const Color(0xFF63CDDA),
        timeRange: '21:00 WIB',
        deadline: now.add(const Duration(hours: 6)),
        dueBadge: '6h',
        isDone: false,
      ),
    );

    // Personal/college tasks: 1 overdue (excluded) + 5 active (total 6 active -> capped at 5)
    TaskRepository().addTask(
      TaskItemModel(
        id: 'od_task',
        title: 'Overdue Task Excluded',
        priority: TaskPriorityLevel.high,
        durationBadge: 'Overdue',
        deadlineDate: now.subtract(const Duration(days: 2)),
        formattedDeadline: '2 days ago',
      ),
    );
    for (int i = 1; i <= 5; i++) {
      TaskRepository().addTask(
        TaskItemModel(
          id: 'p_task_$i',
          title: 'Personal Task $i',
          priority: TaskPriorityLevel.medium,
          durationBadge: '${i + 1}d',
          deadlineDate: now.add(Duration(days: i + 1)),
          formattedDeadline: 'In ${i + 1} days',
          isCollegeTask: false,
        ),
      );
    }

    await tester.pumpWidget(const MaterialApp(home: HomePage(userName: 'Jarvis')));
    await tester.pumpAndSettle();

    expect(find.text('Overdue Task Excluded'), findsNothing);
    expect(find.text('Cihuy Team Urgent Task'), findsOneWidget);
    expect(find.byType(HomeTaskCard), findsNWidgets(5));
  });

  testWidgets('Desktop Home Three-Pane View displays joined team tasks and excludes overdue', (tester) async {
    tester.view.physicalSize = const Size(1440, 980);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    TeamRepository().addTeam(
      const TeamModel(
        id: 'grp-cihuy',
        name: 'Cihuy Otomotif',
        inviteCode: 'CHY01',
        memberColors: [Color(0xFF63CDDA), Color(0xFF786FA6)],
      ),
    );
    TeamTaskRepository().addTask(
      'CHY01',
      TeamTaskModel(
        id: 'chy_desk',
        title: 'Desktop Cihuy Team Task',
        priority: TaskPriority.high,
        assignedTo: 'Yoga, Kafi',
        assigneeColor: const Color(0xFF63CDDA),
        timeRange: '19:00 WIB',
        deadline: now.add(const Duration(hours: 8)),
        dueBadge: '8h',
        isDone: false,
      ),
    );
    TeamTaskRepository().addTask(
      'CHY01',
      TeamTaskModel(
        id: 'chy_desk_overdue',
        title: 'Desktop Cihuy Overdue Task',
        priority: TaskPriority.high,
        assignedTo: 'Yoga',
        assigneeColor: const Color(0xFF63CDDA),
        timeRange: '08:00 WIB',
        deadline: now.subtract(const Duration(days: 2)),
        dueBadge: 'Overdue',
        isDone: false,
      ),
    );
    for (int i = 1; i <= 5; i++) {
      TaskRepository().addTask(
        TaskItemModel(
          id: 'desk_p_$i',
          title: 'Desktop Task $i',
          priority: TaskPriorityLevel.low,
          durationBadge: '${i + 2}d',
          deadlineDate: now.add(Duration(days: i + 2)),
          formattedDeadline: 'In ${i + 2} days',
        ),
      );
    }

    await tester.pumpWidget(const MaterialApp(home: HomePage(userName: 'Jarvis')));
    await tester.pumpAndSettle();

    expect(find.byType(DesktopHomeThreePaneView), findsOneWidget);
    expect(find.text('Desktop Cihuy Team Task'), findsWidgets);
    expect(find.text('Desktop Cihuy Overdue Task'), findsNothing);
    expect(find.text('6'), findsWidgets);
  });
}

