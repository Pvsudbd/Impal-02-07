import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_header.dart';
import '../dashboard/widgets/home_parallax_scroll.dart';
import '../task/models/task_repository.dart';
import '../task/widgets/task_filter_bar.dart';
import '../team/models/team_repository.dart';
import '../team/models/team_task_repository.dart';
import 'models/course_rubric_repository.dart';
import 'models/smart_priority_model.dart';
import 'models/smart_priority_repository.dart';
import 'widgets/course_rubric_manager_panel.dart';
import 'widgets/smart_priority_overview_summary.dart';
import 'widgets/smart_priority_task_card.dart';

typedef AiSmartPriority = SmartPriorityPage;

class SmartPriorityPage extends StatefulWidget {
  final String userName;
  final VoidCallback? onBack;
  final int initialTab;
  final bool isEmbedded;
  final ScrollController? scrollController;

  const SmartPriorityPage({
    super.key,
    this.userName = 'Yoga Perkasa Didik',
    this.onBack,
    this.initialTab = 0,
    this.isEmbedded = false,
    this.scrollController,
  });

  @override
  State<SmartPriorityPage> createState() => _SmartPriorityPageState();
}

class _SmartPriorityPageState extends State<SmartPriorityPage> {
  final SmartPriorityRepository _repo = SmartPriorityRepository.instance;
  final CourseRubricRepository _rubricRepo = CourseRubricRepository();
  ScrollController? _internalScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? (_internalScrollController ??= ScrollController());
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();

  SmartPriorityLevel? _selectedFilter;
  late int _activeTab;
  String? _expandedItemId;
  String _searchQuery = '';
  bool _isSearchExpanded = false;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
    _rubricRepo.init();
    _repo.addListener(_onRepoChanged);
    _rubricRepo.addListener(_onRepoChanged);
    _repo.fetchFromApi();
    TaskRepository().fetchTasksFromApi();
    TeamTaskRepository().resolveCurrentUserId().then((id) {
      _repo.setCurrentUserId(id);
    });
    TeamRepository().fetchTeamsFromApi().then((_) {
      if (TeamRepository().teams.isNotEmpty) {
        TeamTaskRepository().syncTeamsTasksIfNeeded(TeamRepository().teams);
      }
    });
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    _rubricRepo.removeListener(_onRepoChanged);
    _internalScrollController?.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  void _toggleEngine() {
    _repo.toggleEngineActive();
    if (_repo.isEngineActive) {
      PopUpPemberitahuan.show(
        context,
        title: 'Mamdani Engine Active',
        message: 'Mamdani Fuzzy Logic Inference is now active across all tasks.',
        icon: Icons.psychology_rounded,
        iconBgColor: PopUpPemberitahuan.positiveColor,
      );
    } else {
      PopUpPemberitahuan.show(
        context,
        title: 'Mamdani Engine Inactive',
        message: 'Mamdani Fuzzy Logic Inference has been paused.',
        icon: Icons.pause_circle_outline_rounded,
        iconBgColor: PopUpPemberitahuan.negativeColor,
      );
    }
  }

  void _onTaskCardTap(SmartPriorityModel item) {
    if (!_repo.isScoreExplainabilityActive) {
      PopUpPemberitahuan.show(
        context,
        title: 'XAI Disabled',
        message:
            'Score Explainability (XAI) is disabled in Profile & Settings. Enable it to view mathematical calculations.',
        icon: Icons.lightbulb_outline_rounded,
        iconBgColor: PopUpPemberitahuan.negativeColor,
      );
      return;
    }
    setState(() {
      _expandedItemId = _expandedItemId == item.id ? null : item.id;
    });
  }

