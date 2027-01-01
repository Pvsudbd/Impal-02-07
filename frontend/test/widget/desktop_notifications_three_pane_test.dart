import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/home_page.dart';
import 'package:impal_smart_todolist/presentation/features/notifikasi/models/notification_repository.dart';
import 'package:impal_smart_todolist/presentation/features/notifikasi/widgets/desktop/desktop_notifications_three_pane_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NotificationRepository.instance.reset();
  });

  Widget buildHarness(Size size, {int initialTab = 0}) {
    return MediaQuery(
      data: MediaQueryData(size: size, devicePixelRatio: 1.0),
      child: MaterialApp(
        home: HomePage(
          userName: 'Jarvis',
          initialTab: initialTab,
        ),
      ),
    );
  }

  testWidgets(
    'Desktop Notifications opens from sidebar, filters by view/category/search, marks all read, toggles detail pane, and has zero overflow at 1440x980 and 1024x768',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 980));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildHarness(const Size(1440, 980)));
      await tester.pumpAndSettle();
      // Clear any pre-existing exception from initial tab 0 if any, or check:
      expect(tester.takeException(), isNull);

      // Navigate via DesktopSidebar Notifications button (sidebar may start collapsed at 80dp)
      final sidebarNotifBtn =
          find.byKey(const ValueKey('desktop_sidebar_notifications_btn'));
      expect(sidebarNotifBtn, findsOneWidget);
      await tester.tapAt(
        tester.getTopLeft(sidebarNotifBtn) + const Offset(24, 21),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DesktopNotificationsThreePaneView), findsOneWidget);
      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('Views'), findsOneWidget);
      expect(find.text('Categories'), findsOneWidget);
      expect(find.text('Notification Details'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Filter by Unread
      await tester.tap(find.byKey(const ValueKey('notif_filter_view_unread')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Unread • All Categories'), findsOneWidget);

      // Filter by Deadline category
      await tester.tap(find.byKey(const ValueKey('notif_filter_cat_deadline')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Unread • Deadline'), findsOneWidget);

      // Search for a non-matching term -> empty state + Reset Filters
      await tester.enterText(
        find.byKey(const ValueKey('notif_inbox_search_field')),
        'xyznonexistent123',
      );
      await tester.pumpAndSettle();
      expect(find.text('No notifications match your filter'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('notif_inbox_reset_filters_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('All • All Categories'), findsOneWidget);

      // Close right detail pane, then re-open by tapping a row
      await tester.tap(
        find.byKey(const ValueKey('notif_inbox_close_detail_btn')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('notif_inbox_detail_pane')),
        findsNothing,
      );

      final firstRow = find.byKey(const ValueKey('notif_inbox_row_notif-1'));
      expect(firstRow, findsOneWidget);
      await tester.tap(firstRow);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('notif_inbox_detail_pane')),
        findsOneWidget,
      );

      // Mark All Read
      await tester.tap(
        find.byKey(const ValueKey('notif_inbox_mark_all_read_btn')),
      );
      await tester.pumpAndSettle();
      expect(NotificationRepository.instance.unreadCount, 0);
      expect(tester.takeException(), isNull);

      // Compact desktop viewport 1024x768 check (no overflow)
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpWidget(
        buildHarness(const Size(1024, 768), initialTab: 6),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DesktopNotificationsThreePaneView), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
