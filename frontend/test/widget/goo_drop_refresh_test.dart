import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_goo_drop_refresh.dart';
import 'package:impal_smart_todolist/presentation/features/dashboard/widgets/home_header.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/smart_priority_page.dart';

void main() {
  group('ImpalGooDropRefresh Tests', () {
    testWidgets(
        'Pulling past threshold triggers onRefresh and shows goo drop indicator (Clamping)',
        (tester) async {
      int refreshCount = 0;
      final completer = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImpalGooDropRefresh(
              onRefresh: () async {
                refreshCount++;
                await completer.future;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => SizedBox(
                        height: 80,
                        child: Text('Item $i'),
                      ),
                      childCount: 5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(200, 150));
      await gesture.moveBy(const Offset(0, 220));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('goo_drop_refresh_indicator')),
        findsOneWidget,
      );

      await gesture.up();
      await tester.pump();
      expect(refreshCount, equals(1));

      completer.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('goo_drop_refresh_indicator')),
        findsNothing,
      );
    });

    testWidgets(
        'Pulling past threshold triggers onRefresh with BouncingScrollPhysics',
        (tester) async {
      int refreshCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImpalGooDropRefresh(
              onRefresh: () async {
                refreshCount++;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => SizedBox(
                        height: 80,
                        child: Text('Item $i'),
                      ),
                      childCount: 5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 220));
      await tester.pumpAndSettle();

      expect(refreshCount, equals(1));
    });

    testWidgets('Short pull below threshold does not trigger onRefresh',
        (tester) async {
      int refreshCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ImpalGooDropRefresh(
              onRefresh: () async {
                refreshCount++;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => SizedBox(
                        height: 80,
                        child: Text('Item $i'),
                      ),
                      childCount: 5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 35));
      await tester.pumpAndSettle();

      expect(refreshCount, equals(0));
    });

    testWidgets('Respects disableAnimations (reduced motion)', (tester) async {
      int refreshCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: ImpalGooDropRefresh(
                onRefresh: () async {
                  refreshCount++;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 100, child: Text('Reduced Motion Item')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(ListView), const Offset(0, 220));
      await tester.pumpAndSettle();

      expect(refreshCount, equals(1));
    });

    testWidgets(
        'SmartPriorityPage renders Goo Drop indicator above HomeHeader when pulled',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SmartPriorityPage(userName: 'Jarvis', isEmbedded: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerFinder = find.byType(HomeHeader);
      expect(headerFinder, findsOneWidget);

      final gesture = await tester.startGesture(tester.getCenter(headerFinder));
      await gesture.moveBy(const Offset(0, 220));
      await tester.pump();

      final indicatorFinder =
          find.byKey(const ValueKey('goo_drop_refresh_indicator'));
      expect(indicatorFinder, findsOneWidget);

      final indicatorRect = tester.getRect(indicatorFinder);
      final headerRect = tester.getRect(headerFinder);
      expect(indicatorRect.top, lessThan(headerRect.top));

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 900));
    });
  });
}
