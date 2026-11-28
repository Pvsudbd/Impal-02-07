import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/core/widgets/task_card_tag_list.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_categories_section.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/tag_repository.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_item_model.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_expandable_card.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_tag_picker.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_task_card.dart';

void main() {
  testWidgets(
    'Mobile task cards cap tags at 2 with +N pill and reveal all on +N tap or card expand',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const homeTask = TaskItem(
        id: 'tag_cap_home',
        title: 'Home Multi Tag Task',
        dueBadge: '2d',
        dueColor: Color(0xFF5B93FF),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Mon 30 Nov 2026, 23:59 WIB',
        groupMembers: [],
        tags: [
          TaskTag(label: 'Task', bg: Color(0xFF786FA6), text: Colors.white),
          TaskTag(
            label: 'SSIF-04-REG • Software Testing & Implementation',
            bg: Color(0xFF778BEB),
            text: Colors.white,
          ),
          TaskTag(label: 'Backend', bg: Color(0xFF38EF7D), text: Colors.white),
          TaskTag(label: 'Research', bg: Color(0xFFF3A683), text: Colors.white),
        ],
      );

      final taskModel = TaskItemModel(
        id: 'tag_cap_task',
        title: 'Task Page Multi Tag',
        priority: TaskPriorityLevel.medium,
        durationBadge: '3d',
        deadlineDate: DateTime(2026, 11, 30, 23, 59),
        formattedDeadline: 'Mon 30 Nov 2026, 23:59 WIB',
        isCollegeTask: false,
        course: 'Personal',
        dateCreated: 'Mon 28 Nov 2026',
        centroidDefuzzification: 'z* = 40.0',
        centroidScale: 'scale(0-100)',
        tags: const [
          TaskTagModel(label: 'UI', backgroundColor: Color(0xFF786FA6)),
          TaskTagModel(label: 'API', backgroundColor: Color(0xFF778BEB)),
          TaskTagModel(label: 'Testing', backgroundColor: Color(0xFF38EF7D)),
        ],
      );

      const teamTask = TeamTaskModel(
        id: 'tag_cap_team',
        title: 'Team Multi Tag',
        priority: TaskPriority.high,
        assignedTo: 'Jarvis',
        assigneeColor: Color(0xFF5B93FF),
        timeRange: '30 Nov 2026',
        tags: [
          TaskTagModel(label: 'Sprint', backgroundColor: Color(0xFF786FA6)),
          TaskTagModel(label: 'Docs', backgroundColor: Color(0xFF778BEB)),
          TaskTagModel(label: 'Deploy', backgroundColor: Color(0xFF38EF7D)),
          TaskTagModel(label: 'QA', backgroundColor: Color(0xFFF3A683)),
          TaskTagModel(label: 'Audit', backgroundColor: Color(0xFF63CDDA)),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const HomeTaskCard(task: homeTask),
                  TaskExpandableCard(task: taskModel),
                  const TeamTaskCard(task: teamTask),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapsed state: 2 visible tags + +N overflow pill aligned on the same row
      expect(find.text('Task'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TaskCardTagList),
          matching: find.text('SSIF-04-REG • Software Testing & Implementation'),
        ),
        findsOneWidget,
      );
      expect(find.text('Backend'), findsNothing);
      expect(find.text('Research'), findsNothing);
      expect(find.text('+2'), findsOneWidget);

      final taskTagCenterY = tester.getCenter(find.text('Task')).dy;
      final plusTwoCenterY = tester.getCenter(find.text('+2')).dy;
      expect((taskTagCenterY - plusTwoCenterY).abs(), lessThan(2.0));
      expect(tester.takeException(), isNull);

      expect(find.text('UI'), findsOneWidget);
      expect(find.text('API'), findsOneWidget);
      expect(find.text('Testing'), findsNothing);
      expect(find.text('+1'), findsOneWidget);

      expect(find.text('Sprint'), findsOneWidget);
      expect(find.text('Docs'), findsOneWidget);
      expect(find.text('Deploy'), findsNothing);
      expect(find.text('+3'), findsOneWidget);

      // Tap +3 on TeamTaskCard -> expands all 5 tags inline
      await tester.tap(find.text('+3'));
      await tester.pumpAndSettle();
      expect(find.text('Deploy'), findsOneWidget);
      expect(find.text('QA'), findsOneWidget);
      expect(find.text('Audit'), findsOneWidget);
      expect(find.text('+3'), findsNothing);

      // Expand HomeTaskCard -> reveals Backend & Research automatically
      await tester.tap(find.text('Home Multi Tag Task'));
      await tester.pumpAndSettle();
      expect(find.text('Backend'), findsOneWidget);
      expect(find.text('Research'), findsOneWidget);
      expect(find.text('+2'), findsNothing);

      // Tap +1 on TaskExpandableCard -> reveals Testing inline
      await tester.tap(find.text('+1'));
      await tester.pumpAndSettle();
      expect(find.text('Testing'), findsOneWidget);
      expect(find.text('+1'), findsNothing);
    },
  );

  testWidgets(
    'HomeCategoriesSection hides unused tags while TaskPage TagFilterStrip shows all tags',
    (tester) async {
      TaskTagRepository().resetToDefaults();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HomeCategoriesSection(
                  categories: const [
                    CategoryItem(name: 'College', count: '1', icon: Icons.school),
                    CategoryItem(name: 'Personal', count: '0', icon: Icons.person),
                  ],
                  selectedCategory: 'All',
                  onCategorySelected: (_) {},
                  usedTagLabels: const {'figma'},
                ),
                const SizedBox(height: 16),
                TagFilterStrip(
                  selectedTag: null,
                  includeAllOption: true,
                  onTagSelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // HomeCategoriesSection only shows 'Figma' (used) and hides unused tags ('Code', 'Backend', 'Research').
      expect(
        find.descendant(
          of: find.byType(HomeCategoriesSection),
          matching: find.text('Figma'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(HomeCategoriesSection),
          matching: find.text('Research'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(HomeCategoriesSection),
          matching: find.text('Backend'),
        ),
        findsNothing,
      );

      // TaskPage's standalone TagFilterStrip (visibleTagLabels: null) still shows all tags.
      expect(find.text('Research'), findsOneWidget);
      expect(find.text('Backend'), findsOneWidget);
    },
  );
}
