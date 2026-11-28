import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/core/services/swipe_hint_service.dart';
import 'package:impal_smart_todolist/core/widgets/task_swipe_reveal_action.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/models/dashboard_models.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_item_model.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_expandable_card.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_task_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SwipeHintService.instance.resetForTest();
  });

  tearDown(() {
    SwipeHintService.instance.resetForTest();
  });

  group('SwipeHintService', () {
    test('triggers peek hint after >= 3 opens or >= 2 hours without swipe', () async {
      final service = SwipeHintService.instance;

      service.configureForTest(appOpenCount: 2, totalUsageSeconds: 600);
      expect(service.shouldShowPeekHint(), isFalse);

      service.configureForTest(appOpenCount: 3, totalUsageSeconds: 0);
      expect(service.shouldShowPeekHint(), isTrue);

      service.configureForTest(appOpenCount: 1, totalUsageSeconds: 7200);
      expect(service.shouldShowPeekHint(), isTrue);

      await service.markPeekHintShownThisSession();
      expect(service.shouldShowPeekHint(), isFalse);
      expect(service.peekSessionsShown, 1);

      // Stops after 3 sessions total
      service.configureForTest(appOpenCount: 5, peekSessionsShown: 3);
      expect(service.shouldShowPeekHint(), isFalse);

      // Permanently stops after user performs a swipe
      service.configureForTest(appOpenCount: 5, peekSessionsShown: 0);
      expect(service.shouldShowPeekHint(), isTrue);
      await service.markSwipeUsed();
      expect(service.shouldShowPeekHint(), isFalse);
    });
  });

  group('TaskSwipeRevealAction', () {
    Widget buildTestHost({
      required VoidCallback onEdit,
      required VoidCallback onDone,
      VoidCallback? onLockedAttempt,
      bool isCompleted = false,
      bool isActionLocked = false,
      bool enablePeekHint = false,
      double width = 390,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: TaskSwipeRevealAction(
                taskTitle: 'Implement Reveal Actions',
                isCompleted: isCompleted,
                isActionLocked: isActionLocked,
                enablePeekHint: enablePeekHint,
                onEdit: onEdit,
                onDone: onDone,
                onLockedAttempt: onLockedAttempt,
                child: Container(
                  height: 84,
                  width: double.infinity,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF323846),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Implement Reveal Actions',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('swipe left reveals Edit and Done, and Edit triggers callback', (tester) async {
      bool edited = false;
      bool done = false;

      await tester.pumpWidget(
        buildTestHost(
          onEdit: () => edited = true,
          onDone: () => done = true,
        ),
      );

      expect(find.byKey(const ValueKey('swipe_reveal_edit_btn')), findsNothing);
      expect(find.byKey(const ValueKey('swipe_reveal_done_btn')), findsNothing);

      await tester.drag(
        find.text('Implement Reveal Actions'),
        const Offset(-160, 0),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('swipe_reveal_edit_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('swipe_reveal_done_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('swipe_reveal_edit_btn')));
      await tester.pumpAndSettle();

      expect(edited, isTrue);
      expect(done, isFalse);
      expect(SwipeHintService.instance.hasUsedSwipe, isTrue);
    });

    testWidgets('Done opens InlineUndo; tapping Undo cancels commit', (tester) async {
      bool done = false;

      await tester.pumpWidget(
        buildTestHost(
          onEdit: () {},
          onDone: () => done = true,
        ),
      );

      await tester.drag(
        find.text('Implement Reveal Actions'),
        const Offset(-160, 0),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('swipe_reveal_done_btn')));
      await tester.pump();

      expect(find.byKey(const ValueKey('swipe_inline_undo_bar')), findsOneWidget);
      expect(done, isFalse);

      await tester.tap(find.byKey(const ValueKey('swipe_inline_undo_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('swipe_inline_undo_bar')), findsNothing);
      expect(find.text('Implement Reveal Actions'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      expect(done, isFalse);
    });

    testWidgets('InlineUndo commits Done after 3.5s countdown', (tester) async {
      bool done = false;

      await tester.pumpWidget(
        buildTestHost(
          onEdit: () {},
          onDone: () => done = true,
        ),
      );

      await tester.drag(
        find.text('Implement Reveal Actions'),
        const Offset(-160, 0),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('swipe_reveal_done_btn')));
      await tester.pump();

      expect(done, isFalse);

      await tester.pump(const Duration(milliseconds: 3600));
      await tester.pumpAndSettle();

      expect(done, isTrue);
    });

    testWidgets('locked task triggers onLockedAttempt without InlineUndo', (tester) async {
      bool lockedCalled = false;
      bool done = false;

      await tester.pumpWidget(
        buildTestHost(
          isActionLocked: true,
          onEdit: () {},
          onDone: () => done = true,
          onLockedAttempt: () => lockedCalled = true,
        ),
      );

      await tester.drag(
        find.text('Implement Reveal Actions'),
        const Offset(-160, 0),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('swipe_reveal_done_btn')));
      await tester.pumpAndSettle();

      expect(lockedCalled, isTrue);
      expect(done, isFalse);
      expect(find.byKey(const ValueKey('swipe_inline_undo_bar')), findsNothing);
    });

    testWidgets('renders without overflow on 320dp narrow viewport and plays PeekHint once', (tester) async {
      SwipeHintService.instance.configureForTest(
        appOpenCount: 3,
        hasUsedSwipe: false,
      );

      await tester.pumpWidget(
        buildTestHost(
          width: 320,
          enablePeekHint: true,
          onEdit: () {},
          onDone: () {},
        ),
      );

      // Allow PeekHint sequence to schedule and complete cleanly.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      expect(SwipeHintService.instance.peekSessionsShown, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HomeTaskCard, TaskExpandableCard, and TeamTaskCard support RevealActions + InlineUndo', (tester) async {
      bool homeDone = false;
      bool taskEdited = false;
      bool teamDone = false;

      const homeTask = TaskItem(
        id: 'h1',
        title: 'Home Card Task',
        dueBadge: '2d',
        dueColor: Color(0xFF5B93FF),
        dueTextColor: Colors.white,
        isUrgent: false,
        deadline: 'Mon 30 Nov 2026, 23:59 WIB',
        tags: [],
        groupMembers: [],
      );

      final taskModel = TaskItemModel(
        id: 't1',
        title: 'Task Page Card',
        priority: TaskPriorityLevel.medium,
        durationBadge: '3d',
        deadlineDate: DateTime(2026, 11, 30, 23, 59),
        formattedDeadline: 'Mon 30 Nov 2026, 23:59 WIB',
        isCollegeTask: false,
        course: 'Personal',
        dateCreated: 'Mon 28 Nov 2026',
        centroidDefuzzification: 'z* = 40.0',
        centroidScale: 'scale(0-100)',
      );

      const teamTask = TeamTaskModel(
        id: 'tm1',
        title: 'Team Card Task',
        timeRange: '30 Nov 2026',
        assignedTo: 'Jarvis',
        assigneeColor: Color(0xFF5B93FF),
        priority: TaskPriority.high,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  HomeTaskCard(
                    task: homeTask,
                    onEdit: () {},
                    onDismissed: () => homeDone = true,
                  ),
                  TaskExpandableCard(
                    task: taskModel,
                    onEdit: () => taskEdited = true,
                    onToggleCompletion: () {},
                  ),
                  TeamTaskCard(
                    task: teamTask,
                    isAssignedToCurrentUser: true,
                    onEdit: () {},
                    onToggleCompletion: () => teamDone = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Swipe HomeTaskCard -> Done -> wait 3.6s -> commits
      await tester.drag(find.text('Home Card Task'), const Offset(-160, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('swipe_reveal_done_btn')));
      await tester.pump();
      expect(find.byKey(const ValueKey('swipe_inline_undo_bar')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 3600));
      await tester.pumpAndSettle();
      expect(homeDone, isTrue);

      // 2. Swipe TaskExpandableCard -> Edit
      await tester.drag(find.text('Task Page Card'), const Offset(-160, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('swipe_reveal_edit_btn')));
      await tester.pumpAndSettle();
      expect(taskEdited, isTrue);

      // 3. Swipe TeamTaskCard -> Done -> Undo -> does not commit
      await tester.drag(find.text('Team Card Task'), const Offset(-160, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('swipe_reveal_done_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('swipe_inline_undo_btn')));
      await tester.pump(const Duration(seconds: 4));
      expect(teamDone, isFalse);
    });
  });
}