  List<SmartPriorityModel> _applySearch(List<SmartPriorityModel> items) {
    if (_searchQuery.trim().isEmpty) return items;
    return items
        .where(
          (item) => IconExpandSearchToolbar.matchesQuery(
            query: _searchQuery,
            title: item.title,
            leadingField: item.categoryTag,
            prefixTags: [item.level.name],
            substringFields: [item.timeLeftText, item.courseWeightText],
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final filteredItems = _applySearch(_repo.getFiltered(_selectedFilter));
    final highCount = _repo.getCount(SmartPriorityLevel.high);
    final mediumCount = _repo.getCount(SmartPriorityLevel.medium);
    final lowCount = _repo.getCount(SmartPriorityLevel.low);

    final pageBody = ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          _rubricRepo.fetchCoursesFromApi(force: true),
          TaskRepository().fetchTasksFromApi(force: true),
          _repo.recalculateFromApi(),
        ]);
        if (mounted) {
          setState(() {});
        }
      },
      child: HomeParallaxScroll(
        scrollViewKey: const ValueKey('smart_priority_scroll'),
        controller: _scrollController,
        parallaxLayerKey:
            const ValueKey('smart_priority_overview_parallax_layer'),
        foregroundSheetKey: const ValueKey('smart_priority_foreground_sheet'),
        foregroundPadding: const EdgeInsets.fromLTRB(20, 7.5, 20, 0),
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        header: HomeHeader(
          userName: widget.userName,
          subtitle: 'AI Smart Priority',
          showBackButton: !widget.isEmbedded,
          onBack: widget.onBack,
        ),
        scheduleSection: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SmartPriorityOverviewSummary(
                isEngineActive: _repo.isEngineActive,
                onToggleEngine: _toggleEngine,
                highCount: highCount,
                mediumCount: mediumCount,
                lowCount: lowCount,
                isHighSelected:
                    _activeTab == 0 && _selectedFilter == SmartPriorityLevel.high,
                isMediumSelected: _activeTab == 0 &&
                    _selectedFilter == SmartPriorityLevel.medium,
                isLowSelected:
                    _activeTab == 0 && _selectedFilter == SmartPriorityLevel.low,
                onHighTap: () => setState(() {
                  _activeTab = 0;
                  _selectedFilter = _selectedFilter == SmartPriorityLevel.high
                      ? null
                      : SmartPriorityLevel.high;
                }),
                onMediumTap: () => setState(() {
                  _activeTab = 0;
                  _selectedFilter = _selectedFilter == SmartPriorityLevel.medium
                      ? null
                      : SmartPriorityLevel.medium;
                }),
                onLowTap: () => setState(() {
                  _activeTab = 0;
                  _selectedFilter = _selectedFilter == SmartPriorityLevel.low
                      ? null
                      : SmartPriorityLevel.low;
                }),
              ),
              const SizedBox(
                height: SmartPriorityOverviewSummary.filterBarSpacing,
              ),
              TaskFilterBar(
                filters: const ['Priority Ranking', 'Course Rubrics'],
                itemKeys: const [
                  ValueKey('smart_tab_ranking'),
                  ValueKey('smart_tab_rubrics'),
                ],
                selectedFilter:
                    _activeTab == 0 ? 'Priority Ranking' : 'Course Rubrics',
                onFilterSelected: (f) {
                  final nextTab = f == 'Course Rubrics' ? 1 : 0;
                  if (nextTab == _activeTab) return;
                  setState(() {
                    _activeTab = nextTab;
                    _expandedItemId = null;
                  });
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(0);
                  }
                },
              ),
            ],
          ),
        ),
        ongoingSlivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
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
                    hintText: _activeTab == 0
                        ? 'Search ranked tasks...'
                        : 'Search course rubrics...',
                    expandButtonKey: const ValueKey('smart_search_expand_btn'),
                    expandedBoxKey:
                        const ValueKey('smart_toolbar_search_expanded'),
                    textFieldKey: const ValueKey('smart_search_bar'),
                    clearButtonKey: const ValueKey('smart_search_clear_btn'),
                    collapseButtonKey:
                        const ValueKey('smart_search_collapse_btn'),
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
                          _activeTab == 0 ? 'Priority Ranking' : 'Course Rubrics',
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
                if (_activeTab == 1)
                  KeyedSubtree(
                    key: const ValueKey('smart_rubrics_tab_branch'),
                    child: CourseRubricManagerPanel(
                      showHeaderBar: false,
                      showAddCourseButton: false,
                      searchQuery: _searchQuery,
                    ),
                  )
                else ...[
                  const SizedBox(height: 6),
                  if (filteredItems.isEmpty)
                    KeyedSubtree(
                      key: const ValueKey('smart_ranking_tab_branch'),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: context.rSpacing(36),
                        ),
                        child: Center(
                          child: Text(
                            _searchQuery.trim().isNotEmpty
                                ? 'No tasks match "$_searchQuery".'
                                : 'No tasks in this priority category.',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: context.rFont(13, min: 11.5, max: 15),
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (_activeTab == 0 && filteredItems.isNotEmpty)
            SliverList.builder(
              key: const ValueKey('smart_ranking_tab_branch'),
              itemCount: filteredItems.length,
              itemBuilder: (context, i) => SmartPriorityTaskCard(
                key: ValueKey(filteredItems[i].id),
                item: filteredItems[i],
                isExpanded: _expandedItemId == filteredItems[i].id,
                showExpandChevron: true,
                isLast: i == filteredItems.length - 1,
                onTap: () => _onTaskCardTap(filteredItems[i]),
              ),
            ),
          SliverToBoxAdapter(
            child: KeyboardBottomSpacer(
              minHeight:
                  context.rSpacing(132) + MediaQuery.paddingOf(context).bottom,
              extraInsetPadding: context.rSpacing(24),
            ),
          ),
        ],
      ),
    );

    if (widget.isEmbedded) {
      return ColoredBox(
        color: AppColors.bgPrimary,
        child: pageBody,
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            pageBody,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ImpalBottomNavBar(
                currentTab: 4,
                userName: widget.userName,
                onTabSelected: (index) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => HomePage(
                        userName: widget.userName,
                        initialTab: index,
                      ),
                    ),
                    (route) => false,
                  );
                },
                onSmartPriorityTap: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }
}
