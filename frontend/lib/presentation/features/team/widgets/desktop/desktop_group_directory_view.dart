import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../common_widgets/impal_schedule_card.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../profile/models/user_profile_model.dart';
import '../../../schedule/models/schedule_model.dart';
import '../../../schedule/models/schedule_repository.dart';
import '../../../smart_system/models/course_rubric_repository.dart';
import '../../models/desktop_team_directory_models.dart';
import '../../models/team_model.dart';
import '../../models/team_repository.dart';
import '../../models/team_task_model.dart';
import '../../models/team_task_repository.dart';
import '../../pop_up_join_team.dart';
import '../team_task_card.dart';

enum _TeamDirectoryViewFilter { all, activeTasks, lead, member }

/// Desktop 3-pane Team List workspace matching Home Page's flat dark-slate
/// aesthetic (`240 dp` Left Filter Sidebar with `Views` & `Courses`, `#282D37`
/// background, `#323846` cards, collapsible Right Pane with `Today's Schedule`
/// + `Upcoming Team Deadlines` across all teams).
class DesktopGroupDirectoryView extends StatefulWidget {
  final String searchQuery;
  final String userName;
  final String? userId;
  final List<DesktopTeamCardData> teams;
  final ValueChanged<TeamModel> onTeamSelected;
  final ValueChanged<String> onJoinByCode;
  final VoidCallback? onCreateTeam;
  final VoidCallback? onOpenJoinDialog;
  final VoidCallback? onOpenScheduleTap;

  const DesktopGroupDirectoryView({
    super.key,
    this.searchQuery = '',
    this.userName = '',
    this.userId,
    required this.teams,
    required this.onTeamSelected,
    required this.onJoinByCode,
    this.onCreateTeam,
    this.onOpenJoinDialog,
    this.onOpenScheduleTap,
  });

  @override
  State<DesktopGroupDirectoryView> createState() =>
      _DesktopGroupDirectoryViewState();
}

class _DesktopGroupDirectoryViewState extends State<DesktopGroupDirectoryView> {
  final TextEditingController _searchController = TextEditingController();
  final TeamTaskRepository _teamTaskRepo = TeamTaskRepository();

