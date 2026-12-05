import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/models/course_rubric_model.dart';
import 'package:impal_smart_todolist/presentation/features/smart_system/models/course_rubric_repository.dart';
import 'package:impal_smart_todolist/presentation/features/team/models/desktop_team_directory_models.dart';
import 'package:impal_smart_todolist/presentation/features/team/widgets/desktop/desktop_group_directory_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final rubricRepo = CourseRubricRepository();
    await rubricRepo.init();
    for (final existing in List<CourseRubricModel>.from(rubricRepo.courses)) {
      await rubricRepo.deleteCourse(existing.id);
    }
    await rubricRepo.addCourse(
      courseCode: 'IF202',
      courseName: 'Database Systems',
      credits: 3,
    );
    final addedCourse = rubricRepo.courses.firstWhere(
      (c) => c.courseCode == 'IF202',
    );
    await rubricRepo.addComponent(
      courseId: addedCourse.id,
      name: 'Final Project',
      weightPercent: 40,
      assignedTeamId: 't2',
      assignedTeamName: 'Beta Crew',
    );
  });

  final sampleTeams = [
    const DesktopTeamCardData(
      id: 't1',
      name: 'Alpha Squad',
      subtitle: '3 members',
      badgeLabel: 'Lead',
      badgeBgColor: Color(0xFFFA6144),
      badgeTextColor: Colors.white,
      category: TeamDirectoryCategory.mataKuliah,
      members: [
        TeamMemberAvatar(initials: 'AL', bgColor: Color(0xFF5B93FF)),
      ],
      completedTasks: 1,
      totalTasks: 3,
      progressColor: Color(0xFFFA6144),
      percentTextColor: Color(0xFFFA6144),
      inviteCode: 'CODE1',
    ),
    const DesktopTeamCardData(
      id: 't2',
      name: 'Beta Crew',
      subtitle: '5 members',
      badgeLabel: 'Member',
      badgeBgColor: Color(0xFF383F4F),
      badgeTextColor: Colors.white,
      category: TeamDirectoryCategory.mataKuliah,
      members: [
        TeamMemberAvatar(initials: 'BT', bgColor: Color(0xFF10B981)),
      ],
      completedTasks: 2,
      totalTasks: 2,
      progressColor: Color(0xFF10B981),
      percentTextColor: Color(0xFF10B981),
      inviteCode: 'CODE2',
    ),
  ];

  testWidgets(
      'DesktopGroupDirectoryView renders 3-pane layout with Views & assigned Courses sidebar without overflow',
      (tester) async {
    for (final size in const [Size(1440, 980), Size(1024, 768)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopGroupDirectoryView(
              teams: sampleTeams,
              onTeamSelected: (_) {},
              onJoinByCode: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Views'), findsOneWidget);
      expect(find.text('All Teams'), findsOneWidget);
      expect(find.text('Active Tasks'), findsOneWidget);
      expect(find.text('Lead / Created'), findsOneWidget);
      expect(find.text('Member'), findsOneWidget);
      expect(find.text('Courses'), findsOneWidget);
      // Linked course appears under Courses; member-count subtitles must NOT
      expect(find.text('Database Systems'), findsOneWidget);
      expect(find.text('Alpha Squad'), findsOneWidget);
      expect(find.text('Beta Crew'), findsOneWidget);
    }

    // Filter by Active Tasks -> only Alpha Squad (2 active) remains
    await tester.tap(find.text('Active Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha Squad'), findsOneWidget);
    expect(find.text('Beta Crew'), findsNothing);

    // Filter by Lead / Created -> Alpha Squad
    await tester.tap(find.text('Lead / Created'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha Squad'), findsOneWidget);
    expect(find.text('Beta Crew'), findsNothing);

    // Filter by Member -> Beta Crew
    await tester.tap(find.text('Member'));
    await tester.pumpAndSettle();
    expect(find.text('Beta Crew'), findsOneWidget);
    expect(find.text('Alpha Squad'), findsNothing);

    // Reset to All Teams, then filter by assigned course Database Systems -> only Beta Crew remains
    await tester.tap(find.text('All Teams'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Database Systems'));
    await tester.pumpAndSettle();
    expect(find.text('Beta Crew'), findsOneWidget);
    expect(find.text('Alpha Squad'), findsNothing);

    addTearDown(() => tester.binding.setSurfaceSize(null));
  });
}
