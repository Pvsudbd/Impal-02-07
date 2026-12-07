import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/core/theme/app_colors.dart';
import 'package:impal_smart_todolist/core/widgets/task_card_title.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_bottom_nav_bar.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_schedule_card.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_section_header.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/home_page.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_categories_section.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_header.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_task_card.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_model.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/models/schedule_repository.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/schedule_form_page.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/schedule_page.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/widgets/schedule_filter_bar.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/smart_priority_page.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_repository.dart';
import 'package:impal_smart_todolist/presentation/features/task/task_page.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_filter_bar.dart';
import 'package:impal_smart_todolist/presentation/features/team/create_task_team.dart'
    hide CreateTaskPage, EditTaskPage;
import 'package:impal_smart_todolist/presentation/features/team/dashboard_team_page.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_task_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/pop_up_create_meeting.dart';
import 'package:impal_smart_todolist/presentation/features/team/pop_up_create_team.dart';
import 'package:impal_smart_todolist/presentation/features/team/pop_up_join_team.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/submission_deadline_picker.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_header.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_task_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildFilterBarHarness({
    required double width,
    bool disableAnimations = false,
  }) {
    var current = 'Today';
    return MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        disableAnimations: disableAnimations,
      ),
      child: MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: SizedBox(
                  width: width - 40,
                  child: TaskFilterBar(
                    selectedFilter: current,
                    onFilterSelected: (f) => setState(() => current = f),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget buildTaskPageHarness({
    required Size size,
    bool disableAnimations = false,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: size,
        disableAnimations: disableAnimations,
      ),
      child: const MaterialApp(
        home: Scaffold(
          body: TaskContentView(userName: 'Jarvis'),
        ),
      ),
    );
  }

  testWidgets('TaskFilterBar renders SlidingThumb with existing palette at 320dp and 390dp',
      (tester) async {
    for (final width in [320.0, 390.0]) {
      await tester.pumpWidget(buildFilterBarHarness(width: width));
      await tester.pumpAndSettle();

      for (final label in TaskFilterBar.defaultFilters) {
        expect(find.text(label), findsOneWidget);
      }
      final thumbFinder =
          find.byKey(const ValueKey('task_filter_sliding_thumb'));
      expect(thumbFinder, findsOneWidget);

      final thumbBox = tester.widget<DecoratedBox>(thumbFinder);
      final thumbDeco = thumbBox.decoration as BoxDecoration;
      expect(thumbDeco.color, AppColors.primary);

      final railContainer = tester.widget<Container>(
        find
            .ancestor(
              of: thumbFinder,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).color == AppColors.bgCard,
              ),
            )
            .first,
      );
      expect((railContainer.decoration! as BoxDecoration).color, AppColors.bgCard);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('TaskFilterBar sliding thumb glides with spring and handles retargeting',
      (tester) async {
    await tester.pumpWidget(buildFilterBarHarness(width: 390));
    await tester.pumpAndSettle();

    final thumbFinder = find.byKey(const ValueKey('task_filter_sliding_thumb'));
    final initialRect = tester.getRect(thumbFinder);

    await tester.tap(find.text('Overdue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    final midRect = tester.getRect(thumbFinder);
    expect(midRect.center.dx, greaterThan(initialRect.center.dx));

    // Mid-flight interruption back to All
    await tester.tap(find.text('All'));
    await tester.pump();
    await tester.pumpAndSettle();

    final settledAll = tester.getRect(thumbFinder);
    final allCenter = tester.getCenter(find.text('All'));
    expect((settledAll.center.dx - allCenter.dx).abs(), lessThan(2.0));
  });

  testWidgets(
      'Decluttered TaskContentView renders Home-style inline category/tag strip beneath Today Task and clean IconExpand Search at 320dp & 390dp',
      (tester) async {
    for (final size in [const Size(320, 740), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildTaskPageHarness(size: size));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
      await tester.pumpAndSettle();

      // Add Task, AI Smart Priority icon, and old Tags popover toggle are removed
      expect(
        find.byKey(const ValueKey('mobile_ai_smart_priority_pill')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('add_task_button')), findsNothing);
      expect(find.byKey(const ValueKey('task_tags_toggle_btn')), findsNothing);
      expect(find.byKey(const ValueKey('task_tags_popover_card')), findsNothing);
      expect(
        find.byKey(const ValueKey('task_search_expand_btn')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('tag_filter_all')), findsOneWidget);
      expect(find.byType(HomeCategoriesSection), findsOneWidget);
      expect(find.byKey(const ValueKey('task_search_bar')), findsNothing);

      final timelineRect = tester.getRect(find.text('Task Overview'));
      final filterRect = tester.getRect(find.byType(TaskFilterBar));
      final todayTaskRect = tester.getRect(find.text('Today Task'));
      final stripRect = tester.getRect(find.byType(HomeCategoriesSection));
      expect(timelineRect.bottom, lessThan(filterRect.top));
      expect(filterRect.bottom, lessThan(todayTaskRect.top));
      expect(stripRect.top, greaterThan(todayTaskRect.bottom));

      expect(tester.takeException(), isNull);
    }

    // 1. Multi-select inline tags & root category filter directly without any popup
    final figmaChip = find.byKey(const ValueKey('tag_filter_chip_tag_figma'));
    await tester.ensureVisible(figmaChip);
    await tester.tap(figmaChip);
    await tester.pumpAndSettle();
    final codeChip = find.byKey(const ValueKey('tag_filter_chip_tag_code'));
    await tester.ensureVisible(codeChip);
    await tester.tap(codeChip);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task_tags_popover_card')), findsNothing);

    // Tapping All resets category and multi-tag selection
    final allTagChip = find.byKey(const ValueKey('tag_filter_all'));
    await tester.ensureVisible(allTagChip);
    await tester.tap(allTagChip);
    await tester.pumpAndSettle();

    // Tapping College / Personal / Team filters by root category cleanly
    await tester.tap(find.byKey(const ValueKey('mobile_category_tab_college')));
    await tester.pumpAndSettle();
    await tester.tap(allTagChip);
    await tester.pumpAndSettle();

    // 2. Expand IconExpand Search smoothly (circle -> pill) and collapse cleanly
    final collapsedSearchRect =
        tester.getRect(find.byKey(const ValueKey('task_search_expand_btn')));
    await tester.tap(find.byKey(const ValueKey('task_search_expand_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final midSearchRect = tester
        .getRect(find.byKey(const ValueKey('task_toolbar_search_expanded')));
    expect(midSearchRect.width, greaterThan(collapsedSearchRect.width));
    // Must not steal/request focus at mid-flight before full expand finishes
    final midTextField = tester.widget<TextField>(
      find.byKey(const ValueKey('task_search_bar')),
    );
    expect(midTextField.focusNode!.hasFocus, isFalse);

    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task_search_bar')), findsOneWidget);
    expect(find.text('Search tasks...'), findsOneWidget);
    expect(midTextField.focusNode!.hasFocus, isTrue);

    await tester.tap(find.byKey(const ValueKey('task_search_collapse_btn')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task_search_expand_btn')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TaskFilterBar respects disableAnimations', (tester) async {
    await tester.pumpWidget(
      buildFilterBarHarness(width: 390, disableAnimations: true),
    );
    await tester.pump();

    final thumbFinder = find.byKey(const ValueKey('task_filter_sliding_thumb'));
    await tester.tap(find.text('Next 7 Days'));
    await tester.pump();

    final rect = tester.getRect(thumbFinder);
    final next7Center = tester.getCenter(find.text('Next 7 Days'));
    expect((rect.center.dx - next7Center.dx).abs(), lessThan(2.0));
  });

  testWidgets(
      'Completed tasks collapse into Completed (N) section at bottom and expand for reopen',
      (tester) async {
    final repo = TaskRepository();
    repo.init();
    repo.addTask(
      TaskItemModel(
        id: 'completed_drawer_test_1',
        title: 'Finished Exercise Log',
        course: 'IMPAL',
        formattedDeadline: 'Today, 23:59 WIB',
        deadlineDate: DateTime.now(),
        durationBadge: '2h',
        priority: TaskPriorityLevel.medium,
        notes: 'Already done',
        isCompleted: true,
      ),
    );
    addTearDown(() => repo.deleteTask('completed_drawer_test_1'));

    await tester.pumpWidget(buildTaskPageHarness(size: const Size(390, 844)));
    await tester.pumpAndSettle();

    // Switch to All filter so any task is included, and scroll to Completed section
    await tester.tap(
      find.descendant(
        of: find.byType(TaskFilterBar),
        matching: find.text('All'),
      ),
    );
    await tester.pumpAndSettle();

    final toggleFinder =
        find.byKey(const ValueKey('task_completed_section_toggle'));
    await tester.scrollUntilVisible(
      toggleFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(toggleFinder, findsOneWidget);
    // Collapsed by default: completed card is not rendered in viewport
    expect(find.text('Finished Exercise Log'), findsNothing);

    // Tap to expand Completed (N) drawer
    await tester.tap(toggleFinder);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('task_completed_section_list')),
        findsOneWidget);
    expect(find.text('Finished Exercise Log'), findsOneWidget);
  });

  testWidgets(
      'IconExpand Search filters live without Enter and avoids single-letter vowel noise',
      (tester) async {
    final repo = TaskRepository();
    repo.resetToDefaults();
    addTearDown(repo.clear);

    await tester.pumpWidget(buildTaskPageHarness(size: const Size(390, 844)));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(TaskFilterBar),
        matching: find.text('All'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('task_search_expand_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task_search_bar')), findsOneWidget);

    // Collapse X button must sit separately outside the search form pill
    final formRect = tester
        .getRect(find.byKey(const ValueKey('task_toolbar_search_expanded')));
    final collapseRect =
        tester.getRect(find.byKey(const ValueKey('task_search_collapse_btn')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_toolbar_search_expanded')),
        matching: find.byKey(const ValueKey('task_search_collapse_btn')),
      ),
      findsNothing,
    );
    expect(collapseRect.left, greaterThanOrEqualTo(formRect.right));

    // Typing 'i' without Enter matches only tasks starting with 'i' word/tag/course,
    // not tasks where 'i' only appears inside middle of words or hidden notes.
    await tester.enterText(find.byKey(const ValueKey('task_search_bar')), 'i');
    await tester.pumpAndSettle();
    expect(find.text('IMPAL Figma Design'), findsOneWidget);
    expect(find.text('Mobile App Testing Report'), findsNothing);
    expect(find.text('Academic Advisory Consultation'), findsNothing);

    // Tapping quick clear keeps search bar open and restores full list.
    await tester.tap(find.byKey(const ValueKey('task_search_clear_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Mobile App Testing Report'), findsOneWidget);

    // Multi-char query matches substrings across visible title/course/tag.
    await tester.enterText(
      find.byKey(const ValueKey('task_search_bar')),
      'mobile',
    );
    await tester.pumpAndSettle();
    expect(find.text('Mobile App Testing Report'), findsOneWidget);
    expect(find.text('IMPAL Figma Design'), findsNothing);
  });

  testWidgets(
      'Bottom navbar stays pinned below keyboard when software keyboard rises',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> pumpWithKeyboardInset(double bottomInset) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            viewInsets: EdgeInsets.only(bottom: bottomInset),
          ),
          child: const MaterialApp(
            home: TaskPage(isStandalone: true, userName: 'Jarvis'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpWithKeyboardInset(0);
    final navRectClosed = tester.getRect(find.byType(ImpalBottomNavBar));
    expect(navRectClosed.bottom, equals(844.0));

    await pumpWithKeyboardInset(300);
    final navRectKeyboardOpen = tester.getRect(find.byType(ImpalBottomNavBar));
    expect(navRectKeyboardOpen.bottom, equals(844.0));
    expect(navRectKeyboardOpen.top, equals(navRectClosed.top));
  });

  testWidgets(
      'ScheduleContentView also uses IconExpand Search with separated X and no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: ScheduleContentView(userName: 'Jarvis'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();

    // In-page Add Schedule CTA removed (handled by bottom bar '+' button)
    expect(find.byKey(const ValueKey('add_schedule_button')), findsNothing);
    expect(
      find.byKey(const ValueKey('schedule_search_expand_btn')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('schedule_search_bar')), findsNothing);

    // Search trigger sits aligned with Schedule title above ScheduleFilterBar.
    final titleRect = tester.getRect(
      find.descendant(
        of: find.byType(ImpalSectionHeader),
        matching: find.text('Schedule'),
      ),
    );
    final searchBtnRect =
        tester.getRect(find.byKey(const ValueKey('schedule_search_expand_btn')));
    final filterBarRect = tester.getRect(find.byType(ScheduleFilterBar));
    expect((searchBtnRect.center.dy - titleRect.center.dy).abs(), lessThan(2.0));
    expect(searchBtnRect.bottom, lessThanOrEqualTo(filterBarRect.top));

    await tester.tap(find.byKey(const ValueKey('schedule_search_expand_btn')));
    await tester.pumpAndSettle();

    final fieldFinder = find.byKey(const ValueKey('schedule_search_bar'));
    expect(fieldFinder, findsOneWidget);
    expect(tester.widget<TextField>(fieldFinder).focusNode!.hasFocus, isTrue);

    final boxRect = tester.getRect(
      find.byKey(const ValueKey('schedule_toolbar_search_expanded')),
    );
    final closeRect = tester.getRect(
      find.byKey(const ValueKey('schedule_search_collapse_btn')),
    );
    expect(closeRect.left, greaterThanOrEqualTo(boxRect.right));

    await tester.tap(find.byKey(const ValueKey('schedule_search_collapse_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('schedule_search_bar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HomeHeader renders at identical pixel coordinates across Home, Task, Team, and Schedule tabs',
      (tester) async {
    Future<Rect> measureTabHeader(Widget body, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: MaterialApp(
            home: Scaffold(
              body: SafeArea(top: true, bottom: false, child: body),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(CustomScrollView);
      if (scrollFinder.evaluate().isNotEmpty) {
        await tester.drag(scrollFinder.first, const Offset(0, 600));
        await tester.pumpAndSettle();
      }
      return tester.getRect(find.byType(HomeHeader));
    }

    // Standard Home & Team header container contract: SliverPadding(fromLTRB(20, 14, 20, 96))
    Widget homeRefHeader() => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const HomeHeader(userName: 'Jarvis'),
                ]),
              ),
            ),
          ],
        );

    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      final refRect = await measureTabHeader(homeRefHeader(), size);
      final taskRect =
          await measureTabHeader(const TaskContentView(userName: 'Jarvis'), size);
      final schedRect = await measureTabHeader(
        const ScheduleContentView(userName: 'Jarvis'),
        size,
      );
      final smartRect = await measureTabHeader(
        const SmartPriorityPage(userName: 'Jarvis', isEmbedded: true),
        size,
      );
      final candidates = [taskRect, schedRect, smartRect];
      for (final rect in candidates) {
        expect(rect.left, equals(refRect.left));
        expect(rect.top, equals(refRect.top));
        expect(rect.right, equals(refRect.right));
        expect(rect.height, equals(refRect.height));
      }
    }
  });

  testWidgets(
      'Section headings (Today\'s schedule, Task Overview, Team\'s Schedule, Schedule) share identical coordinates and font size at 360dp and 390dp',
      (tester) async {
    Future<({Rect rect, double? fontSize})> measureHeading(
      Widget body,
      String headingText,
      Size size,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: MaterialApp(
            home: Scaffold(
              body: SafeArea(top: true, bottom: false, child: body),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(CustomScrollView);
      if (scrollFinder.evaluate().isNotEmpty) {
        await tester.drag(scrollFinder.first, const Offset(0, 600));
        await tester.pumpAndSettle();
      }
      final headingFinder = find.descendant(
        of: find.byType(ImpalSectionHeader),
        matching: find.text(headingText),
      );
      expect(headingFinder, findsOneWidget);
      final textWidget = tester.widget<Text>(headingFinder);
      return (
        rect: tester.getRect(headingFinder),
        fontSize: textWidget.style?.fontSize,
      );
    }

    Widget homeTopMock() => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const HomeHeader(userName: 'Jarvis'),
                  const SizedBox(height: 16),
                  HomeScheduleSection(
                    fallbackSchedules: const [],
                    onSeeAll: () {},
                    onEditSchedule: (_) {},
                    onDeleteSchedule: (_) {},
                  ),
                ]),
              ),
            ),
          ],
        );

    Widget teamTopMock() => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const TeamHeader(userName: 'Jarvis', subtitle: 'Team List'),
                  const SizedBox(height: 16),
                  TeamScheduleSection(
                    isDashboard: false,
                    onActionTap: () {},
                    onEditSchedule: (_) {},
                    onDeleteSchedule: (_) {},
                  ),
                ]),
              ),
            ),
          ],
        );

    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      final homeHeading =
          await measureHeading(homeTopMock(), "Today's schedule", size);
      final taskHeading = await measureHeading(
        const TaskContentView(userName: 'Jarvis'),
        'Task Overview',
        size,
      );
      final teamHeading = await measureHeading(
        teamTopMock(),
        "Team's schedule",
        size,
      );
      final scheduleHeading = await measureHeading(
        const ScheduleContentView(userName: 'Jarvis'),
        'Schedule',
        size,
      );

      for (final heading in [taskHeading, teamHeading, scheduleHeading]) {
        expect(heading.fontSize, equals(homeHeading.fontSize));
        expect(heading.rect.left, equals(homeHeading.rect.left));
        expect(heading.rect.top, equals(homeHeading.rect.top));
        expect(heading.rect.height, equals(homeHeading.rect.height));
        expect(heading.rect.center.dy, equals(homeHeading.rect.center.dy));
      }
    }
  });

  testWidgets(
      'ImpalBottomNavBar uses grounded top-rounded left dock (5 icons w/ Smart Priority) + standalone Plus circle on right',
      (tester) async {
    for (final width in [320.0, 390.0]) {
      int selected = 0;
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(width, 844)),
          child: MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return ImpalBottomNavBar(
                      currentTab: selected,
                      onTabSelected: (idx) => setState(() => selected = idx),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // No text labels inside the dock even on active tab
      expect(find.text('Home'), findsNothing);
      expect(find.text('Task'), findsNothing);
      expect(find.text('Team'), findsNothing);
      expect(find.text('Schedule'), findsNothing);

      final pillThumb = find.byKey(const ValueKey('impal_nav_floating_button'));
      final aiButton =
          find.byKey(const ValueKey('impal_nav_smart_priority_button'));
      final plusButton = find.byKey(const ValueKey('impal_nav_add_button'));
      expect(pillThumb, findsOneWidget);
      expect(aiButton, findsOneWidget);
      expect(plusButton, findsOneWidget);

      final thumbRect = tester.getRect(pillThumb);
      final aiRect = tester.getRect(aiButton);
      final plusRect = tester.getRect(plusButton);

      // Capsule dock holds AI Smart Priority inside (left) while orange '+' circle
      // sits separated on the right, aligned vertically with the dock.
      expect(aiRect.left, greaterThan(thumbRect.right));
      expect(plusRect.left, greaterThan(aiRect.right));
      expect((plusRect.center.dy - aiRect.center.dy).abs(), lessThan(2.0));

      final plusContainer = tester.widget<Container>(
        find.descendant(
          of: plusButton,
          matching: find.byType(Container),
        ).first,
      );
      final plusDeco = plusContainer.decoration! as BoxDecoration;
      expect(plusDeco.shape, equals(BoxShape.circle));
      expect((plusDeco.gradient! as LinearGradient).colors.last, equals(AppColors.primary));

      for (int i = 0; i < 4; i++) {
        expect(find.byKey(ValueKey('impal_nav_tab_$i')), findsOneWidget);
      }

      // Tap Task tab and ensure active indicator slides right with zero labels
      await tester.tap(find.byKey(const ValueKey('impal_nav_tab_1')));
      await tester.pumpAndSettle();
      final nextThumbRect = tester.getRect(pillThumb);
      expect(nextThumbRect.center.dx, greaterThan(thumbRect.center.dx));
      expect(find.text('Task'), findsNothing);
      expect(tester.takeException(), isNull);
    }

    // On Home (tab 0): Plus opens FAB Fan with New Task & New Schedule along polar arc
    await tester.tap(find.byKey(const ValueKey('impal_nav_tab_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();

    final fanTaskBtn = find.byKey(const ValueKey('fab_fan_add_task_btn'));
    final fanSchedBtn = find.byKey(const ValueKey('fab_fan_add_schedule_btn'));
    expect(fanTaskBtn, findsOneWidget);
    expect(fanSchedBtn, findsOneWidget);
    expect(find.text('New Task'), findsOneWidget);
    expect(find.text('New Schedule'), findsOneWidget);

    // Speed Dial pills use Tag chip color styling (tinted fill + tag border)
    final taskPillDeco = tester
        .widget<Container>(
          find.descendant(of: fanTaskBtn, matching: find.byType(Container)).first,
        )
        .decoration! as BoxDecoration;
    final schedPillDeco = tester
        .widget<Container>(
          find
              .descendant(of: fanSchedBtn, matching: find.byType(Container))
              .first,
        )
        .decoration! as BoxDecoration;
    expect(taskPillDeco.borderRadius, equals(BorderRadius.circular(999)));
    expect(taskPillDeco.border!.top.color, equals(const Color(0xFFFA6144)));
    expect(schedPillDeco.borderRadius, equals(BorderRadius.circular(999)));
    expect(schedPillDeco.border!.top.color, equals(const Color(0xFF778BEB)));

    final plusRect =
        tester.getRect(find.byKey(const ValueKey('impal_nav_add_button')));
    final fanTaskRect = tester.getRect(fanTaskBtn);
    final fanSchedRect = tester.getRect(fanSchedBtn);
    // Speed Dial stacks vertically straight above '+', right-aligned with '+'
    expect((fanTaskRect.right - plusRect.right).abs(), lessThan(8.0));
    expect((fanSchedRect.right - plusRect.right).abs(), lessThan(8.0));
    expect(fanTaskRect.bottom, lessThan(plusRect.top));
    expect(fanSchedRect.bottom, lessThan(fanTaskRect.top));

    // Dismiss barrier closes Speed Dial cleanly
    await tester.tapAt(const Offset(40, 40));
    await tester.pumpAndSettle();
    expect(fanTaskBtn, findsNothing);
    expect(fanSchedBtn, findsNothing);
  });

  testWidgets(
      'Home FAB Fan buttons open CreateTaskPage and ScheduleFormPage cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(520, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. Tap FAB Fan -> New Task -> CreateTaskPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_fan_task'),
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fab_fan_add_task_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(CreateTaskPage), findsOneWidget);

    // 2. Tap FAB Fan -> New Schedule -> ScheduleFormPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_fan_schedule'),
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fab_fan_add_schedule_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleFormPage), findsOneWidget);
  });

  testWidgets(
      'Contextual Plus button routes Task -> CreateTaskPage, Schedule -> ScheduleFormPage, Smart Priority -> Add Course',
      (tester) async {
    tester.view.physicalSize = const Size(520, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. Tab Task -> CreateTaskPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_ctx_task'),
          home: HomePage(userName: 'Jarvis', initialTab: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add_task_button')), findsNothing);
    expect(
      find.byKey(const ValueKey('mobile_ai_smart_priority_pill')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    expect(find.byType(CreateTaskPage), findsOneWidget);

    // 2. Tab Schedule -> ScheduleFormPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_ctx_schedule'),
          home: HomePage(userName: 'Jarvis', initialTab: 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add_schedule_button')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleFormPage), findsOneWidget);

    // 3. Tab Smart Priority -> CourseEditorDialog ('Add Course'), rubric_add_course_btn hidden
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_ctx_smart'),
          home: SmartPriorityPage(userName: 'Jarvis', initialTab: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rubric_add_course_btn')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Add Course'), findsWidgets);
  });

  testWidgets(
      'HomePage removes large Smart Priority banner and navigates via bottom bar circle',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AI Smart Priority'), findsNothing);
    expect(find.text('Mamdani Active'), findsNothing);

    final aiCircle =
        find.byKey(const ValueKey('impal_nav_smart_priority_button'));
    expect(aiCircle, findsOneWidget);

    await tester.tap(aiCircle);
    await tester.pumpAndSettle();
    expect(find.text('AI Smart Priority'), findsOneWidget);
    // Bottom navbar remains visible and highlights AI Smart Priority (5th slot)
    expect(find.byType(ImpalBottomNavBar), findsOneWidget);
    final thumbRect =
        tester.getRect(find.byKey(const ValueKey('impal_nav_floating_button')));
    final aiSlotRect = tester.getRect(aiCircle);
    expect((thumbRect.center.dx - aiSlotRect.center.dx).abs(), lessThan(2.0));
  });

  testWidgets(
      'Team List Speed Dial opens Create Team & Join Team vertically above + and launches PopUpCreateTeam & PopUpJoinTeam',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. Tap Team Speed Dial -> Create Team -> PopUpCreateTeam
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          key: ValueKey('app_team_dial_create'),
          home: HomePage(userName: 'Jarvis', initialTab: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // In-page Join Team & + Create Team buttons are removed (moved into navbar Speed Dial)
    expect(find.byKey(const ValueKey('team_list_join_team_button')), findsNothing);
    expect(find.byKey(const ValueKey('team_list_create_team_button')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();

    final createBtn = find.byKey(const ValueKey('fab_fan_create_team_btn'));
    final joinBtn = find.byKey(const ValueKey('fab_fan_join_team_btn'));
    expect(createBtn, findsOneWidget);
    expect(joinBtn, findsOneWidget);

    final createPillDeco = tester
        .widget<Container>(
          find.descendant(of: createBtn, matching: find.byType(Container)).first,
        )
        .decoration! as BoxDecoration;
    final joinPillDeco = tester
        .widget<Container>(
          find.descendant(of: joinBtn, matching: find.byType(Container)).first,
        )
        .decoration! as BoxDecoration;
    expect(createPillDeco.borderRadius, equals(BorderRadius.circular(999)));
    expect(createPillDeco.border!.top.color, equals(const Color(0xFFFA6144)));
    expect(joinPillDeco.borderRadius, equals(BorderRadius.circular(999)));
    expect(joinPillDeco.border!.top.color, equals(const Color(0xFF63CDDA)));

    final plusRect =
        tester.getRect(find.byKey(const ValueKey('impal_nav_add_button')));
    final createRect = tester.getRect(createBtn);
    final joinRect = tester.getRect(joinBtn);
    expect((createRect.right - plusRect.right).abs(), lessThan(8.0));
    expect((joinRect.right - plusRect.right).abs(), lessThan(8.0));
    expect(createRect.bottom, lessThan(plusRect.top));
    expect(joinRect.bottom, lessThan(createRect.top));

    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.byType(PopUpCreateTeam), findsOneWidget);

    // 2. Tap Team Speed Dial -> Join Team -> PopUpJoinTeam
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          key: ValueKey('app_team_dial_join'),
          home: HomePage(userName: 'Jarvis', initialTab: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fab_fan_join_team_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(PopUpJoinTeam), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'CreateTaskPage opened from navbar reports backend failure cleanly instead of faking RAM-only save',
      (tester) async {
    final repo = TaskRepository();
    repo.clear();
    addTearDown(repo.clear);

    tester.view.physicalSize = const Size(520, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(520, 844)),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis', initialTab: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    expect(find.byType(CreateTaskPage), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Persistent Backend Task',
    );
    final submitBtn = find.text('Create Task').last;
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Without auth token/backend, CreateTaskPage stays open with warning rather than
    // adding a volatile RAM task that disappears after refresh.
    expect(find.byType(CreateTaskPage), findsOneWidget);
    expect(find.text('Failed to Save Task'), findsOneWidget);
    expect(repo.tasks, isEmpty);
  });

  testWidgets(
      'Mobile DashboardTeamPage removes inline Create Task & Create Meeting buttons and routes navbar Speed Dial to CreateTaskTeamPage & PopUpCreateMeeting',
      (tester) async {
    TeamRepository().reset();
    tester.view.physicalSize = const Size(540, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. Embedded inside HomePage: select IMPAL Team -> DashboardTeamPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(540, 844)),
        child: MaterialApp(
          key: ValueKey('app_team_dash_embedded'),
          home: HomePage(userName: 'Jarvis', initialTab: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('IMPAL Team').first);
    await tester.pumpAndSettle();
    expect(find.byType(DashboardTeamPage), findsOneWidget);

    expect(find.byKey(const ValueKey('dashboard_create_task_button')), findsNothing);
    expect(find.byKey(const ValueKey('dashboard_create_meeting_button')), findsNothing);
    expect(find.text('+ Create Task'), findsNothing);
    expect(find.text('+ Create Meeting'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();

    final teamTaskBtn = find.byKey(const ValueKey('fab_fan_team_add_task_btn'));
    final teamMeetBtn =
        find.byKey(const ValueKey('fab_fan_team_create_meeting_btn'));
    expect(teamTaskBtn, findsOneWidget);
    expect(teamMeetBtn, findsOneWidget);

    await tester.tap(teamMeetBtn);
    await tester.pumpAndSettle();
    expect(find.byType(PopUpCreateMeeting), findsOneWidget);

    // 2. Standalone DashboardTeamPage: Speed Dial Create Task -> CreateTaskTeamPage
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(540, 844)),
        child: MaterialApp(
          key: ValueKey('app_team_dash_standalone'),
          home: DashboardTeamPage(
            userName: 'Jarvis',
            teamName: 'IMPAL Team',
            teamCode: '7X29',
            isStandalone: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dashboard_create_task_button')), findsNothing);
    expect(find.byKey(const ValueKey('dashboard_create_meeting_button')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('impal_nav_add_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('fab_fan_team_add_task_btn')));
    await tester.pumpAndSettle();
    expect(find.byType(CreateTaskTeamPage), findsOneWidget);
  });

  testWidgets(
      'Mobile Home embeds category/tag filter strip directly beneath Ongoing Task heading without standalone Categories header',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Categories'), findsNothing);
    expect(find.byKey(const ValueKey('mobile_add_category_btn')), findsNothing);
    final ongoingRect = tester.getRect(find.text('Ongoing Task'));
    final filterRect = tester.getRect(find.byType(HomeCategoriesSection));
    expect(filterRect.top, greaterThan(ongoingRect.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      "Mobile Home scrolls Today's schedule slower (parallax) while Ongoing Task scrolls at normal speed and respects disableAnimations",
      (tester) async {
    TaskRepository().resetToDefaults();
    addTearDown(TaskRepository().clear);

    Future<({double scheduleDelta, double ongoingDelta})> measureScroll({
      required bool disableAnimations,
    }) async {
      tester.view.physicalSize = const Size(390, 620);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 620),
            disableAnimations: disableAnimations,
          ),
          child: MaterialApp(
            key: ValueKey('home_parallax_app_$disableAnimations'),
            home: const HomePage(userName: 'Jarvis', initialTab: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scheduleBefore = tester.getRect(find.text("Today's schedule"));
      final ongoingBefore = tester.getRect(find.text('Ongoing Task'));

      await tester.drag(
        find.byKey(const ValueKey('home_dashboard_scroll')),
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();

      final scheduleAfter = tester.getRect(find.text("Today's schedule"));
      final ongoingAfter = tester.getRect(find.text('Ongoing Task'));

      final scrollView = tester.widget<CustomScrollView>(
        find.byKey(const ValueKey('home_dashboard_scroll')),
      );
      expect(scrollView.paintOrder, SliverPaintOrder.lastIsTop);
      final sheet = tester.widget<Container>(
        find.byKey(const ValueKey('home_ongoing_foreground_sheet')),
      );
      final sheetDeco = sheet.decoration as BoxDecoration;
      expect(sheetDeco.color, equals(AppColors.bgPrimary));
      expect(sheetDeco.boxShadow, isNull);

      expect(tester.takeException(), isNull);
      return (
        scheduleDelta: scheduleBefore.top - scheduleAfter.top,
        ongoingDelta: ongoingBefore.top - ongoingAfter.top,
      );
    }

    final parallax = await measureScroll(disableAnimations: false);
    expect(parallax.ongoingDelta, greaterThan(40));
    expect(parallax.scheduleDelta, greaterThan(0));
    // Parallax speed (~0.45x) should be clearly slower than normal 1.0x speed
    expect(parallax.scheduleDelta, lessThan(parallax.ongoingDelta * 0.6));

    final reducedMotion = await measureScroll(disableAnimations: true);
    expect(reducedMotion.ongoingDelta, greaterThan(40));
    expect(
      (reducedMotion.scheduleDelta - reducedMotion.ongoingDelta).abs(),
      lessThan(2.0),
    );
  });

  testWidgets(
      'Mobile Home full-bleed schedule carousel matches HomeTaskCard width and peeks next card at right edge',
      (tester) async {
    TaskRepository().resetToDefaults();
    final scheduleRepo = ScheduleRepository();
    scheduleRepo.init();
    final now = DateTime.now();
    await scheduleRepo.addSchedule(ScheduleModel(
      id: 'home_fullbleed_future',
      title: 'Full Bleed Late Session',
      type: 'Lecture',
      location: 'Room Z',
      date: now,
      timeStart: '23:45',
      timeEnd: '23:55',
    ));
    addTearDown(() async {
      TaskRepository().clear();
      await scheduleRepo.deleteSchedule('home_fullbleed_future');
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 844)),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Ensure carousel is positioned at card 0 so card 0 aligns cleanly and card 1 peeks right
    final scrollView = tester.widget<SingleChildScrollView>(
      find.byKey(const ValueKey('today_schedules_horizontal_scroll')),
    );
    scrollView.controller!.jumpTo(0);
    await tester.pumpAndSettle();

    final firstTaskRect = tester.getRect(find.byType(HomeTaskCard).first);
    final firstScheduleBody = find
        .descendant(
          of: find.byType(ImpalScheduleCard).at(0),
          matching: find.byType(Material),
        )
        .first;
    final secondScheduleBody = find
        .descendant(
          of: find.byType(ImpalScheduleCard).at(1),
          matching: find.byType(Material),
        )
        .first;

    final firstScheduleRect = tester.getRect(firstScheduleBody);
    final secondScheduleRect = tester.getRect(secondScheduleBody);

    // Active schedule card aligns pixel-for-pixel left and right with Task card (20..370)
    expect(firstScheduleRect.left, closeTo(firstTaskRect.left, 0.5));
    expect(firstScheduleRect.right, closeTo(firstTaskRect.right, 0.5));
    expect(firstScheduleRect.width, closeTo(firstTaskRect.width, 0.5));

    // Next schedule card visibly peeks inside the 390dp right edge (~12dp visible)
    expect(secondScheduleRect.left, greaterThan(firstScheduleRect.right));
    expect(secondScheduleRect.left, lessThan(390.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HomePage displays team tasks assigned to current user by name or auth_user_id across all teams and excludes unassigned/others',
      (tester) async {
    SharedPreferences.setMockInitialValues({'auth_user_id': 'usr-99'});
    TaskRepository().resetToDefaults();
    final teamRepo = TeamRepository();
    teamRepo.reset();
    teamRepo.addTeam(
      const TeamModel(
        id: 'team_custom_9',
        name: 'Squad Sembilan',
        inviteCode: 'SQ09',
        memberColors: [Color(0xFF63CDDA), Color(0xFFFA6144)],
      ),
    );
    final teamTaskRepo = TeamTaskRepository();
    teamTaskRepo.resetToDefaults();
    addTearDown(() {
      TaskRepository().clear();
      teamTaskRepo.resetToDefaults();
      teamRepo.reset();
    });

    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(390, 900)),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Add assigned by userId (name differs), assigned by name, unassigned, and other member
    teamTaskRepo.addTask(
      'team_custom_9',
      const TeamTaskModel(
        id: 'assigned_by_id',
        title: 'API Team Auth Task',
        priority: TaskPriority.high,
        assignedTo: 'Alias Account',
        assignedMemberId: 'usr-99',
        assigneeColor: Color(0xFF63CDDA),
        timeRange: '10:00 WIB',
      ),
    );
    teamTaskRepo.addTask(
      'team_custom_9',
      const TeamTaskModel(
        id: 'unassigned_team',
        title: 'Unassigned Team Task Hidden',
        priority: TaskPriority.low,
        assignedTo: '',
        assigneeColor: Color(0xFF786FA6),
        timeRange: '11:00 WIB',
      ),
    );
    teamTaskRepo.addTask(
      'team_custom_9',
      const TeamTaskModel(
        id: 'other_member_team',
        title: 'Other Member Task Hidden',
        priority: TaskPriority.medium,
        assignedTo: 'Budi Santoso',
        assignedMemberId: 'usr-77',
        assigneeColor: Color(0xFFF3A683),
        timeRange: '12:00 WIB',
      ),
    );
    await tester.pumpAndSettle();

    // Assigned tasks from default '7X29' AND custom team 'team_custom_9' appear on HomePage
    // matching Task Page Team Card design (1-line "<title> - <teamName>", no profile avatars)
    expect(find.text('AI System Final Project'), findsOneWidget);
    expect(find.text('Create team UI page'), findsAtLeastNWidgets(1));
    expect(find.text('Create task form UI'), findsOneWidget);
    expect(find.text('API Team Auth Task'), findsOneWidget);
    expect(find.text(' - Kelompok IMPAL'), findsAtLeastNWidgets(3));
    expect(find.text(' - Squad Sembilan'), findsOneWidget);
    expect(find.byIcon(Icons.person_rounded), findsNothing);

    // Unassigned & other-member tasks stay excluded from HomePage
    expect(find.text('Create home UI page'), findsNothing);
    expect(find.text('Unassigned Team Task Hidden'), findsNothing);
    expect(find.text('Other Member Task Hidden'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Long task titles stay strictly 1 line with ellipsis before - TeamName on Home/Task and pure ellipsis on DashboardTeam',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const longTitle = 'Membuat UI Dashboard Analytics Yang Sangat Panjang Sekali';
    final homeTeamItem = TaskItemModel(
      id: 'team_task_long_1',
      title: longTitle,
      teamName: 'IUM',
      priority: TaskPriorityLevel.medium,
      durationBadge: 'Overdue',
      deadlineDate: DateTime(2026, 10, 18, 23, 59),
      formattedDeadline: 'Sun 18 Oct 2026, 10:00 WIB',
      memberAvatars: const [Color(0xFF63CDDA)],
      tags: const [TaskTagModel(label: 'Team', backgroundColor: Color(0xFF786FA6))],
      isAssignedToUser: true,
    );
    final shortTaskPageItem = TaskItemModel(
      id: 'team_task_short_1',
      title: 'UI',
      teamName: 'IUM',
      priority: TaskPriorityLevel.high,
      durationBadge: '12h',
      deadlineDate: DateTime(2026, 10, 18, 23, 59),
      formattedDeadline: 'Sun 18 Oct 2026, 10:00 WIB',
      memberAvatars: const [Color(0xFF63CDDA)],
      tags: const [TaskTagModel(label: 'Team', backgroundColor: Color(0xFF786FA6))],
      isAssignedToUser: true,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(320, 844)),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  HomeTaskCard(task: TaskItem.fromTaskItemModel(homeTeamItem)),
                  const SizedBox(height: 12),
                  TaskExpandableCard(task: shortTaskPageItem),
                  const SizedBox(height: 12),
                  const TeamTaskCard(
                    task: TeamTaskModel(
                      id: 'dash_long_1',
                      title: longTitle,
                      priority: TaskPriority.high,
                      assignedTo: 'Jarvis',
                      assigneeColor: Color(0xFF63CDDA),
                      timeRange: '10:00 WIB',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    // Home card: 1-line truncated title + ' - IUM' stops cleanly to the left of wide Medium+Overdue pills
    final homeTitle = find.descendant(
      of: find.byType(HomeTaskCard),
      matching: find.text(longTitle),
    );
    final homeTeamSuffix = find.descendant(
      of: find.byType(HomeTaskCard),
      matching: find.text(' - IUM'),
    );
    final mediumBadge = find.descendant(
      of: find.byType(HomeTaskCard),
      matching: find.text('Medium'),
    );
    expect(homeTitle, findsOneWidget);
    expect(homeTeamSuffix, findsOneWidget);
    expect(tester.getSize(homeTitle).height, lessThan(26.0));
    expect(tester.getSize(homeTeamSuffix).height, lessThan(26.0));
    expect(
      tester.getRect(homeTeamSuffix).right,
      lessThanOrEqualTo(tester.getRect(mediumBadge).left - 9.0),
    );

    // Short title on TaskExpandableCard: ' - IUM' hugs directly beside 'UI' on the left
    final shortTitleRect = tester.getRect(
      find.descendant(of: find.byType(TaskExpandableCard), matching: find.text('UI')),
    );
    final shortSuffixRect = tester.getRect(
      find.descendant(of: find.byType(TaskExpandableCard), matching: find.text(' - IUM')),
    );
    expect((shortSuffixRect.left - shortTitleRect.right).abs(), lessThan(1.5));

    // Verify expanding cards keeps exact same title width (0.0px shift from border width)
    final homeExpandedFinder = find.descendant(
      of: find.byType(HomeTaskCard),
      matching: find.byType(TaskCardTitle),
    );
    final homeTitleWidthBefore = tester.getSize(homeExpandedFinder).width;
    await tester.tap(homeTitle);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(homeExpandedFinder).width,
      equals(homeTitleWidthBefore),
    );

    // Dashboard Team card renders pure 1-line truncated title with no ' - IUM' suffix
    final dashTitleFinder = find.descendant(
      of: find.byType(TeamTaskCard),
      matching: find.text(longTitle),
    );
    final dashText = tester.widget<Text>(dashTitleFinder);
    expect(dashText.maxLines, equals(1));
    expect(dashText.overflow, equals(TextOverflow.ellipsis));
    expect(tester.getSize(dashTitleFinder).height, lessThan(26.0));
    expect(
      find.descendant(
        of: find.byType(TeamTaskCard),
        matching: find.text(' - IUM'),
      ),
      findsNothing,
    );

    final dashWidthBefore = tester.getSize(dashTitleFinder).width;
    await tester.tap(dashTitleFinder);
    await tester.pumpAndSettle();
    expect(tester.getSize(dashTitleFinder).width, equals(dashWidthBefore));
  });

  testWidgets(
      'Task Timeline cards + TaskFilterBar combined height matches Home ImpalScheduleCard height',
      (tester) async {
    for (final size in [const Size(320, 740), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: MaterialApp(
            home: Scaffold(
              body: HomeScheduleSection(
                horizontalPadding: 20.0,
                fallbackSchedules: const [],
                onSeeAll: () {},
                onEditSchedule: (_) {},
                onDeleteSchedule: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scheduleCardFinder = find.descendant(
        of: find.byType(ImpalScheduleCard).first,
        matching: find.byType(Material),
      ).first;
      final scheduleSize = tester.getSize(scheduleCardFinder);

      await tester.pumpWidget(buildTaskPageHarness(size: size));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      final highCardRect = tester.getRect(
        find.ancestor(
          of: find.text('High'),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final filterBarRect = tester.getRect(find.byType(TaskFilterBar));
      final combinedHeight = filterBarRect.bottom - highCardRect.top;
      final combinedWidth = filterBarRect.width;

      // Filter bar is slimmer (32dp) while High/Medium/Low cards are larger (64dp)
      final reason =
          'size=$size schedule=$scheduleSize highCard=${highCardRect.size} filter=${filterBarRect.size} combined=$combinedHeight';
      expect(filterBarRect.height, equals(32.0), reason: reason);
      expect(highCardRect.height, greaterThan(filterBarRect.height), reason: reason);
      expect((combinedWidth - scheduleSize.width).abs(), lessThanOrEqualTo(0.5), reason: reason);
      expect((combinedHeight - scheduleSize.height).abs(), lessThanOrEqualTo(0.5), reason: reason);
    }
  });

  testWidgets(
      'Today Task heading position/font and card spacing match Ongoing Task on HomePage',
      (tester) async {
    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    TaskRepository().resetToDefaults();
    addTearDown(TaskRepository().clear);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: Scaffold(
            body: HomePage(key: ValueKey('home_tab_align'), userName: 'Jarvis', initialTab: 0),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final homeHeaderRect = tester.getRect(find.byType(HomeHeader));
    final homeSchedHdrRect = tester.getRect(find.text("Today's schedule"));
    final ongoingText = tester.widget<Text>(find.text('Ongoing Task'));
    final ongoingRect = tester.getRect(find.text('Ongoing Task'));
    final homeCatRect = tester.getRect(find.byType(HomeCategoriesSection));
    final homeCardBoxes = find.descendant(
      of: find.byType(HomeTaskCard),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(16),
      ),
    );
    expect(homeCardBoxes, findsAtLeastNWidgets(2));
    final homeCard1Rect = tester.getRect(homeCardBoxes.at(0));
    final homeGap = tester.getRect(homeCardBoxes.at(1)).top -
        tester.getRect(homeCardBoxes.at(0)).bottom;

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: Scaffold(
            body: HomePage(key: ValueKey('task_tab_align'), userName: 'Jarvis', initialTab: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final taskHeaderRect = tester.getRect(find.byType(HomeHeader));
    final timelineHdrRect = tester.getRect(find.text('Task Overview'));
    final highCardRect = tester.getRect(
      find.ancestor(of: find.text('High'), matching: find.byType(AnimatedContainer)),
    );
    final filterBarRect = tester.getRect(find.byType(TaskFilterBar));
    final todayText = tester.widget<Text>(find.text('Today Task'));
    final todayRect = tester.getRect(find.text('Today Task'));
    final taskCatRect = tester.getRect(find.byType(HomeCategoriesSection));
    final taskCardBoxes = find.descendant(
      of: find.byType(TaskExpandableCard),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(16),
      ),
    );
    expect(taskCardBoxes, findsAtLeastNWidgets(2));
    final taskCard1Rect = tester.getRect(taskCardBoxes.at(0));
    final taskGap = tester.getRect(taskCardBoxes.at(1)).top -
        tester.getRect(taskCardBoxes.at(0)).bottom;

    expect(taskHeaderRect.top, equals(homeHeaderRect.top));
    expect(timelineHdrRect.top, equals(homeSchedHdrRect.top));
    expect(filterBarRect.top, greaterThan(highCardRect.bottom));
    expect((taskCatRect.top - homeCatRect.top).abs(), lessThanOrEqualTo(0.5));
    expect((taskCard1Rect.top - homeCard1Rect.top).abs(), lessThanOrEqualTo(0.5));
    final reason = 'ongoing=$ongoingRect today=$todayRect homeGap=$homeGap taskGap=$taskGap';
    expect(todayText.style?.fontSize, equals(ongoingText.style?.fontSize), reason: reason);
    expect(todayText.style?.fontWeight, equals(ongoingText.style?.fontWeight), reason: reason);
    expect(todayText.style?.color, equals(ongoingText.style?.color), reason: reason);
    expect(todayText.style?.letterSpacing, equals(ongoingText.style?.letterSpacing), reason: reason);
    expect((todayRect.left - ongoingRect.left).abs(), lessThanOrEqualTo(0.5), reason: reason);
    expect((todayRect.top - ongoingRect.top).abs(), lessThanOrEqualTo(0.5), reason: reason);
    expect(taskGap, equals(homeGap), reason: reason);
    expect(taskGap, equals(10.0), reason: reason);
  });

  testWidgets(
      'Mobile Task scrolls Task Overview slower (parallax) while Today Task covers it in front and respects disableAnimations',
      (tester) async {
    TaskRepository().resetToDefaults();
    addTearDown(TaskRepository().clear);

    Future<({double overviewDelta, double todayDelta})> measureScroll({
      required bool disableAnimations,
    }) async {
      tester.view.physicalSize = const Size(390, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 520),
            disableAnimations: disableAnimations,
          ),
          child: MaterialApp(
            key: ValueKey('task_parallax_app_$disableAnimations'),
            home: const HomePage(userName: 'Jarvis', initialTab: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(TaskFilterBar),
          matching: find.text('All'),
        ),
      );
      await tester.pumpAndSettle();

      final overviewBefore = tester.getRect(find.text('Task Overview'));
      final todayBefore = tester.getRect(find.text('All Tasks'));

      await tester.drag(
        find.byKey(const ValueKey('task_dashboard_scroll')),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();

      final overviewAfter = tester.getRect(find.text('Task Overview'));
      final todayAfter = tester.getRect(find.text('All Tasks'));

      final scrollView = tester.widget<CustomScrollView>(
        find.byKey(const ValueKey('task_dashboard_scroll')),
      );
      expect(scrollView.paintOrder, SliverPaintOrder.lastIsTop);
      final sheet = tester.widget<Container>(
        find.byKey(const ValueKey('task_today_foreground_sheet')),
      );
      final sheetDeco = sheet.decoration as BoxDecoration;
      expect(sheetDeco.color, equals(AppColors.bgPrimary));
      expect(sheetDeco.boxShadow, isNull);

      expect(tester.takeException(), isNull);
      return (
        overviewDelta: overviewBefore.top - overviewAfter.top,
        todayDelta: todayBefore.top - todayAfter.top,
      );
    }

    final parallax = await measureScroll(disableAnimations: false);
    expect(parallax.todayDelta, greaterThan(40));
    expect(parallax.overviewDelta, greaterThan(0));
    expect(parallax.overviewDelta, lessThan(parallax.todayDelta * 0.6));

    final reducedMotion = await measureScroll(disableAnimations: true);
    expect(reducedMotion.todayDelta, greaterThan(40));
    expect(
      (reducedMotion.overviewDelta - reducedMotion.todayDelta).abs(),
      lessThan(2.0),
    );
  });

  testWidgets(
      'HomePage and TaskContentView merge identical tasks with auth_user_id team tasks, unified College filter, and deadline sorting',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_user_id': 'usr_99',
    });
    final taskRepo = TaskRepository();
    taskRepo.resetToDefaults();
    final teamRepo = TeamTaskRepository();
    teamRepo.init();
    teamRepo.clear();
    addTearDown(() {
      taskRepo.clear();
      teamRepo.clear();
    });

    // Team task matched strictly by assignedMemberId (display name differs)
    teamRepo.addTask(
      'TEAM-X',
      TeamTaskModel(
        id: 'tt_uid_99',
        title: 'API Schema Audit',
        timeRange: '14:00 - 15:00 WIB',
        assignedTo: 'Alias Account',
        assignedMemberId: 'usr_99',
        assigneeColor: const Color(0xFF63CDDA),
        priority: TaskPriority.high,
        deadline: DateTime.now().add(const Duration(hours: 2)),
      ),
    );

    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: Scaffold(
            body: HomePage(
              key: ValueKey('parity_home'),
              userName: 'Jarvis',
              initialTab: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final homeTitles = tester
        .widgetList<TaskCardTitle>(find.byType(TaskCardTitle))
        .map((w) => w.title)
        .toList();
    expect(homeTitles, contains('API Schema Audit'));

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: Scaffold(
            body: HomePage(
              key: ValueKey('parity_task'),
              userName: 'Jarvis',
              initialTab: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(TaskFilterBar),
        matching: find.text('All'),
      ),
    );
    await tester.pumpAndSettle();

    final activeTaskTitles = tester
        .widgetList<TaskExpandableCard>(find.byType(TaskExpandableCard))
        .where((c) => !c.task.isCompleted)
        .map((c) => c.task.title)
        .toList();
    expect(activeTaskTitles, equals(homeTitles));
  });

  testWidgets(
      'CreateTaskPage & EditTaskPage collapse Additional Details (Tags & Notes) cleanly and auto-expand on Edit only when populated',
      (tester) async {
    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. Add Task: Additional Details collapsed by default; horizontal Course strip
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(home: CreateTaskPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Additional Details'), findsOneWidget);
    expect(find.text('Tags & Notes (Optional)'), findsOneWidget);
    final toggleFinder = find.byKey(const ValueKey('task_form_additional_toggle'));
    expect(
      find.descendant(of: toggleFinder, matching: find.byType(Container)),
      findsNothing,
    );
    expect(
      find.descendant(of: find.byType(CreateTaskPage), matching: find.byType(Divider)),
      findsNothing,
    );
    expect(tester.getSize(toggleFinder).height, greaterThanOrEqualTo(48.0));
    final additionalFade = find.byType(AnimatedCrossFade).last;
    expect(
      tester.widget<AnimatedCrossFade>(additionalFade).crossFadeState,
      CrossFadeState.showSecond,
    );
    expect(tester.getSize(additionalFade).height, equals(0.0));
    expect(find.text('Create Task'), findsWidgets);

    final toggle = find.byKey(const ValueKey('task_form_additional_toggle'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedCrossFade>(additionalFade).crossFadeState,
      CrossFadeState.showFirst,
    );
    expect(tester.getSize(additionalFade).height, greaterThan(100.0));
    expect(find.text('Notes & Instructions'), findsOneWidget);
    expect(find.text('Hold tag to delete'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 2. Edit Task with populated notes: auto-expands Additional Details
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: size),
        child: MaterialApp(
          home: EditTaskPage(
            key: const ValueKey('edit_populated_task_page'),
            task: TaskItemModel(
              id: 'edit_pop_1',
              title: 'Prefilled Task',
              priority: TaskPriorityLevel.medium,
              durationBadge: '1d',
              durationBadgeColor: const Color(0xFF5B93FF),
              durationTextColor: Colors.white,
              deadlineDate: DateTime(2026, 12, 1, 23, 59),
              formattedDeadline: 'Tue 1 Dec 2026, 23:59 WIB',
              notes: 'Read chapter 4 carefully',
              isCollegeTask: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedCrossFade>(additionalFade).crossFadeState,
      CrossFadeState.showFirst,
    );
    expect(tester.getSize(additionalFade).height, greaterThan(100.0));
    expect(find.text('Notes & Instructions'), findsOneWidget);
    expect(find.text('Read chapter 4 carefully'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SubmissionDeadlinePicker keeps full-width 50/50 alignment with slim 38dp box at 320dp and 390dp',
      (tester) async {
    for (final width in [320.0, 390.0]) {
      final size = Size(width, 844);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size),
          child: const MaterialApp(home: CreateTaskPage()),
        ),
      );
      await tester.pumpAndSettle();

      final dateTile = find.byKey(const ValueKey('deadline_date_picker_tile'));
      final timeTile = find.byKey(const ValueKey('deadline_time_picker_tile'));
      expect(dateTile, findsOneWidget);
      expect(timeTile, findsOneWidget);

      final dateSize = tester.getSize(dateTile);
      final timeSize = tester.getSize(timeTile);
      final dateBox = tester.getSize(
        find.descendant(of: dateTile, matching: find.byType(Container)),
      );
      final timeBox = tester.getSize(
        find.descendant(of: timeTile, matching: find.byType(Container)),
      );

      // Visual box is slim (38dp) while InkWell touch area remains >= 48dp
      expect(dateBox.height, equals(38.0));
      expect(timeBox.height, equals(38.0));
      expect(dateSize.height, greaterThanOrEqualTo(48.0));
      expect(timeSize.height, greaterThanOrEqualTo(48.0));

      // Horizontal span remains balanced 50/50 across the form width
      final pickerWidth =
          tester.getSize(find.byType(SubmissionDeadlinePicker)).width;
      expect(dateSize.width, closeTo(timeSize.width, 0.5));
      expect(dateSize.width + timeSize.width, closeTo(pickerWidth - 8.0, 4.0));
      expect(tester.takeException(), isNull);
    }
    tester.view.reset();
  });

  testWidgets(
      'CreateTaskPage pins submit button at bottom on both College and Personal modes and renames College Task to College',
      (tester) async {
    const size = Size(390, 640);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(home: CreateTaskPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('College'), findsOneWidget);
    expect(find.text('College Task'), findsNothing);
    expect(find.text('Enter task title...'), findsOneWidget);
    expect(find.text('IMPAL Architecture Analysis'), findsNothing);

    final submitBtn = find.byKey(const ValueKey('submit_task_button'));
    expect(submitBtn, findsOneWidget);
    final initialBottomY = tester.getBottomRight(submitBtn).dy;
    // Pinned near the bottom of the 640dp viewport without scrolling
    expect(initialBottomY, greaterThan(560.0));
    expect(initialBottomY, lessThanOrEqualTo(640.0));

    // Scroll form body (and switch to Personal mode) -> button stays pinned at identical Y
    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(submitBtn).dy, closeTo(initialBottomY, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Mobile HomePage supports multi-select tag filtering (2+ tags) identically to TaskPage and resets on All',
      (tester) async {
    TaskRepository().clear();
    TaskRepository().init();
    TeamRepository().reset();
    addTearDown(TaskRepository().clear);

    final repo = TaskRepository();
    repo.addTask(
      TaskItemModel(
        id: 'hm_1',
        title: 'Home Figma Task',
        priority: TaskPriorityLevel.high,
        durationBadge: '1d',
        durationBadgeColor: const Color(0xFF5B93FF),
        durationTextColor: Colors.white,
        deadlineDate: DateTime(2026, 12, 1),
        formattedDeadline: 'Tue 1 Dec 2026, 23:59 WIB',
        tags: [
          const TaskTagModel(
            label: 'Figma',
            backgroundColor: Color(0xFF6C5CE7),
            textColor: Colors.white,
          ),
        ],
      ),
    );
    repo.addTask(
      TaskItemModel(
        id: 'hm_2',
        title: 'Home Code Task',
        priority: TaskPriorityLevel.medium,
        durationBadge: '2d',
        durationBadgeColor: const Color(0xFF5B93FF),
        durationTextColor: Colors.white,
        deadlineDate: DateTime(2026, 12, 2),
        formattedDeadline: 'Wed 2 Dec 2026, 23:59 WIB',
        tags: [
          const TaskTagModel(
            label: 'Code',
            backgroundColor: Color(0xFF00B894),
            textColor: Colors.white,
          ),
        ],
      ),
    );
    repo.addTask(
      TaskItemModel(
        id: 'hm_3',
        title: 'Home Backend Task',
        priority: TaskPriorityLevel.low,
        durationBadge: '3d',
        durationBadgeColor: const Color(0xFF5B93FF),
        durationTextColor: Colors.white,
        deadlineDate: DateTime(2026, 12, 3),
        formattedDeadline: 'Thu 3 Dec 2026, 23:59 WIB',
        tags: [
          const TaskTagModel(
            label: 'Backend',
            backgroundColor: Color(0xFF0984E3),
            textColor: Colors.white,
          ),
        ],
      ),
    );

    const size = Size(390, 844);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          home: HomePage(userName: 'Jarvis', initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home Figma Task'), findsOneWidget);
    expect(find.text('Home Code Task'), findsOneWidget);
    expect(find.text('Home Backend Task'), findsOneWidget);

    final figmaChip = find.byKey(const ValueKey('tag_filter_chip_tag_figma'));
    final codeChip = find.byKey(const ValueKey('tag_filter_chip_tag_code'));
    await tester.ensureVisible(figmaChip);
    await tester.tap(figmaChip);
    await tester.pumpAndSettle();
    expect(find.text('Home Figma Task'), findsOneWidget);
    expect(find.text('Home Code Task'), findsNothing);
    expect(find.text('Home Backend Task'), findsNothing);

    // Selecting a second tag keeps Figma selected AND includes Code (multi-select)
    await tester.ensureVisible(codeChip);
    await tester.tap(codeChip);
    await tester.pumpAndSettle();
    expect(find.text('Home Figma Task'), findsOneWidget);
    expect(find.text('Home Code Task'), findsOneWidget);
    expect(find.text('Home Backend Task'), findsNothing);

    // Tapping All clears multi-tag selection and restores all tasks
    final allTab = find.byKey(const ValueKey('mobile_category_tab_all'));
    await tester.ensureVisible(allTab);
    await tester.tap(allTab);
    await tester.pumpAndSettle();
    expect(find.text('Home Figma Task'), findsOneWidget);
    expect(find.text('Home Code Task'), findsOneWidget);
    expect(find.text('Home Backend Task'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TaskContentView Next 7 Days filter excludes overdue and >7-day tasks while keeping tasks due within 7 days',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final repo = TaskRepository();
    repo.init();
    for (final existing in List<TaskItemModel>.from(repo.tasks)) {
      repo.deleteTask(existing.id);
    }

    repo.addTask(TaskItemModel(
      id: 'n7_overdue',
      title: 'Overdue High Task',
      subtitle: 'Yesterday',
      course: 'IMPAL',
      formattedDeadline: 'Yesterday',
      deadlineDate: today.subtract(const Duration(days: 2)),
      durationBadge: 'Overdue',
      priority: TaskPriorityLevel.high,
      isCollegeTask: true,
    ));
    repo.addTask(TaskItemModel(
      id: 'n7_within',
      title: 'Upcoming 3-Day Low Task',
      subtitle: 'In 3 days',
      course: 'IMPAL',
      formattedDeadline: 'In 3 days',
      deadlineDate: today.add(const Duration(days: 3)),
      durationBadge: '3d',
      priority: TaskPriorityLevel.low,
      isCollegeTask: true,
    ));
    repo.addTask(TaskItemModel(
      id: 'n7_far',
      title: 'Far 14-Day Task',
      subtitle: 'In 14 days',
      course: 'IMPAL',
      formattedDeadline: 'In 14 days',
      deadlineDate: today.add(const Duration(days: 14)),
      durationBadge: '14d',
      priority: TaskPriorityLevel.high,
      isCollegeTask: true,
    ));

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TaskContentView(userName: 'Jarvis'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next 7 Days'));
    await tester.pumpAndSettle();

    expect(find.text('Upcoming 3-Day Low Task'), findsOneWidget);
    expect(find.text('Overdue High Task'), findsNothing);
    expect(find.text('Far 14-Day Task'), findsNothing);
  });
}
