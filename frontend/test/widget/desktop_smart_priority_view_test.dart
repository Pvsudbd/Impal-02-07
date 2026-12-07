import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/profile/models/user_profile_model.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/detail_card_smart_priority.dart'
    show SmartPriorityExplainabilityDetails;
import 'package:impal_smart_todolist/presentation/features/smart_system/models/smart_priority_repository.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/widgets/desktop/desktop_smart_priority_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    UserProfileRepository().toggleFuzzyModel(true);
    UserProfileRepository().toggleScoreExplainability(true);
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(body: child),
    );
  }

  testWidgets(
      'DesktopSmartPriorityView renders 3-pane Home-style layout and switches views',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrap(const DesktopSmartPriorityView()));
    await tester.pumpAndSettle();

    // Header toggle & Left pane sections + size invariance between On & Off
    final mamdaniToggle = find.byKey(const ValueKey('desktop_sp_mamdani_toggle'));
    expect(mamdaniToggle, findsOneWidget);
    expect(find.text('Mamdani On'), findsOneWidget);
    final sizeOn = tester.getSize(mamdaniToggle);
    await tester.tap(mamdaniToggle);
    await tester.pumpAndSettle();
    expect(find.text('Mamdani Off'), findsNWidgets(2));
    final sizeOff = tester.getSize(mamdaniToggle);
    expect(sizeOff, sizeOn);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(mamdaniToggle);
    await tester.pumpAndSettle();
    expect(find.text('Mamdani On'), findsOneWidget);
    expect(find.text('Views'), findsOneWidget);
    expect(find.text('Priority Ranking'), findsWidgets);
    expect(find.text('Course Rubrics'), findsOneWidget);
    expect(find.text('Priority'), findsOneWidget);

    // Middle pane shows first ranked task & right pane shows XAI details
    final items = SmartPriorityRepository.instance.items;
    if (items.isNotEmpty) {
      expect(find.text(items.first.title), findsWidgets);
      expect(find.byType(SmartPriorityExplainabilityDetails), findsOneWidget);
    }

    // Switch to Course Rubrics view via left pane
    await tester.tap(find.text('Course Rubrics'));
    await tester.pumpAndSettle();
    expect(find.text('Course Rubrics'), findsWidgets);

    // Collapse right inspector pane via edge handle
    await tester.tap(find.byKey(const ValueKey('desktop_sp_right_detail_toggle')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('desktop_sp_right_detail_toggle')),
      findsOneWidget,
    );
  });
}
