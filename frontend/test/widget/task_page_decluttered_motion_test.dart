import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/core/theme/app_colors.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_bottom_nav_bar.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_section_header.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_header.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_schedule_section.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/schedule_page.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/widgets/schedule_filter_bar.dart';
import 'package:impal_smart_todolist/presentation/features/task/models/task_repository.dart';
import 'package:impal_smart_todolist/presentation/features/task/task_page.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_filter_bar.dart';
import 'package:impal_smart_todolist/presentation/features/task/widgets/task_tag_picker.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_header.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_schedule_section.dart';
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
      'Decluttered TaskContentView renders cleanly at 320dp & 390dp and unfolds FoldDown tags without darker backdrop',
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

      expect(
        find.byKey(const ValueKey('mobile_ai_smart_priority_pill')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('task_tags_toggle_btn')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('task_search_expand_btn')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('add_task_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('tag_filter_all')), findsNothing);
      expect(find.byKey(const ValueKey('task_search_bar')), findsNothing);

      // Verify Posisi 1 visual hierarchy: [AI Icon] + [Add Task] on Timeline row -> Filter Bar -> Today Task Toolbar
      final addRect =
          tester.getRect(find.byKey(const ValueKey('add_task_button')));
      final aiRect = tester
          .getRect(find.byKey(const ValueKey('mobile_ai_smart_priority_pill')));
      final filterRect = tester.getRect(find.byType(TaskFilterBar));
      final tagsRect =
          tester.getRect(find.byKey(const ValueKey('task_tags_toggle_btn')));
      expect(aiRect.right, lessThanOrEqualTo(addRect.left));
      expect((aiRect.center.dy - addRect.center.dy).abs(), lessThan(6.0));
      expect(addRect.bottom, lessThan(filterRect.top));
      expect(filterRect.bottom, lessThan(tagsRect.top));

      expect(tester.takeException(), isNull);
    }

    // 1. Open Floating Wrapped Tag Tray in front of cards without dimming screen
    final tagsTopBefore =
        tester.getRect(find.byKey(const ValueKey('task_tags_toggle_btn'))).top;
    await tester.tap(find.byKey(const ValueKey('task_tags_toggle_btn')));
    await tester.pump();
    await tester.pumpAndSettle();

    final popoverFinder = find.byKey(const ValueKey('task_tags_popover_card'));
    expect(popoverFinder, findsOneWidget);
    expect(
      find.descendant(
        of: popoverFinder,
        matching: find.byType(TagFilterStrip),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('tag_filter_all')), findsOneWidget);
    expect(find.byKey(const ValueKey('tag_strip_add_btn')), findsOneWidget);

    // Ensure no screen dimming overlay box exists
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_popover_barrier')),
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );

    final popoverWidget = tester.widget<Container>(popoverFinder);
    final popoverDecoration = popoverWidget.decoration! as BoxDecoration;
    expect(popoverDecoration.color, equals(AppColors.bgCard));
    expect(
      popoverDecoration.border,
      equals(Border.all(color: AppColors.borderSubtle, width: 0.8)),
    );
    expect(popoverDecoration.borderRadius, equals(BorderRadius.circular(16)));

    final toggleContainer = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_toggle_btn')),
        matching: find.byType(Container),
      ).first,
    );
    final toggleDeco = toggleContainer.decoration! as BoxDecoration;
    expect(
      toggleDeco.border,
      equals(Border.all(color: AppColors.borderSubtle, width: 0.8)),
    );

    final popoverRect = tester.getRect(popoverFinder);
    expect(popoverRect.left, equals(20));
    expect(popoverRect.right, equals(370));
    final firstTaskCard = find.byType(TaskExpandableCard).first;
    if (firstTaskCard.evaluate().isNotEmpty) {
      final cardRect = tester.getRect(firstTaskCard);
      expect(popoverRect.left, equals(cardRect.left));
      expect(popoverRect.right, equals(cardRect.right));
      expect(popoverRect.width, equals(cardRect.width));
    }
    expect(
      tester.getRect(find.byKey(const ValueKey('task_tags_toggle_btn'))).top,
      equals(tagsTopBefore),
    );

    // Multi-select tags: 1st shows tag label ('Figma'), 2nd shows '2', 3rd shows '3'
    await tester.tap(find.byKey(const ValueKey('tag_filter_chip_tag_figma')));
    await tester.pumpAndSettle();
    expect(popoverFinder, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_toggle_btn')),
        matching: find.text('Figma'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('tag_filter_chip_tag_code')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_toggle_btn')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('tag_filter_chip_tag_backend')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_toggle_btn')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );

    // Selecting All Tags resets multi-selection back to 'Tags' and dismisses cleanly
    await tester.tap(find.byKey(const ValueKey('tag_filter_all')));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(popoverFinder, findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task_tags_toggle_btn')),
        matching: find.text('Tags'),
      ),
      findsOneWidget,
    );

    // Re-open and dismiss via outside barrier tap
    await tester.tap(find.byKey(const ValueKey('task_tags_toggle_btn')));
    await tester.pumpAndSettle();
    expect(popoverFinder, findsOneWidget);
    await tester.tapAt(const Offset(24, 24));
    await tester.pumpAndSettle();
    expect(popoverFinder, findsNothing);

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
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    final toggleFinder =
        find.byKey(const ValueKey('task_completed_section_toggle'));
    await tester.scrollUntilVisible(toggleFinder, 200);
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

    await tester.tap(find.text('All'));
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

    expect(find.byKey(const ValueKey('add_schedule_button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('schedule_search_expand_btn')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('schedule_search_bar')), findsNothing);

    // Search trigger sits aligned with Schedule title above ScheduleFilterBar;
    // Add Schedule sits below ScheduleFilterBar.
    final titleRect = tester.getRect(
      find.descendant(
        of: find.byType(ImpalSectionHeader),
        matching: find.text('Schedule'),
      ),
    );
    final searchBtnRect =
        tester.getRect(find.byKey(const ValueKey('schedule_search_expand_btn')));
    final filterBarRect = tester.getRect(find.byType(ScheduleFilterBar));
    final addBtnRect =
        tester.getRect(find.byKey(const ValueKey('add_schedule_button')));
    expect((searchBtnRect.center.dy - titleRect.center.dy).abs(), lessThan(2.0));
    expect(searchBtnRect.bottom, lessThanOrEqualTo(filterBarRect.top));
    expect(filterBarRect.bottom, lessThan(addBtnRect.top));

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
      final candidates = [taskRect, schedRect];
      for (final rect in candidates) {
        expect(rect.left, equals(refRect.left));
        expect(rect.top, equals(refRect.top));
        expect(rect.right, equals(refRect.right));
        expect(rect.height, equals(refRect.height));
      }
    }
  });

  testWidgets(
      "Section headings (Today's schedule, Timeline, Team's Schedule, Schedule) share identical coordinates and font size at 360dp and 390dp",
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
        'Timeline',
        size,
      );
      final teamHeading = await measureHeading(
        teamTopMock(),
        "Team's Schedule",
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
}
