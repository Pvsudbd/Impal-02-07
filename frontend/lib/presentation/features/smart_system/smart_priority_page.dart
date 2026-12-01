import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_header.dart';
import '../task/models/task_repository.dart';
import 'detail_card_smart_priority.dart';
import 'models/course_rubric_repository.dart';
import 'models/smart_priority_model.dart';
import 'models/smart_priority_repository.dart';
import 'widgets/course_rubric_manager_panel.dart';
import 'widgets/smart_engine_status_card.dart';
import 'widgets/smart_priority_task_card.dart';

typedef AiSmartPriority = SmartPriorityPage;

class SmartPriorityPage extends StatefulWidget {
  final String userName;
  final VoidCallback? onBack;
  final int initialTab;
  final bool isEmbedded;

  const SmartPriorityPage({
    super.key,
    this.userName = 'Yoga Perkasa Didik',
    this.onBack,
    this.initialTab = 0,
    this.isEmbedded = false,
  });

  @override
  State<SmartPriorityPage> createState() => _SmartPriorityPageState();
}

class _SmartPriorityPageState extends State<SmartPriorityPage> {
  final SmartPriorityRepository _repo = SmartPriorityRepository.instance;
  SmartPriorityLevel? _selectedFilter;
  late int _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
    CourseRubricRepository().init();
    _repo.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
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
    DetailCardSmartPriority.show(context, item: item);
  }

  @override
  Widget build(BuildContext context) {
    final filteredItems = _repo.getFiltered(_selectedFilter);

    final filterOptions = [
      (null, 'All Priorities', _repo.getCount(null)),
      (SmartPriorityLevel.high, 'High', _repo.getCount(SmartPriorityLevel.high)),
      (
        SmartPriorityLevel.medium,
        'Medium',
        _repo.getCount(SmartPriorityLevel.medium)
      ),
      (SmartPriorityLevel.low, 'Low', _repo.getCount(SmartPriorityLevel.low)),
    ];

    final pageBody = ImpalGooDropRefresh(
      onRefresh: () async {
        await Future.wait([
          CourseRubricRepository().fetchCoursesFromApi(),
          TaskRepository().fetchTasksFromApi(),
        ]);
        if (mounted) {
          setState(() {});
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Unified HomeHeader Template (same as Home, Task, Team List & Schedule)
                HomeHeader(
                  userName: widget.userName,
                  subtitle: 'AI Smart Priority',
                  showBackButton: !widget.isEmbedded,
                  onBack: widget.onBack,
                ),
                const SizedBox(height: 16),

                // Top Mode Switcher (Priority Ranking | Course Rubrics)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('smart_tab_ranking'),
                          onTap: () => setState(() => _activeTab = 0),
                          borderRadius: BorderRadius.circular(9),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _activeTab == 0
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              'Priority Ranking',
                              style: TextStyle(
                                color: _activeTab == 0
                                    ? Colors.white
                                    : AppColors.textMuted,
                                fontSize: context.rFont(12.5, min: 11, max: 14),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('smart_tab_rubrics'),
                          onTap: () => setState(() => _activeTab = 1),
                          borderRadius: BorderRadius.circular(9),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _activeTab == 1
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              'Course Rubrics',
                              style: TextStyle(
                                color: _activeTab == 1
                                    ? Colors.white
                                    : AppColors.textMuted,
                                fontSize: context.rFont(12.5, min: 11, max: 14),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.rSpacing(10)),

                if (_activeTab == 1) ...[
                  const CourseRubricManagerPanel(
                    showAddCourseButton: false,
                  ),
                  SizedBox(height: context.rSpacing(24)),
                ] else ...[
                  // Engine Status Card (Tap to toggle Active/Inactive)
                  SmartEngineStatusCard(
                    isActive: _repo.isEngineActive,
                    onTap: _toggleEngine,
                  ),
                  SizedBox(height: context.rSpacing(16)),

                  // Filter Chips Bar
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: filterOptions.map((opt) {
                        final level = opt.$1;
                        final label = opt.$2;
                        final count = opt.$3;
                        final isSelected = _selectedFilter == level;

                        return Padding(
                          padding: EdgeInsets.only(right: context.rSpacing(8)),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () {
                                setState(() => _selectedFilter = level);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.rSpacing(13),
                                  vertical: context.rSpacing(7),
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.bgCard,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.borderSubtle,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '$label ($count)',
                                  style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.textMuted,
                                    fontSize:
                                        context.rFont(12, min: 10.5, max: 13.5),
                                    fontFamily: 'Inter',
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  SizedBox(height: context.rSpacing(16)),

                  // Ranked Task Cards List
                  if (filteredItems.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: context.rSpacing(36),
                      ),
                      child: Center(
                        child: Text(
                          'No tasks in this priority category.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: context.rFont(13, min: 11.5, max: 15),
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                    )
                  else
                    ...filteredItems.map(
                      (item) => SmartPriorityTaskCard(
                        key: ValueKey(item.id),
                        item: item,
                        onTap: () => _onTaskCardTap(item),
                      ),
                    ),

                  SizedBox(height: context.rSpacing(24)),
                ],
              ]),
            ),
          ),
        ],
      ),
    );

    if (widget.isEmbedded) {
      return pageBody;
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
