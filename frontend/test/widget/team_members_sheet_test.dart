import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/team_member_model.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/team_members_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  final sampleMembers = [
    const TeamMemberModel(
      id: 'user_leader',
      memberId: 'mem_leader',
      name: 'Yoga Perkakas',
      avatarColor: Color(0xFFF3A683),
      role: 'Team Leader',
      email: 'yoga@student.telkomuniversity.ac.id',
      permissions: TeamPermissionKeys.defaultLeader,
    ),
    const TeamMemberModel(
      id: 'user_member',
      memberId: 'mem_1',
      name: 'Ahmad Sahroni',
      avatarColor: Color(0xFF63CDDA),
      role: 'Member',
      email: 'sahroni@student.telkomuniversity.ac.id',
      permissions: TeamPermissionKeys.defaultMember,
    ),
  ];

  Widget buildHost({
    required List<TeamMemberModel> members,
    ValueChanged<List<TeamMemberModel>>? onMembersChanged,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => TeamMembersSheet.show(
                  context,
                  teamLookupKey: 'TEAM_TEST',
                  currentUserName: 'Yoga Perkakas',
                  initialMembers: members,
                  onMembersChanged: onMembersChanged,
                ),
                child: const Text('Open Members'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('swipe left on member reveals Permission & Kick and saves checkbox permissions', (tester) async {
    List<TeamMemberModel>? latestMembers;
    await tester.pumpWidget(
      buildHost(
        members: sampleMembers,
        onMembersChanged: (updated) => latestMembers = updated,
      ),
    );

    await tester.tap(find.text('Open Members'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('mobile_team_members_sheet')), findsOneWidget);
    expect(find.text('Team Members (2)'), findsOneWidget);

    // Leader cannot be swiped, non-leader member has swipe wrapper
    expect(find.byKey(const ValueKey('member_swipe_user_leader')), findsNothing);
    expect(find.byKey(const ValueKey('member_swipe_user_member')), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('member_swipe_user_member')), const Offset(-180, 0));
    await tester.pumpAndSettle();

    expect(find.text('Permission'), findsOneWidget);
    expect(find.text('Kick'), findsOneWidget);

    // Open stacked permission sheet (parent Team Members sheet remains stacked underneath)
    await tester.tap(find.text('Permission'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('mobile_member_permissions_sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile_team_members_sheet')), findsOneWidget);
    expect(find.text('Member Permissions'), findsOneWidget);
    expect(find.text('Manage Tasks'), findsOneWidget);
    expect(find.text('Manage Milestones'), findsOneWidget);
    expect(find.text('Manage Meetings / Schedule'), findsOneWidget);
    expect(find.text('Manage Members'), findsOneWidget);

    // All permission sections start collapsed; expand Manage Tasks first
    final tasksGroupToggle =
        find.byKey(const ValueKey('perm_group_toggle_Manage Tasks'));
    await tester.ensureVisible(tasksGroupToggle);
    await tester.pumpAndSettle();
    await tester.tap(tasksGroupToggle);
    await tester.pumpAndSettle();

    // Individual action checkboxes exist
    expect(find.byKey(const ValueKey('perm_checkbox_tasks_create')), findsOneWidget);
    expect(find.byKey(const ValueKey('perm_checkbox_tasks_edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('perm_checkbox_tasks_delete')), findsOneWidget);
    expect(find.byKey(const ValueKey('perm_checkbox_tasks_assign')), findsOneWidget);

    // Toggle tasks_assign (off), expand Manage Members dropdown, then toggle members_permissions (on)
    final tasksAssignFinder =
        find.byKey(const ValueKey('perm_checkbox_tasks_assign'));
    await tester.ensureVisible(tasksAssignFinder);
    await tester.pumpAndSettle();
    await tester.tap(tasksAssignFinder);
    await tester.pumpAndSettle();

    final membersGroupToggle =
        find.byKey(const ValueKey('perm_group_toggle_Manage Members'));
    await tester.ensureVisible(membersGroupToggle);
    await tester.pumpAndSettle();
    await tester.tap(membersGroupToggle);
    await tester.pumpAndSettle();

    final membersPermFinder =
        find.byKey(const ValueKey('perm_checkbox_members_permissions'));
    await tester.ensureVisible(membersPermFinder);
    await tester.pumpAndSettle();
    await tester.tap(membersPermFinder);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save_member_permissions_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Returned to list view and updated permissions
    expect(find.byKey(const ValueKey('team_members_list_view')), findsOneWidget);
    expect(latestMembers, isNotNull);
    final updatedMember = latestMembers!.firstWhere((m) => m.id == 'user_member');
    expect(updatedMember.hasPermission(TeamPermissionKeys.tasksAssign), isFalse);
    expect(updatedMember.hasPermission(TeamPermissionKeys.tasksCreate), isTrue);
    expect(updatedMember.hasPermission(TeamPermissionKeys.membersPermissions), isTrue);

    // Let PopUpPemberitahuan auto-dismiss timer finish cleanly
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('swipe left and tap Kick removes member after confirmation', (tester) async {
    List<TeamMemberModel>? latestMembers;
    await tester.pumpWidget(
      buildHost(
        members: sampleMembers,
        onMembersChanged: (updated) => latestMembers = updated,
      ),
    );

    await tester.tap(find.text('Open Members'));
    await tester.pumpAndSettle();

    await tester.drag(find.byKey(const ValueKey('member_swipe_user_member')), const Offset(-180, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kick'));
    await tester.pumpAndSettle();

    expect(find.text('Kick Ahmad Sahroni?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Team Members (1)'), findsOneWidget);
    expect(find.text('Ahmad Sahroni'), findsNothing);
    expect(latestMembers?.length, 1);

    await tester.pump(const Duration(seconds: 4));
  });
}