  bool _isRightPaneCollapsed = false;
  _TeamDirectoryViewFilter _viewFilter = _TeamDirectoryViewFilter.all;
  String? _selectedCourseFilter;
  TaskPriority? _selectedTaskPriority;
  String? _selectedTaskTag;
  String? _resolvedUserId;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.searchQuery;
    _resolvedUserId = widget.userId;
    if (_resolvedUserId == null || _resolvedUserId!.isEmpty) {
      _teamTaskRepo.resolveCurrentUserId().then((id) {
        if (mounted && id != null && id.isNotEmpty) {
          setState(() => _resolvedUserId = id);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant DesktopGroupDirectoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery &&
        _searchController.text != widget.searchQuery) {
      _searchController.text = widget.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _activeTaskCountForTeam(DesktopTeamCardData team) {
    final allTeamTasks = _tasksForTeam(team);
    if (allTeamTasks.isNotEmpty) {
      return allTeamTasks.where((t) => !t.isDone).length;
    }
    return (team.totalTasks - team.completedTasks).clamp(0, 999);
  }

  String? _resolveCourseLabel(DesktopTeamCardData team) {
    final rubricRepo = CourseRubricRepository();
    final linked = rubricRepo.getLinkedRubricForTeam(
          teamId: team.id,
          teamName: team.name,
        ) ??
        (team.inviteCode.trim().isNotEmpty
            ? rubricRepo.getLinkedRubricForTeam(
                teamId: team.inviteCode.trim(),
                teamName: team.name,
              )
            : null);
    if (linked != null) {
      final name = linked.course.courseName.trim();
      if (name.isNotEmpty) return name;
      final code = linked.course.courseCode.trim();
      if (code.isNotEmpty) return code;
    }
    return null;
  }

  bool _isLeadTeam(DesktopTeamCardData team) {
    final teamRepo = TeamRepository();
    final profile = UserProfileRepository().profile;
    final myEmail = profile.email.trim().toLowerCase();
    final myNames = <String>{
      if (widget.userName.trim().isNotEmpty) widget.userName.trim().toLowerCase(),
      if (profile.fullName.trim().isNotEmpty)
        profile.fullName.trim().toLowerCase(),
    };

    final keys = <String>[
      if (team.inviteCode.trim().isNotEmpty) team.inviteCode.trim(),
      if (team.id.trim().isNotEmpty) team.id.trim(),
      if (team.name.trim().isNotEmpty) team.name.trim(),
    ];

    for (final key in keys) {
      final members = teamRepo.getCachedMembers(
        key,
        fallbackUserName: widget.userName,
      );
      if (members.isEmpty) continue;
      for (final m in members) {
        if (myEmail.isNotEmpty && m.email.trim().toLowerCase() == myEmail) {
          return m.isLeader;
        }
        if (myNames.contains(m.name.trim().toLowerCase())) {
          return m.isLeader;
        }
      }
    }

    final badgeLower = team.badgeLabel.trim().toLowerCase();
    return badgeLower.contains('lead') || badgeLower.contains('creat');
  }

  List<DesktopTeamCardData> get _filteredTeams {
    var list = widget.teams;

    switch (_viewFilter) {
      case _TeamDirectoryViewFilter.all:
        break;
      case _TeamDirectoryViewFilter.activeTasks:
        list = list.where((t) => _activeTaskCountForTeam(t) > 0).toList();
      case _TeamDirectoryViewFilter.lead:
        list = list.where(_isLeadTeam).toList();
      case _TeamDirectoryViewFilter.member:
        list = list.where((t) => !_isLeadTeam(t)).toList();
    }

    if (_selectedCourseFilter != null) {
      list = list
          .where((t) => _resolveCourseLabel(t) == _selectedCourseFilter)
          .toList();
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((t) {
        return t.name.toLowerCase().contains(query) ||
            t.subtitle.toLowerCase().contains(query) ||
            t.badgeLabel.toLowerCase().contains(query) ||
            t.inviteCode.toLowerCase().contains(query);
      }).toList();
    }

    return list;
  }

  Future<void> _handleJoinPressed() async {
    if (widget.onOpenJoinDialog != null) {
      widget.onOpenJoinDialog!();
      return;
    }
    final code = await PopUpJoinTeam.show(context);
    if (!mounted || code == null) return;
    widget.onJoinByCode(code);
  }

  List<TeamTaskModel> _tasksForTeam(DesktopTeamCardData team) {
    final seenIds = <String>{};
    final result = <TeamTaskModel>[];
    for (final candidate in [team.id.trim(), team.inviteCode.trim()]) {
      if (candidate.isEmpty) continue;
      for (final task in _teamTaskRepo.getTasks(candidate)) {
        if (seenIds.add(task.id)) {
          result.add(task);
        }
      }
    }
    return result;
  }

  List<({DesktopTeamCardData team, TeamTaskModel task})>
      _collectUpcomingDeadlines() {
    final entries = <({DesktopTeamCardData team, TeamTaskModel task})>[];
    final seenTaskIds = <String>{};
    final effectiveUserId = (widget.userId != null && widget.userId!.isNotEmpty)
        ? widget.userId
        : _resolvedUserId;
    final filterByAssignee = widget.userName.trim().isNotEmpty ||
        (effectiveUserId != null && effectiveUserId.trim().isNotEmpty);

    for (final team in widget.teams) {
      final tasks = _tasksForTeam(team).where((t) => !t.isDone);
      for (final task in tasks) {
        if (task.id.isNotEmpty && !seenTaskIds.add(task.id)) continue;
        if (filterByAssignee &&
            !_teamTaskRepo.isTaskAssignedToUser(
              task,
              widget.userName,
              userId: effectiveUserId,
            )) {
          continue;
        }
        entries.add((team: team, task: task));
      }
    }
    entries.sort((a, b) {
      final prioCompare =
          a.task.priority.index.compareTo(b.task.priority.index);
      if (prioCompare != 0) return prioCompare;
      final da = a.task.deadline;
      final db = b.task.deadline;
      if (da != null && db != null) return da.compareTo(db);
      if (da != null) return -1;
      if (db != null) return 1;
      return 0;
    });
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTeams;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        color: AppColors.bgPrimary,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showLeftPane = constraints.maxWidth >= 820;
            final rightPaneWidth = (constraints.maxWidth * 0.34).clamp(
              320.0,
              430.0,
            );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLeftPane)
                  SizedBox(
                    width: 240.0,
                    child: _buildLeftFilterPane(),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      _buildMiddleTeamListPane(filtered),
                      if (_isRightPaneCollapsed)
                        Positioned(
                          right: 0,
                          top: 20,
                          child: _buildRightPaneEdgeHandle(
                            protrudeInwardRightPane: false,
                          ),
                        ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: _isRightPaneCollapsed ? 0.0 : rightPaneWidth,
                  clipBehavior: Clip.hardEdge,
                  decoration: const BoxDecoration(color: AppColors.bgPrimary),
                  child: _isRightPaneCollapsed
                      ? const SizedBox.shrink()
                      : OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: rightPaneWidth,
                          maxWidth: rightPaneWidth,
                          child: Container(
                            width: rightPaneWidth,
                            decoration: const BoxDecoration(
                              color: AppColors.bgPrimary,
                              border: Border(
                                left: BorderSide(color: AppColors.borderSubtle),
                              ),
                            ),
                            child: Stack(
                              children: [
                                _buildRightOverviewPane(),
                                Positioned(
                                  left: 0,
                                  top: 20,
                                  child: _buildRightPaneEdgeHandle(
                                    protrudeInwardRightPane: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String? _resolveAssignedRubricLabel(DesktopTeamCardData team) {
    final rubricRepo = CourseRubricRepository();
    final linked = rubricRepo.getLinkedRubricForTeam(
          teamId: team.id,
          teamName: team.name,
        ) ??
        (team.inviteCode.trim().isNotEmpty
            ? rubricRepo.getLinkedRubricForTeam(
                teamId: team.inviteCode.trim(),
                teamName: team.name,
              )
            : null);
    if (linked == null) return null;
    final code = linked.course.courseCode.trim();
    final courseLabel = code.isNotEmpty ? code : linked.course.courseName.trim();
    final compLabel = linked.component.name.trim();
    if (courseLabel.isEmpty && compLabel.isEmpty) return null;
    if (courseLabel.isEmpty) return compLabel;
    if (compLabel.isEmpty) return courseLabel;
    return '$courseLabel · $compLabel';
  }

  Widget _buildLeftFilterPane() {
    const coursePalette = <Color>[
      Color(0xFF5B93FF),
      Color(0xFF6EE7B7),
      AppColors.primary,
      Color(0xFFFBBF24),
      Color(0xFFA78BFA),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          right: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _teamTaskRepo,
          CourseRubricRepository(),
        ]),
        builder: (context, _) {
          final activeTeamsCount = widget.teams
              .where((t) => _activeTaskCountForTeam(t) > 0)
              .length;
          final leadTeamsCount = widget.teams.where(_isLeadTeam).length;
          final memberTeamsCount = widget.teams.length - leadTeamsCount;

          final courseCounts = <String, int>{};
          for (final team in widget.teams) {
            final label = _resolveCourseLabel(team);
            if (label != null) {
              courseCounts[label] = (courseCounts[label] ?? 0) + 1;
            }
          }
          final sortedCourses = courseCounts.keys.toList()
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'Views',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _DirectoryLeftNavRow(
                icon: Icons.groups_rounded,
                label: 'All Teams',
                count: widget.teams.length,
                isSelected: _viewFilter == _TeamDirectoryViewFilter.all &&
                    _selectedCourseFilter == null,
                onTap: () => setState(() {
                  _viewFilter = _TeamDirectoryViewFilter.all;
                  _selectedCourseFilter = null;
                }),
              ),
              const SizedBox(height: 2),
              _DirectoryLeftNavRow(
                icon: Icons.pending_actions_rounded,
                label: 'Active Tasks',
                count: activeTeamsCount,
                isSelected:
                    _viewFilter == _TeamDirectoryViewFilter.activeTasks,
                onTap: () => setState(() {
                  _viewFilter =
                      _viewFilter == _TeamDirectoryViewFilter.activeTasks
                          ? _TeamDirectoryViewFilter.all
                          : _TeamDirectoryViewFilter.activeTasks;
                }),
              ),
              const SizedBox(height: 2),
              _DirectoryLeftNavRow(
                icon: Icons.workspace_premium_outlined,
                label: 'Lead / Created',
                count: leadTeamsCount,
                isSelected: _viewFilter == _TeamDirectoryViewFilter.lead,
                onTap: () => setState(() {
                  _viewFilter = _viewFilter == _TeamDirectoryViewFilter.lead
                      ? _TeamDirectoryViewFilter.all
                      : _TeamDirectoryViewFilter.lead;
                }),
              ),
              const SizedBox(height: 2),
              _DirectoryLeftNavRow(
                icon: Icons.person_outline_rounded,
                label: 'Member',
                count: memberTeamsCount,
                isSelected: _viewFilter == _TeamDirectoryViewFilter.member,
                onTap: () => setState(() {
                  _viewFilter = _viewFilter == _TeamDirectoryViewFilter.member
                      ? _TeamDirectoryViewFilter.all
                      : _TeamDirectoryViewFilter.member;
                }),
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: AppColors.borderSubtle),
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'Courses',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (sortedCourses.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'No courses linked yet.',
                    style: TextStyle(
                      color: AppColors.textSubtle,
                      fontSize: 11,
                      fontFamily: 'Inter',
                    ),
                  ),
                )
              else
                for (int i = 0; i < sortedCourses.length; i++) ...[
                  if (i > 0) const SizedBox(height: 2),
                  _DirectoryLeftNavRow(
                    dotColor: coursePalette[i % coursePalette.length],
                    label: sortedCourses[i],
                    count: courseCounts[sortedCourses[i]] ?? 0,
                    isSelected: _selectedCourseFilter == sortedCourses[i],
                    onTap: () => setState(() {
                      _selectedCourseFilter =
                          _selectedCourseFilter == sortedCourses[i]
                              ? null
                              : sortedCourses[i];
                    }),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildMiddleTeamListPane(List<DesktopTeamCardData> teams) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopToolbar(),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([
              _teamTaskRepo,
              CourseRubricRepository(),
            ]),
            builder: (context, _) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                children: [
                  const Text(
                    'Teams',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (teams.isEmpty)
                    _buildEmptyState()
                  else
                    ...teams.map((team) {
                      final allTeamTasks = _tasksForTeam(team);
                      final activeTaskCount = allTeamTasks.isNotEmpty
                          ? allTeamTasks.where((t) => !t.isDone).length
                          : (team.totalTasks - team.completedTasks)
                              .clamp(0, 999);
                      final rubricLabel = _resolveAssignedRubricLabel(team);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TeamOptionACard(
                          team: team,
                          activeTaskCount: activeTaskCount,
                          rubricLabel: rubricLabel,
                          onTap: () => widget.onTeamSelected(team.toTeamModel()),
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Team List',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: [
                  SizedBox(
                    width: 175,
                    height: 38,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF475569)),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search teams...',
                          hintStyle: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontFamily: 'Inter',
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.textMuted,
                            size: 17,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textMuted,
                                    size: 15,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 9),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: OutlinedButton(
                      key: const ValueKey('desktop_team_join_code_btn'),
                      onPressed: _handleJoinPressed,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.bgCard,
                        foregroundColor: const Color(0xFFE2E8F0),
                        side: const BorderSide(color: Color(0xFF475569)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text(
                        'Join Team',
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: ElevatedButton.icon(
                      key: const ValueKey('desktop_team_create_btn'),
                      onPressed: widget.onCreateTeam,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text(
                        'Create Team',
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3E4656)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.groups_2_outlined,
            size: 40,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 12),
          const Text(
            'No teams match your search',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create a new study team or join using an invite code.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () {
              _searchController.clear();
              setState(() {});
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF475569)),
            ),
            child: const Text('Reset Search'),
          ),
        ],
      ),
    );
  }

  Widget _buildRightPaneEdgeHandle({
    required bool protrudeInwardRightPane,
  }) {
    final radius = protrudeInwardRightPane
        ? const BorderRadius.only(
            topRight: Radius.circular(6),
            bottomRight: Radius.circular(6),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(6),
            bottomLeft: Radius.circular(6),
          );
    const borderSide = BorderSide(
      color: AppColors.borderSubtle,
      width: 1,
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: const ValueKey('desktop_team_right_detail_toggle'),
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            setState(() => _isRightPaneCollapsed = !_isRightPaneCollapsed),
        child: Container(
          width: 14,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.bgPrimary,
            borderRadius: radius,
            border: Border(
              top: borderSide,
              bottom: borderSide,
              right: protrudeInwardRightPane ? borderSide : BorderSide.none,
              left: protrudeInwardRightPane ? BorderSide.none : borderSide,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            _isRightPaneCollapsed
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            size: 13,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildRightOverviewPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RightTeamScheduleStrip(
          onSeeAllTap: widget.onOpenScheduleTap ?? () {},
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _teamTaskRepo,
            builder: (context, _) {
              final allActive = _collectUpcomingDeadlines();
              final availableTags = <String, Color>{};
              for (final entry in allActive) {
                for (final tag in entry.task.tags) {
                  final label = tag.label.trim();
                  if (label.isNotEmpty) {
                    availableTags.putIfAbsent(label, () => tag.backgroundColor);
                  }
                }
              }

              final filteredTasks = allActive.where((entry) {
                if (_selectedTaskPriority != null &&
                    entry.task.priority != _selectedTaskPriority) {
                  return false;
                }
                if (_selectedTaskTag != null) {
                  final hasTag = entry.task.tags.any(
                    (t) =>
                        t.label.trim().toLowerCase() ==
                        _selectedTaskTag!.toLowerCase(),
                  );
                  if (!hasTag) return false;
                }
                return true;
              }).toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Row(
                    children: [
                      const Text(
                        'Team Task',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${filteredTasks.length}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _TaskFilterPill(
                          label: 'All',
                          isSelected: _selectedTaskPriority == null &&
                              _selectedTaskTag == null,
                          activeColor: AppColors.primary,
                          activeTextColor: AppColors.primaryAccent,
                          onTap: () => setState(() {
                            _selectedTaskPriority = null;
                            _selectedTaskTag = null;
                          }),
                        ),
                        const SizedBox(width: 8),
                        _TaskFilterPill(
                          label: 'High',
                          isSelected:
                              _selectedTaskPriority == TaskPriority.high,
                          activeColor: AppColors.primary,
                          activeTextColor: AppColors.primaryAccent,
                          onTap: () => setState(() {
                            _selectedTaskPriority =
                                _selectedTaskPriority == TaskPriority.high
                                    ? null
                                    : TaskPriority.high;
                          }),
                        ),
                        const SizedBox(width: 8),
                        _TaskFilterPill(
                          label: 'Medium',
                          isSelected:
                              _selectedTaskPriority == TaskPriority.medium,
                          activeColor: const Color(0xFFFBBF24),
                          activeTextColor: const Color(0xFFFBBF24),
                          onTap: () => setState(() {
                            _selectedTaskPriority =
                                _selectedTaskPriority == TaskPriority.medium
                                    ? null
                                    : TaskPriority.medium;
                          }),
                        ),
                        const SizedBox(width: 8),
                        _TaskFilterPill(
                          label: 'Low',
                          isSelected: _selectedTaskPriority == TaskPriority.low,
                          activeColor: const Color(0xFF6EE7B7),
                          activeTextColor: const Color(0xFF6EE7B7),
                          onTap: () => setState(() {
                            _selectedTaskPriority =
                                _selectedTaskPriority == TaskPriority.low
                                    ? null
                                    : TaskPriority.low;
                          }),
                        ),
                        for (final entry in availableTags.entries) ...[
                          const SizedBox(width: 8),
                          _TaskFilterPill(
                            label: entry.key,
                            dotColor: entry.value,
                            isSelected: _selectedTaskTag == entry.key,
                            activeColor: entry.value,
                            activeTextColor: Colors.white,
                            onTap: () => setState(() {
                              _selectedTaskTag =
                                  _selectedTaskTag == entry.key
                                      ? null
                                      : entry.key;
                            }),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filteredTasks.isEmpty)
                    const Text(
                      'No active team tasks.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                        fontFamily: 'Inter',
                      ),
                    )
                  else
                    ...filteredTasks.take(12).map(
                      (entry) {
                        final teamKey = entry.team.id.trim().isNotEmpty
                            ? entry.team.id.trim()
                            : entry.team.inviteCode.trim();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TeamTaskCard(
                            key: ValueKey(
                              'desktop_team_list_task_${teamKey}_${entry.task.id}',
                            ),
                            task: entry.task,
                            enableSwipe: false,
                            enableAccordion: false,
                            showPriorityStrip: true,
                            showCompletionCheckbox: true,
                            showAssignedTo: false,
                            teamNameSuffix: entry.team.name,
                            onEdit: () =>
                                widget.onTeamSelected(entry.team.toTeamModel()),
                            onToggleCompletion: () =>
                                _teamTaskRepo.toggleTaskCompletion(
                              teamCode: teamKey,
                              taskId: entry.task.id,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TeamOptionACard extends StatelessWidget {
  final DesktopTeamCardData team;
  final int activeTaskCount;
  final String? rubricLabel;
  final VoidCallback onTap;

  const _TeamOptionACard({
    required this.team,
    required this.activeTaskCount,
    this.rubricLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: const Color(0xFF383F4F),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.borderSubtle,
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (rubricLabel != null && rubricLabel!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF47373B),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          rubricLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 10.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF47373B),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$activeTaskCount Task',
                      style: const TextStyle(
                        color: AppColors.primaryAccent,
                        fontSize: 10.5,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    team.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.people_outline_rounded,
                        size: 13,
                        color: Color(0xFFCBD5E1),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${team.members.length} Members',
                        style: const TextStyle(
                          color: Color(0xFFCBD5E1),
                          fontSize: 11.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (team.inviteCode.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B93FF).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '#${team.inviteCode}',
                        style: const TextStyle(
                          color: Color(0xFF93C5FD),
                          fontSize: 10.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskFilterPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final Color activeTextColor;
  final Color? dotColor;
  final VoidCallback onTap;

  const _TaskFilterPill({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    this.activeTextColor = AppColors.primaryAccent,
    this.dotColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasDot = dotColor != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: hasDot ? 10 : 11,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor.withValues(alpha: hasDot ? 0.24 : 0.16)
                : AppColors.bgCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? activeColor : AppColors.borderSubtle,
              width: isSelected && hasDot ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasDot) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? activeTextColor
                      : (hasDot ? AppColors.textBody : AppColors.textMuted),
                  fontSize: hasDot ? 11 : 12,
                  fontFamily: 'Inter',
                  fontWeight: isSelected
                      ? (hasDot ? FontWeight.w700 : FontWeight.w600)
                      : (hasDot ? FontWeight.w500 : FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top schedule strip inside the Right Pane reusing the app's
/// `ImpalScheduleCard` and `ImpalHorizontalScheduleList` widgets.
class _RightTeamScheduleStrip extends StatelessWidget {
  final VoidCallback onSeeAllTap;

  const _RightTeamScheduleStrip({required this.onSeeAllTap});

  bool _isTeamMeeting(ScheduleModel s) {
    final type = s.type.trim().toLowerCase();
    if (type == 'lecture') return false;
    if (type == 'team' ||
        type == 'team meeting' ||
        type == 'meeting' ||
        type == 'rapat' ||
        type == 'group') {
      return true;
    }
    final t = s.title.toLowerCase();
    return t.contains('meet') ||
        t.contains('rapat') ||
        t.contains('diskusi') ||
        t.contains('team') ||
        t.contains('kelompok') ||
        t.contains('mentoring') ||
        t.contains('sync');
  }

  void _handleToggleAlert(BuildContext context, ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
    ScheduleRepository().updateSchedule(updated);
    PopUpPemberitahuan.show(
      context,
      title: updated.isAlertEnabled
          ? 'Schedule Alert Active'
          : 'Schedule Alert Muted',
      message: updated.isAlertEnabled
          ? 'Reminders enabled for "${updated.title}".'
          : 'Reminders muted for "${updated.title}".',
      icon: updated.isAlertEnabled
          ? Icons.notifications_active_rounded
          : Icons.notifications_off_outlined,
      iconBgColor: updated.isAlertEnabled
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.neutralColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 12),
      child: ValueListenableBuilder<List<ScheduleModel>>(
        valueListenable: ScheduleRepository().schedulesNotifier,
        builder: (context, schedules, _) {
          final now = DateTime.now();
          final teamMeetings = schedules.where(_isTeamMeeting).toList();
          final displaySchedules = teamMeetings.isNotEmpty
              ? teamMeetings
              : (schedules.isNotEmpty
                    ? schedules
                    : [
                        ScheduleModel(
                          id: 'fallback_team_meeting',
                          title: 'IMPAL Team Sync',
                          type: 'Team Meeting',
                          date: now,
                          timeStart: '19:00',
                          timeEnd: '20:30',
                          location: 'Discord - Group IMPAL',
                        ),
                      ]);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 20, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        "Today's Schedule",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: onSeeAllTap,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'See all →',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  const outerPadding = 22.0;
                  final contentWidth =
                      (constraints.maxWidth - (outerPadding * 2))
                          .clamp(220.0, 420.0);

                  if (displaySchedules.length == 1) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: outerPadding,
                      ),
                      child: ImpalScheduleCard(
                        schedule: displaySchedules.first,
                        isHorizontal: false,
                        isLast: true,
                        enforceStandardHeight: true,
                        width: contentWidth,
                        onTap: onSeeAllTap,
                        onToggleAlert: () => _handleToggleAlert(
                          context,
                          displaySchedules.first,
                        ),
                      ),
                    );
                  }

                  return ImpalHorizontalScheduleList(
                    schedules: displaySchedules,
                    cardWidth: contentWidth,
                    cardSpacing: 10.0,
                    outerHorizontalPadding: outerPadding,
                    onCardTap: (_) => onSeeAllTap(),
                    onToggleAlert: (item) => _handleToggleAlert(context, item),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DirectoryLeftNavRow extends StatelessWidget {
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _DirectoryLeftNavRow({
    this.icon,
    this.dotColor,
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.bgCard : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                )
              else if (dotColor != null)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textBody,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                  fontSize: 12,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
