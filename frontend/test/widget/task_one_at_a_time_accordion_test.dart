import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/desktop/desktop_task_grid_card.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_item_model.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_expandable_card.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_task_card.dart';

void main() {
  testWidgets(
    'HomeTaskCard follows One-at-a-Time accordion behavior',
    (tester) async {
      const task1 = TaskItem(
        id: 'h_acc_1',
        title: 'Home Personal One',
        dueBadge: '1d',
        dueColor: Color(0xFF5B93FF),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Mon 30 Nov 2026, 23:59 WIB',
        course: 'Course Alpha',
        groupMembers: ['Member Alpha'],
        tags: [],
      );
      const task2 = TaskItem(
        id: 'h_acc_2',
        title: 'Home Team Two',
        dueBadge: '2d',
        dueColor: Color(0xFFFF7D65),
        dueTextColor: Colors.white,
        isUrgent: true,
        deadline: 'Tue 01 Dec 2026, 23:59 WIB',
        course: 'Course Beta',
        groupMembers: ['Member Beta'],
        tags: [],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  HomeTaskCard(task: task1),
                  HomeTaskCard(task: task2),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('• Member Alpha'), findsNothing);
      expect(find.text('• Member Beta'), findsNothing);

      // Tap first card -> opens first card
      await tester.tap(find.text('Home Personal One'));
      await tester.pumpAndSettle();
      expect(find.text('• Member Alpha'), findsOneWidget);
      expect(find.text('• Member Beta'), findsNothing);

      // Tap second card -> closes first card, opens second card (One at a Time)
      await tester.tap(find.text('Home Team Two'));
      await tester.pumpAndSettle();
      expect(find.text('• Member Alpha'), findsNothing);
      expect(find.text('• Member Beta'), findsOneWidget);

      // Tap second card again -> collapses it
      await tester.tap(find.text('Home Team Two'));
      await tester.pumpAndSettle();
      expect(find.text('• Member Beta'), findsNothing);
    },
  );

  testWidgets(
    'TaskExpandableCard and TeamTaskCard follow One-at-a-Time accordion behavior',
    (tester) async {
      final taskPageItem = TaskItemModel(
        id: 't_acc_1',
        title: 'Task Page Item',
        priority: TaskPriorityLevel.high,
        durationBadge: '1d',
        deadlineDate: DateTime(2026, 11, 30, 23, 59),
        formattedDeadline: 'Mon 30 Nov 2026, 23:59 WIB',
        isCollegeTask: false,
        course: 'Personal',
        dateCreated: 'Mon 28 Nov 2026',
        centroidDefuzzification: 'z* = 72.0',
        centroidScale: 'scale(0-100)',
        groupMembers: const ['Solo Task Member'],
      );

      const teamTask1 = TeamTaskModel(
        id: 'tm_acc_1',
        title: 'Team Task Alpha',
        priority: TaskPriority.high,
        assignedTo: 'Jarvis',
        assigneeColor: Color(0xFF5B93FF),
        timeRange: '30 Nov 2026',
        description: 'Detail description for Alpha',
      );
      const teamTask2 = TeamTaskModel(
        id: 'tm_acc_2',
        title: 'Team Task Beta',
        priority: TaskPriority.medium,
        assignedTo: 'Yoga',
        assigneeColor: Color(0xFF786FA6),
        timeRange: '01 Dec 2026',
        description: 'Detail description for Beta',
        rubricComponentName: 'Final Report',
        gradeWeightPercent: 30,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  TaskExpandableCard(task: taskPageItem),
                  const TeamTaskCard(task: teamTask1),
                  const TeamTaskCard(task: teamTask2),
                ],
              ),
            ),
          ),
        ),
      );

      // Open TaskExpandableCard
      await tester.tap(find.text('Task Page Item'));
      await tester.pumpAndSettle();
      expect(find.text('• Solo Task Member'), findsOneWidget);

      // Open TeamTaskCard 1 -> TaskExpandableCard closes automatically
      await tester.tap(find.text('Team Task Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('• Solo Task Member'), findsNothing);
      expect(find.text('Detail description for Alpha'), findsOneWidget);

      // Open TeamTaskCard 2 -> TeamTaskCard 1 closes automatically
      await tester.tap(find.text('Team Task Beta'));
      await tester.pumpAndSettle();
      expect(find.text('Detail description for Alpha'), findsNothing);
      expect(find.text('Detail description for Beta'), findsOneWidget);
      expect(find.text('Rubric: Final Report (30%)'), findsOneWidget);
    },
  );

  testWidgets(
    'DesktopTaskGridCard follows One-at-a-Time accordion behavior',
    (tester) async {
      const desktopTask1 = TaskItem(
        id: 'd_acc_1',
        title: 'Desktop Card One',
        dueBadge: '1d',
        dueColor: Color(0xFF5B93FF),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Mon 30 Nov 2026, 23:59 WIB',
        centroidDefuzzification: 'z* = 11.1',
        groupMembers: [],
        tags: [],
      );
      const desktopTask2 = TaskItem(
        id: 'd_acc_2',
        title: 'Desktop Card Two',
        dueBadge: '2d',
        dueColor: Color(0xFFFF7D65),
        dueTextColor: Colors.white,
        isUrgent: true,
        deadline: 'Tue 01 Dec 2026, 23:59 WIB',
        centroidDefuzzification: 'z* = 88.8',
        groupMembers: [],
        tags: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: DesktopTaskGridCard(
                          task: desktopTask1,
                          onTap: () {},
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: DesktopTaskGridCard(
                          task: desktopTask2,
                          onTap: () {},
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Below Grid Anchor'),
                ],
              ),
            ),
          ),
        ),
      );

      final anchorTopBefore =
          tester.getRect(find.text('Below Grid Anchor')).top;

      await tester.tap(find.text('Desktop Card One'));
      await tester.pumpAndSettle();
      expect(find.text('z* = 11.1'), findsOneWidget);
      expect(find.text('z* = 88.8'), findsNothing);
      expect(
        tester.getRect(find.text('Below Grid Anchor')).top,
        equals(anchorTopBefore),
      );

      await tester.tap(find.text('Desktop Card Two'));
      await tester.pumpAndSettle();
      expect(find.text('z* = 11.1'), findsNothing);
      expect(find.text('z* = 88.8'), findsOneWidget);
      expect(
        tester.getRect(find.text('Below Grid Anchor')).top,
        equals(anchorTopBefore),
      );
    },
  );

  testWidgets(
    'One-at-a-Time switch maintains symmetric smoothGlide transition',
    (tester) async {
      const task1 = TaskItem(
        id: 'sym_1',
        title: 'Symmetric Card One',
        dueBadge: '1d',
        dueColor: Color(0xFF5B93FF),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Mon 30 Nov 2026, 23:59 WIB',
        course: 'Course One',
        groupMembers: ['Member One'],
        tags: [],
      );
      const task2 = TaskItem(
        id: 'sym_2',
        title: 'Symmetric Card Two',
        dueBadge: '2d',
        dueColor: Color(0xFFFF7D65),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Tue 01 Dec 2026, 23:59 WIB',
        course: 'Course Two',
        groupMembers: ['Member Two'],
        tags: [],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  HomeTaskCard(key: ValueKey('sym_card_1'), task: task1),
                  HomeTaskCard(key: ValueKey('sym_card_2'), task: task2),
                ],
              ),
            ),
          ),
        ),
      );

      // Open Card 1 and capture open+closed combined height.
      await tester.tap(find.text('Symmetric Card One'));
      await tester.pumpAndSettle();
      final openHeight = tester.getSize(find.byKey(const ValueKey('sym_card_1'))).height;
      final closedHeight = tester.getSize(find.byKey(const ValueKey('sym_card_2'))).height;
      final expectedCombined = openHeight + closedHeight;

      // Tap Card 2 to trigger simultaneous close(1) + open(2).
      await tester.tap(find.text('Symmetric Card Two'));
      for (final ms in [60, 120, 200, 300]) {
        await tester.pump(Duration(milliseconds: ms == 60 ? 60 : (ms == 120 ? 60 : (ms == 200 ? 80 : 100))));
        final h1 = tester.getSize(find.byKey(const ValueKey('sym_card_1'))).height;
        final h2 = tester.getSize(find.byKey(const ValueKey('sym_card_2'))).height;
        // Symmetrical smoothGlide: p_close = 1 - smoothGlide(t), p_open = smoothGlide(t)
        // so combined height stays steady within 1.5dp throughout the transition.
        expect((h1 + h2 - expectedCombined).abs(), lessThan(1.5));
      }

      await tester.pumpAndSettle();
      expect(find.text('• Member One'), findsNothing);
      expect(find.text('• Member Two'), findsOneWidget);
    },
  );
}
