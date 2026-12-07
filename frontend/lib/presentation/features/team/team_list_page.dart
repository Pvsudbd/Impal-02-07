import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../schedule/models/schedule_model.dart';
import '../schedule/models/schedule_repository.dart';
import '../schedule/schedule_page.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_parallax_scroll.dart';
import '../task/task_page.dart';
import 'dashboard_team_page.dart';
import 'models/team_model.dart';
import 'models/team_repository.dart';
import 'models/team_task_repository.dart';
import 'pop_up_create_meeting.dart';
import 'widgets/team_card.dart';
import 'widgets/team_header.dart';
import 'widgets/team_schedule_section.dart';

export 'models/team_model.dart';
export 'models/team_repository.dart';

/// Aliases for backwards compatibility with Figma export & routes
typedef ListKelompok = TeamListPage;
typedef TeamPage = TeamListPage;

/// Full standalone Team/Kelompok List Page
class TeamListPage extends StatefulWidget {
  final String userName;
  final bool isStandalone;
  final VoidCallback? onBackToHome;

  const TeamListPage({
    super.key,
    this.userName = 'Jarvis',
    this.isStandalone = true,
    this.onBackToHome,
  });

  @override
  State<TeamListPage> createState() => _TeamListPageState();
}

class _TeamListPageState extends State<TeamListPage> {
  int _currentTab = 2;

  @override
  void initState() {
    super.initState();
    ScheduleRepository().init();
    TeamRepository().fetchTeamsFromApi().then((_) async {
      await TeamRepository().preloadAllTeamMembers(
        fallbackUserName: widget.userName,
      );
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isStandalone || context.isDesktop) {
      return HomePage(userName: widget.userName, initialTab: 2);
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final content = Stack(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeInOut,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (child, animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: _currentTab == 3
              ? ScheduleContentView(
                  key: const ValueKey('team_page_schedule_tab_content'),
                  userName: widget.userName,
                  showBackButton: false,
                )
              : (_currentTab == 1
                  ? TaskContentView(
                      key: const ValueKey('team_page_task_tab_content'),
                      userName: widget.userName,
                      showBackButton: false,
                    )
                  : TeamListContentView(
                      key: const ValueKey('team_page_list_content'),
                      userName: widget.userName,
                      showBackButton: false,
                      onOpenSchedule: () => setState(() => _currentTab = 3),
                    )),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ImpalBottomNavBar(
            currentTab: _currentTab,
            userName: widget.userName,
            onTabSelected: (index) {
              if (index == 0) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => HomePage(
                      userName: widget.userName,
                      initialTab: 0,
                    ),
                  ),
                  (route) => false,
                );
              } else {
                setState(() => _currentTab = index);
              }
            },
          ),
        ),
      ],
    );

    if (isMobile) {
      return Scaffold(
        backgroundColor: const Color(0xFF282D37),
        body: SafeArea(top: true, bottom: false, child: content),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF1E222B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410, maxHeight: 844),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFF282D37),
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 50,
                      offset: Offset(0, 25),
                      spreadRadius: -12,
                    ),
                  ],
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable scrollable Team list content view
class TeamListContentView extends StatefulWidget {
  final String userName;
  final bool showBackButton;
  final VoidCallback? onBack;
  final VoidCallback? onOpenSchedule;
  final ValueChanged<TeamModel>? onTeamSelected;
  final ScrollController? scrollController;

  const TeamListContentView({
    super.key,
    this.userName = 'Jarvis',
    this.showBackButton = false,
    this.onBack,
    this.onOpenSchedule,
    this.onTeamSelected,
    this.scrollController,
  });

  @override
  State<TeamListContentView> createState() => _TeamListContentViewState();
}

