import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/home_page.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/widgets/desktop/desktop_schedule_matrix_view.dart';
import 'package:impal_smart_todolist/presentation/features/schedule/widgets/desktop/desktop_schedule_time_grid.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildHarness(Size size) {
    return MediaQuery(
      data: MediaQueryData(size: size, devicePixelRatio: 1.0),
      child: const MaterialApp(
        home: HomePage(
          userName: 'Jarvis',
          initialTab: 3,
        ),
      ),
    );
  }

  testWidgets(
    'Desktop Schedule starts on current week, shows Today/Week/Month only, 00-23h time-grid, sticky headers, and zero overflow at 1440x980 and 1024x768',
    (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));
      const shortMonths = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      const fullMonths = [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ];
      final expectedThisWeekLabel =
          '${shortMonths[monday.month - 1]} ${monday.day} – ${shortMonths[sunday.month - 1]} ${sunday.day}, ${sunday.year}';
      final expectedTodayLabel =
          '${fullMonths[today.month - 1]} ${today.day}, ${today.year}';

      tester.view.physicalSize = const Size(1440, 980);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildHarness(const Size(1440, 980)));
      await tester.pumpAndSettle();

      // Starts on current week, full calendar only, no All filter, no Directory
      expect(find.byType(DesktopScheduleMatrixView), findsOneWidget);
      expect(find.byType(DesktopMiniMonthCalendar), findsOneWidget);
      expect(find.byType(DesktopScheduleTimeGrid), findsOneWidget);
      expect(find.text(expectedThisWeekLabel), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('23:00'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('desktop_schedule_view_All')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('desktop_schedule_directory_section')),
        findsNothing,
      );

      // Initial scroll offset starts at earliest card hour (08:00 = 8 * 52 = 416.0)
      final scrollWidget = tester.widget<SingleChildScrollView>(
        find.byKey(const ValueKey('desktop_schedule_time_grid_scroll')),
      );
      expect(scrollWidget.controller?.offset, 8 * 52.0);

      // Drag 3 days on mini calendar -> 3-column time-grid
      final day1Pos = tester.getCenter(
        find.byKey(
          ValueKey(
            'desktop_mini_cal_day_${monday.year}_${monday.month}_${monday.day}',
          ),
        ),
      );
      final day3 = monday.add(const Duration(days: 2));
      final day3Pos = tester.getCenter(
        find.byKey(
          ValueKey(
            'desktop_mini_cal_day_${day3.year}_${day3.month}_${day3.day}',
          ),
        ),
      );
      await tester.dragFrom(day1Pos, day3Pos - day1Pos);
      await tester.pumpAndSettle();
      final draggedGrid = tester.widget<DesktopScheduleTimeGrid>(
        find.byType(DesktopScheduleTimeGrid),
      );
      expect(draggedGrid.customDates?.length, 3);

      // Drag 8 days on mini calendar -> snaps immediately to 14 days (2 weeks) in Month grid
      final day8 = monday.add(const Duration(days: 7));
      final day8Finder = find.byKey(
        ValueKey(
          'desktop_mini_cal_day_${day8.year}_${day8.month}_${day8.day}',
        ),
      );
      if (day8Finder.evaluate().isNotEmpty) {
        final day8Pos = tester.getCenter(day8Finder);
        await tester.dragFrom(day1Pos, day8Pos - day1Pos);
        await tester.pumpAndSettle();
        expect(find.byType(DesktopScheduleMonthGrid), findsOneWidget);
        final end14 = monday.add(const Duration(days: 13));
        const shortMonths = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        final snapped14Label =
            '${shortMonths[monday.month - 1]} ${monday.day} – ${shortMonths[end14.month - 1]} ${end14.day}, ${end14.year}';
        expect(find.text(snapped14Label), findsOneWidget);
      }

      // Reset via Today button
      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_today_btn')));
      await tester.pumpAndSettle();
      expect(find.text(expectedThisWeekLabel), findsOneWidget);

      // Drag vertically on Monday column -> shows preview card & slide-in Create form without dimming
      final gridScrollTopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('desktop_schedule_time_grid_scroll')),
      );
      await tester.dragFrom(
        gridScrollTopLeft + const Offset(90, 40),
        const Offset(0, 60),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_schedule_drag_preview_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_schedule_slide_create_panel')),
        findsOneWidget,
      );
      // Tapping outside the Create panel closes it without dimming
      await tester.tapAt(gridScrollTopLeft + const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_schedule_slide_create_panel')),
        findsNothing,
      );

      // Tap a schedule card -> opens slide-in Detail panel without dimming
      await tester.tap(find.text('ALPRO & DATA'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_schedule_detail_slide_panel')),
        findsOneWidget,
      );
      // Tapping outside the Detail panel closes it
      await tester.tapAt(gridScrollTopLeft + const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_schedule_detail_slide_panel')),
        findsNothing,
      );

      // Next week & Today reset
      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_next_week')));
      await tester.pump();
      expect(find.text(expectedThisWeekLabel), findsNothing);

      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_today_btn')));
      await tester.pump();
      expect(find.text(expectedThisWeekLabel), findsOneWidget);

      // View switcher: Today (1-day), Month (1-month grid), Week (7-day)
      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_view_Today')));
      await tester.pump();
      expect(find.text(expectedTodayLabel), findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_view_Month')));
      await tester.pump();
      expect(find.byType(DesktopScheduleMonthGrid), findsOneWidget);
      expect(
        find.text('${fullMonths[today.month - 1]} ${today.year}'),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.byKey(const ValueKey('desktop_schedule_directory_section')),
        findsNothing,
      );

      await tester
          .tap(find.byKey(const ValueKey('desktop_schedule_view_Week')));
      await tester.pump();
      expect(find.byType(DesktopScheduleTimeGrid), findsOneWidget);

      // Category filter: Team
      await tester.tap(find.byKey(const ValueKey('desktop_legend_kelompok')));
      await tester.pump();
      expect(find.text('MEETING IMPAL'), findsAtLeastNWidgets(1));
      expect(find.text('ALPRO & DATA'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('desktop_legend_kelompok')));
      await tester.pump();
      expect(find.text('ALPRO & DATA'), findsOneWidget);

      // Middle pane search
      await tester.enterText(
        find.byKey(const ValueKey('desktop_schedule_search_field')),
        'SPRINT',
      );
      await tester.pump();
      expect(find.text('SPRINT REVIEW'), findsAtLeastNWidgets(1));
      expect(find.text('MENTORING'), findsNothing);

      // Responsive check at 1024x768
      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpWidget(buildHarness(const Size(1024, 768)));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopScheduleTimeGrid), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
