import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_dropdown_field.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_member_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/assignee_dropdown.dart';

void main() {
  testWidgets(
      'ImpalDropdownField opens FoldDownMenu overlay, selects item, and closes without shifting layout',
      (tester) async {
    String? selected = 'a';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ImpalDropdownField<String>(
                      value: selected,
                      hintText: 'Choose option',
                      items: const [
                        DropdownMenuItem(value: 'a', child: Text('Option Alpha')),
                        DropdownMenuItem(value: 'b', child: Text('Option Beta')),
                        DropdownMenuItem(value: 'c', child: Text('Option Gamma')),
                      ],
                      onChanged: (val) => setState(() => selected = val),
                    ),
                    const SizedBox(height: 12),
                    const Text('Below Marker'),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    final belowBefore = tester.getTopLeft(find.text('Below Marker')).dy;
    expect(find.text('Option Alpha'), findsOneWidget);
    expect(find.text('Option Beta'), findsNothing);

    // Open dropdown
    await tester.tap(find.text('Option Alpha'));
    await tester.pumpAndSettle();

    // Layout below must NOT shift
    final belowDuring = tester.getTopLeft(find.text('Below Marker')).dy;
    expect(belowDuring, equals(belowBefore));

    // Fold rows appear in overlay with 3D Transform
    expect(find.text('Option Beta'), findsOneWidget);
    expect(find.text('Option Gamma'), findsOneWidget);

    // Select Option Beta
    await tester.tap(find.text('Option Beta'));
    await tester.pumpAndSettle();

    expect(selected, equals('b'));
    expect(find.text('Option Gamma'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AssigneeDropdown toggles with 3D FoldDownMenu animation and multi-selects',
      (tester) async {
    const members = [
      TeamMemberModel(id: '1', name: 'Raka', avatarColor: Colors.blue),
      TeamMemberModel(id: '2', name: 'Sinta', avatarColor: Colors.orange),
    ];
    List<TeamMemberModel> selected = [];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: AssigneeDropdown(
                  members: members,
                  selectedMembers: selected,
                  onMembersChanged: (list) => setState(() => selected = list),
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Raka'), findsOneWidget);
    await tester.tap(find.text('Raka'));
    await tester.pumpAndSettle();
    expect(selected.length, equals(1));

    // Collapse header
    await tester.tap(find.text('Raka').first);
    await tester.pumpAndSettle();
    expect(find.text('Sinta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ImpalDropdownField auto-flips upward when positioned near bottom edge',
      (tester) async {
    String? selected = '1';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ImpalDropdownField<String>(
                    value: selected,
                    items: const [
                      DropdownMenuItem(value: '1', child: Text('Bottom One')),
                      DropdownMenuItem(value: '2', child: Text('Bottom Two')),
                      DropdownMenuItem(value: '3', child: Text('Bottom Three')),
                    ],
                    onChanged: (val) => setState(() => selected = val),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final headerTop = tester.getTopLeft(find.text('Bottom One')).dy;
    await tester.tap(find.text('Bottom One'));
    await tester.pumpAndSettle();

    final optionTop = tester.getTopLeft(find.text('Bottom Three')).dy;
    expect(optionTop, lessThan(headerTop));

    await tester.tap(find.text('Bottom Three'));
    await tester.pumpAndSettle();
    expect(selected, equals('3'));
    expect(tester.takeException(), isNull);
  });
}