class _TeamListContentViewState extends State<TeamListContentView> {
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    ScheduleRepository().init();
    TeamRepository().teamsNotifier.addListener(_onTeamsChanged);
    TeamRepository().fetchTeamsFromApi().then((_) async {
      await Future.wait([
        TeamTaskRepository().fetchAllJoinedTeamMeetings(),
        TeamRepository().preloadAllTeamMembers(
          fallbackUserName: widget.userName,
        ),
      ]);
      if (mounted) setState(() {});
    });
  }

  void _onTeamsChanged() {
    if (mounted) setState(() {});
  }

  void _toggleScheduleAlert(ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
    ScheduleRepository().updateSchedule(updated);
    PopUpPemberitahuan.show(
      context,
      title: updated.isAlertEnabled ? 'Schedule Alert Active' : 'Schedule Alert Muted',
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
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    TeamRepository().teamsNotifier.removeListener(_onTeamsChanged);
    super.dispose();
  }

  void _openSchedulePage() {
    if (widget.onOpenSchedule != null) {
      widget.onOpenSchedule!();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SchedulePage(
            userName: widget.userName,
            isStandalone: true,
            showBackButton: true,
          ),
        ),
      );
    }
  }

  void _openEditSchedule(ScheduleModel schedule) async {
    await PopUpCreateMeeting.showEdit(
      context,
      schedule: schedule,
    );
  }

  void _openAddTeamSchedule() async {
    await PopUpCreateMeeting.show(context);
  }

  List<TeamModel> get _teams => TeamRepository().teams;

  @override
  Widget build(BuildContext context) {
    return ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          TeamRepository().fetchTeamsFromApi(force: true).then((_) async {
            await TeamTaskRepository().syncTeamsTasksIfNeeded(
              TeamRepository().teams,
              force: true,
            );
          }),
          ScheduleRepository().fetchSchedulesFromApi(force: true),
        ]);
        if (mounted) {
          setState(() {});
        }
      },
      child: HomeParallaxScroll(
        scrollViewKey: const ValueKey('team_list_scroll_view'),
        parallaxLayerKey: const ValueKey('team_schedule_parallax_layer'),
        foregroundSheetKey: const ValueKey('team_list_foreground_sheet'),
        foregroundPadding: const EdgeInsets.fromLTRB(20, 7.5, 20, 0),
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        controller: widget.scrollController,
        header: TeamHeader(
          userName: widget.userName,
          subtitle: 'Team List',
          showBackButton: widget.showBackButton,
          onBack: widget.onBack,
        ),
        scheduleSection: TeamScheduleSection(
          isDashboard: false,
          horizontalPadding: 20.0,
          onActionTap: _openSchedulePage,
          onAddScheduleTap: _openAddTeamSchedule,
          onEditSchedule: _openEditSchedule,
          onToggleAlert: _toggleScheduleAlert,
        ),
        ongoingSlivers: _buildTeamSlivers(),
      ),
    );
  }

  List<Widget> _buildTeamSlivers() {
    final filteredTeams = _searchQuery.trim().isEmpty
        ? _teams
        : _teams
            .where(
              (team) => IconExpandSearchToolbar.matchesQuery(
                query: _searchQuery,
                title: team.name,
                leadingField: team.membersLabel,
                substringFields: [
                  if (team.inviteCode != null) team.inviteCode!,
                  if (team.description != null) team.description!,
                ],
              ),
            )
            .toList();

    return [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => IconExpandSearchToolbar(
                maxWidth: constraints.maxWidth,
                height: 36,
                collapsedSize: 36,
                expandedHeight: 40,
                isExpanded: _isSearchExpanded,
                focusNode: _searchFocusNode,
                controller: _searchController,
                hintText: 'Search teams...',
                expandButtonKey: const ValueKey('team_list_search_expand_btn'),
                expandedBoxKey:
                    const ValueKey('team_list_toolbar_search_expanded'),
                textFieldKey: const ValueKey('team_list_search_bar'),
                clearButtonKey: const ValueKey('team_list_search_clear_btn'),
                collapseButtonKey:
                    const ValueKey('team_list_search_collapse_btn'),
                onExpand: () => setState(() => _isSearchExpanded = true),
                onCollapse: () {
                  _searchFocusNode.unfocus();
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _isSearchExpanded = false;
                  });
                },
                onQueryChanged: (q) => setState(() => _searchQuery = q),
                leadingToolbar: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 26),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Team',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textWhite,
                        fontSize: context.rFont(18, min: 16, max: 20),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5.5),
          ],
        ),
      ),
      if (_teams.isEmpty)
        SliverToBoxAdapter(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.borderSubtle,
                width: 1,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.groups_outlined,
                    size: 24,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'No Teams Joined Yet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Create your own team or enter an invite code to collaborate with your classmates.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        )
      else if (filteredTeams.isEmpty)
        SliverToBoxAdapter(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.borderSubtle,
                width: 1,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 32,
                  color: AppColors.textMuted.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 10),
                Text(
                  'No teams match "$_searchQuery".',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
        )
      else
        SliverList.builder(
          itemCount: filteredTeams.length,
          itemBuilder: (context, i) => RepaintBoundary(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: i < filteredTeams.length - 1 ? 10 : 0,
              ),
              child: TeamCard(
                key: ValueKey('team_card_${filteredTeams[i].id}'),
                team: filteredTeams[i],
                onTap: () {
                  if (widget.onTeamSelected != null) {
                    widget.onTeamSelected!(filteredTeams[i]);
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DashboardTeamPage(
                          userName: widget.userName,
                          teamName: filteredTeams[i].name,
                          teamId: filteredTeams[i].id,
                          teamCode: (filteredTeams[i].inviteCode != null &&
                                  filteredTeams[i].inviteCode!.isNotEmpty)
                              ? filteredTeams[i].inviteCode!
                              : filteredTeams[i].id,
                          memberColors: filteredTeams[i].memberColors,
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 116)),
    ];
  }
}
