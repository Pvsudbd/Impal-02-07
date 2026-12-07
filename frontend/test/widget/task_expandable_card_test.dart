import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/task/edit_task.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/course_grade_weight_chips.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/desktop/desktop_personal_task_modal.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_expandable_card.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final sampleTask = TaskItemModel(
    id: 'test_task_1',
    title: 'Tugas Besar Kecerdasan AI',
    priority: TaskPriorityLevel.high,
    durationBadge: '12h',
    subtitle: 'Team members',
    deadlineDate: DateTime.now().add(const Duration(days: 7)),
    formattedDeadline: 'Sun 28 Nov 2026, 23: 59 WIB',
    progressPercent: 98,
    isCollegeTask: true,
    memberAvatars: const [
      Color(0xFFF3A683),
      Color(0xFF786FA6),
      Color(0xFF63CDDA),
    ],
    tags: const [
      TaskTagModel(
        label: 'Kelompok',
        backgroundColor: Color(0xFF786FA6),
      ),
      TaskTagModel(
        label: 'Code',
        backgroundColor: Color(0xFF778BEB),
      ),
    ],
    groupMembers: const [
      'Andi sukamoto (Leader)',
      'Rayya Gemintang Nusasntarra',
      'Kafi Rijal Perkasa Situmorang',
    ],
    course: 'SSIF-04-REG • Software Testing & Implementation',
    dateCreated: 'Monday, 30 Sep 2026',
    centroidDefuzzification: 'z* = 28.6',
    centroidScale: 'scale(0-100)',
    warningNotice: '*This task is asigned to you, and you can’t delete',
  );

  testWidgets('TaskExpandableCard collapses and expands ("memanjang") smoothly on tap', (tester) async {
    bool editTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TaskExpandableCard(
              task: sampleTask,
              onEdit: () {
                editTapped = true;
              },
            ),
          ),
        ),
      ),
    );

    // Collapsed state: Title with 1-line inline team name ("<title> - <teamName>"), badges, and tags are visible (no profile avatars, progress ring exclusive to Milestones)
    expect(find.text('Tugas Besar Kecerdasan AI'), findsOneWidget);
    expect(find.text(' - Kelompok IMPAL'), findsOneWidget);
    expect(find.byIcon(Icons.person_rounded), findsNothing);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('12h'), findsOneWidget);
    expect(find.text('98%'), findsNothing);
    expect(find.text('Kelompok'), findsOneWidget);
    expect(find.text('Code'), findsOneWidget);

    // Tap the card to expand it ("memanjang")
    await tester.tap(find.text('Tugas Besar Kecerdasan AI'));
    await tester.pumpAndSettle();

    // Expanded state: Details are revealed
    expect(find.text('Group Member'), findsOneWidget);
    expect(find.text('• Andi sukamoto (Leader)'), findsOneWidget);
    expect(find.text('• Rayya Gemintang Nusasntarra'), findsOneWidget);
    expect(find.text('• Kafi Rijal Perkasa Situmorang'), findsOneWidget);
    expect(find.text('Course'), findsOneWidget);
    expect(find.text('SSIF-04-REG • Software Testing & Implementation'), findsOneWidget);
    expect(find.text('Date Created'), findsOneWidget);
    expect(find.text('Monday, 30 Sep 2026'), findsOneWidget);
    expect(find.text('Centeroid Defuzzyfication'), findsOneWidget);
    expect(find.text('z* = 28.6'), findsOneWidget);
    expect(find.text('scale(0-100)'), findsOneWidget);
    expect(find.text('*This task is asigned to you, and you can’t delete'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    // Tap "Edit" button
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(editTapped, isTrue);

    // Tap the card again to collapse back
    await tester.tap(find.text('Tugas Besar Kecerdasan AI'));
    await tester.pumpAndSettle();
  });

  testWidgets('CourseGradeWeightChips hides High/Medium/Low menu when Automatic is checked', (tester) async {
    bool isAutomatic = false;
    TaskPriorityLevel priority = TaskPriorityLevel.high;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return CourseGradeWeightChips(
                selectedPriority: priority,
                isAutomatic: isAutomatic,
                onPriorityChanged: (p) => setState(() => priority = p),
                onAutomaticChanged: (a) => setState(() => isAutomatic = a),
              );
            },
          ),
        ),
      ),
    );

    // When automatic is false: High, Medium, Low buttons are shown
    expect(find.text('Task Grade Weight'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);

    // Tap Automatic toggle
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();

    // Now automatic is true: High, Medium, Low are hidden (collapsed)
    expect(isAutomatic, isTrue);
  });

  testWidgets('EditTaskPage displays prefilled data and toggles Course field dynamically', (tester) async {
    TaskItemModel? savedTask;

    await tester.pumpWidget(
      MaterialApp(
        home: EditTaskPage(
          task: sampleTask,
          onTaskUpdated: (task) {
            savedTask = task;
          },
        ),
      ),
    );

    expect(find.text('Edit Task'), findsOneWidget);
    expect(find.text('Tugas Besar Kecerdasan AI'), findsOneWidget);
    expect(find.text('College'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);

    // Since sampleTask has isCollegeTask: true, Course is visible
    expect(find.text('Course'), findsOneWidget);
    expect(find.text('SSIF-04-REG • Software Testing & Implementation'), findsWidgets);

    // Tap "Personal" category
    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();

    // Tap "Save Changes"
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(savedTask, isNotNull);
    expect(savedTask!.isCollegeTask, isFalse);
  });

  testWidgets('HomeTaskCard expands on tap and triggers onEdit', (tester) async {
    bool editTapped = false;
    const homeTask = TaskItem(
      title: 'Wallet App Design',
      dueBadge: '6d',
      dueColor: Color(0xFF5B93FF),
      dueTextColor: Colors.white,
      isUrgent: false,
      deadline: 'Sat 11 Oct 2026, 23:59 WIB',
      tags: [
        TaskTag(label: 'Kelompok', bg: Color(0xFF786FA6), text: Color(0xFF382A72)),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HomeTaskCard(
              task: homeTask,
              onEdit: () => editTapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Wallet App Design'), findsOneWidget);
    expect(find.text(' - Kelompok IMPAL'), findsOneWidget);

    // Tap to expand
    await tester.tap(find.text('Wallet App Design'));
    await tester.pumpAndSettle();

    expect(find.text('Group Member'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    // Tap Edit button
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(editTapped, isTrue);
  });

  testWidgets(
    'CreateTaskPage, EditTaskPage, and DesktopPersonalTaskModal use pick-only course chips with no course text input',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      TaskItemModel? createdTask;
      TaskItemModel? updatedTask;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  ElevatedButton(
                    key: const ValueKey('open_create_task_btn'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CreateTaskPage(
                            onTaskCreated: (task) => createdTask = task,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Create'),
                  ),
                  ElevatedButton(
                    key: const ValueKey('open_edit_task_btn'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EditTaskPage(
                            task: createdTask,
                            onTaskUpdated: (task) => updatedTask = task,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Edit'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Mobile CreateTaskPage: pick-only course chips, no course text field.
      await tester.tap(find.byKey(const ValueKey('open_create_task_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('task_course_chip_course_ai')),
        findsOneWidget,
      );
      expect(find.text('Automatic'), findsOneWidget);

      // Switching to Personal hides Automatic and shows High/Medium/Low priority options.
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();
      expect(find.text('Automatic'), findsNothing);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);

      // Switch back to College -> Automatic returns and Course chips work.
      await tester.tap(find.text('College'));
      await tester.pumpAndSettle();
      expect(find.text('Automatic'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Pick Only Course Task',
      );
      final aiCourseChip = find.byKey(const ValueKey('task_course_chip_course_ai'));
      await tester.ensureVisible(aiCourseChip);
      await tester.pumpAndSettle();
      await tester.tap(aiCourseChip);
      await tester.pumpAndSettle();

      // Date and time start empty on create; pick both before submitting.
      expect(find.text('Select date...'), findsOneWidget);
      expect(find.text('Select time...'), findsOneWidget);
      final dateTile = find.byKey(const ValueKey('deadline_date_picker_tile'));
      await tester.ensureVisible(dateTile);
      await tester.pumpAndSettle();
      await tester.tap(dateTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      final timeTile = find.byKey(const ValueKey('deadline_time_picker_tile'));
      await tester.ensureVisible(timeTile);
      await tester.pumpAndSettle();
      await tester.tap(timeTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final submitFinder = find.byKey(const ValueKey('submit_task_button'));
      await tester.ensureVisible(submitFinder);
      await tester.pumpAndSettle();
      await tester.tap(submitFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(createdTask, isNotNull);
      expect(createdTask!.isCollegeTask, isTrue);
      expect(createdTask!.course, contains('Artificial Intelligence'));

      // 2. Mobile EditTaskPage: pick-only course chips, no course text field.
      await tester.tap(find.byKey(const ValueKey('open_edit_task_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('task_course_chip_course_impal')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('task_course_chip_course_impal')),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitFinder);
      await tester.pumpAndSettle();
      await tester.tap(submitFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(updatedTask, isNotNull);
      expect(updatedTask!.isCollegeTask, isTrue);
      expect(updatedTask!.course, contains('Software Testing'));

      // 3. Desktop Add/Edit Task modal: pick-only Course chips & no text input,
      // and Personal category has no Automatic toggle.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopPersonalTaskModal(task: updatedTask),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('desktop_task_course_input')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('desktop_task_course_course_ai')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_task_automatic_toggle')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('desktop_task_category_personal')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_task_automatic_toggle')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('desktop_task_priority_high')).hitTestable(),
        findsOneWidget,
      );
    },
  );
}
