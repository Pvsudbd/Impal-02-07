import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/pop_up_join_team.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PopUpJoinTeam 4-Char Lookup Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('Shows ALREADY JOINED when 4-char code matches an already joined team',
        (tester) async {
      TeamRepository().clear();
      TeamRepository().addTeam(
        const TeamModel(
          id: 'grp_joined_1',
          name: 'Kelompok Test',
          inviteCode: 'ABCD',
          memberColors: [Color(0xFFFF5E4D)],
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PopUpJoinTeam(),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('join_team_code_input')),
        'ABCD',
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const ValueKey('join_team_already_joined_banner')),
        findsOneWidget,
      );
      expect(find.text('ALREADY JOINED'), findsOneWidget);
    });

    testWidgets('Shows TEAM INVITE CODE fallback when offline/no-token and code is unknown',
        (tester) async {
      TeamRepository().clear();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PopUpJoinTeam(),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('join_team_code_input')),
        'ZZZZ',
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byKey(const ValueKey('join_team_not_found_banner')),
        findsOneWidget,
      );
      expect(find.text('TEAM INVITE CODE'), findsOneWidget);
    });

    testWidgets('Shows vertical blinking cursor on active code box while typing and deleting',
        (tester) async {
      TeamRepository().clear();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PopUpJoinTeam(),
          ),
        ),
      );

      final inputFinder = find.byKey(const ValueKey('join_team_code_input'));
      await tester.tap(inputFinder);
      await tester.pump();
      expect(find.byKey(const ValueKey('code_box_cursor_0')), findsOneWidget);

      await tester.enterText(inputFinder, 'AB');
      await tester.pump();
      expect(find.byKey(const ValueKey('code_box_cursor_2')), findsOneWidget);

      // Deleting back 1 char moves cursor back to box 1
      await tester.enterText(inputFinder, 'A');
      await tester.pump();
      expect(find.byKey(const ValueKey('code_box_cursor_1')), findsOneWidget);
    });
  });
}
