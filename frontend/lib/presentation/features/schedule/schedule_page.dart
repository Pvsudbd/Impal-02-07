import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../../core/widgets/task_swipe_reveal_action.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/impal_schedule_card.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../dashboard/home_page.dart';
import '../dashboard/widgets/home_parallax_scroll.dart';
import '../profile/models/user_profile_model.dart';
import '../team/models/team_repository.dart';
import '../team/models/team_task_repository.dart';
import 'models/schedule_model.dart';
import 'models/schedule_repository.dart';
import 'pop_up_konfirmasi_delete.dart';
import 'schedule_form_page.dart';
import 'widgets/desktop/desktop_schedule_modal.dart';
import 'widgets/schedule_empty_state.dart';
import 'widgets/schedule_filter_bar.dart';
import 'widgets/schedule_header.dart';
import 'widgets/schedule_overview_summary.dart';

/// Aliases for backwards compatibility
typedef JadwalKuliah = SchedulePage;
typedef JadwalPage = SchedulePage;

/// Full standalone Schedule page
class SchedulePage extends StatefulWidget {
  final String userName;
  final bool isStandalone;
  final bool? showBackButton;
  final VoidCallback? onBackToHome;
  final String? initialFocusScheduleId;
  final String? initialFocusTitle;

  const SchedulePage({
    super.key,
    this.userName = 'Jarvis',
    this.isStandalone = true,
    this.showBackButton,
    this.onBackToHome,
    this.initialFocusScheduleId,
    this.initialFocusTitle,
  });

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  final ScheduleRepository _repo = ScheduleRepository();
  int _currentTab = 3;

  @override
  void initState() {
    super.initState();
    _repo.init();
    TeamTaskRepository().fetchAllJoinedTeamMeetings();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isStandalone || context.isDesktop) {
      return HomePage(
        userName: widget.userName,
        initialTab: 3,
      );
    }

    final canPop = Navigator.of(context).canPop();
    final effectiveShowBack =
        widget.showBackButton ?? (widget.isStandalone && canPop);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final content = Stack(
      children: [
        ScheduleContentView(
          userName: widget.userName,
          showBackButton: effectiveShowBack,
          onBack: effectiveShowBack ? () => Navigator.of(context).maybePop() : null,
          initialFocusScheduleId: widget.initialFocusScheduleId,
          initialFocusTitle: widget.initialFocusTitle,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ImpalBottomNavBar(
            currentTab: _currentTab,
            userName: widget.userName,
            onTabSelected: _onTabSelected,
          ),
        ),
      ],
    );

    final wrappedContent = PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (!canPop && _currentTab != 0) {
          _onTabSelected(0);
        }
      },
      child: content,
    );

    if (isMobile) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.bgPrimary,
        body: SafeArea(top: true, bottom: false, child: wrappedContent),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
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
                  color: AppColors.bgPrimary,
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x8C000000),
                      blurRadius: 40,
                      offset: Offset(0, 20),
                      spreadRadius: -6,
                    ),
                  ],
                ),
                child: wrappedContent,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onTabSelected(int index) {
    if (index == 3) {
      setState(() => _currentTab = 3);
      return;
    }
    if (widget.onBackToHome != null && index == 0) {
      widget.onBackToHome!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomePage(
          userName: widget.userName,
          initialTab: index,
        ),
      ),
      (route) => false,
    );
  }
}

/// Reusable Schedule Content View that can be embedded into HomePage or used standalone
class ScheduleContentView extends StatefulWidget {
  final String userName;
  final bool showBackButton;
  final VoidCallback? onBack;
  final String? initialFocusScheduleId;
  final String? initialFocusTitle;
  final ScrollController? scrollController;

  const ScheduleContentView({
    super.key,
    this.userName = 'Jarvis',
    this.showBackButton = false,
    this.onBack,
    this.initialFocusScheduleId,
    this.initialFocusTitle,
    this.scrollController,
  });

  @override
  State<ScheduleContentView> createState() => _ScheduleContentViewState();
}

class _ScheduleDateGroup {
  final DateTime date;
  final String header;
  final bool isToday;
  final List<ScheduleModel> items;

  _ScheduleDateGroup({
    required this.date,
    required this.header,
    required this.isToday,
    required this.items,
  });
}

class _ScheduleContentViewState extends State<ScheduleContentView> {
  final ScheduleRepository _repo = ScheduleRepository();
  ScrollController? _internalScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? (_internalScrollController ??= ScrollController());
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _focusScheduleKey = GlobalKey();
  bool _didScrollToFocus = false;
  String _selectedFilter = 'All';

  bool _isFocusSchedule(ScheduleModel s) {
    final targetId = widget.initialFocusScheduleId?.trim();
    if (targetId != null && targetId.isNotEmpty && s.id == targetId) {
      return true;
    }
    final targetTitle = widget.initialFocusTitle?.trim().toLowerCase();
    if (targetTitle != null && targetTitle.isNotEmpty) {
      final st = s.title.trim().toLowerCase();
      final sc = (s.course ?? '').trim().toLowerCase();
      if (st == targetTitle ||
          st.contains(targetTitle) ||
          targetTitle.contains(st) ||
          (sc.isNotEmpty && targetTitle.contains(sc))) {
        return true;
      }
    }
    return false;
  }
  String? _selectedCategory;
  String _searchQuery = '';
  bool _isSearchExpanded = false;

  @override
  void initState() {
    super.initState();
    _repo.init();
    TeamTaskRepository().fetchAllJoinedTeamMeetings();
  }

  @override
  void dispose() {
    _internalScrollController?.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  ScheduleModel _resolveMasterSchedule(ScheduleModel item) {
    for (final s in _repo.schedulesNotifier.value) {
      if (s.id == item.id) return s;
    }
    return item;
  }

  void _openEditSchedule(ScheduleModel item) async {
    final master = _resolveMasterSchedule(item);
    if (context.isDesktop) {
      await DesktopScheduleModal.show(context, schedule: master);
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ScheduleFormPage(schedule: master)),
    );
  }

  Future<void> _deleteSchedule(ScheduleModel item) async {
    final isMeeting = item.type.trim().toLowerCase() == 'meeting';
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: isMeeting ? 'Delete Meeting?' : 'Delete Schedule?',
      message: isMeeting
          ? 'Are you sure you want to delete this meeting? This action cannot be undone.'
          : 'Are you sure you want to delete this schedule? This action cannot be undone.',
    );
    if (confirmed == true) {
      final error = await _repo.deleteSchedule(
        item.id,
        teamName: item.teamName,
      );
      if (!mounted) return;
      if (error != null) {
        PopUpPemberitahuan.error(
          context,
          title: 'Delete Failed',
          message: error,
        );
        return;
      }
      if (isMeeting) {
        PopUpPemberitahuan.meetingDeleted(context);
      } else {
        PopUpPemberitahuan.scheduleDeleted(context);
      }
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            backgroundColor: const Color(0xFF323846),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            content: Text(
              isMeeting ? 'Meeting deleted' : 'Schedule deleted',
              style: const TextStyle(color: Colors.white, fontFamily: 'Inter'),
            ),
            action: SnackBarAction(
              label: 'UNDO',
              textColor: const Color(0xFFFF7D65),
              onPressed: () {
                _repo.addSchedule(item);
              },
            ),
          ),
        );
    }
  }

  String _classifyScheduleType(ScheduleModel s) {
    final typeStr = s.type.toLowerCase();
    if (typeStr.contains('lecture') || typeStr.contains('class')) {
      return 'lecture';
    }
    if (typeStr.contains('external')) {
      return 'external';
    }
    return 'meeting';
  }

  DateTime _nextWeeklyDate(DateTime anchorDate, DateTime fromDay) {
    final anchor = DateTime(anchorDate.year, anchorDate.month, anchorDate.day);
    if (!anchor.isBefore(fromDay)) return anchor;
    final diffDays = fromDay.difference(anchor).inDays;
    final weeks = (diffDays + 6) ~/ 7;
    return anchor.add(Duration(days: weeks * 7));
  }

  List<ScheduleModel> _scopeSchedulesByTab(List<ScheduleModel> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_selectedFilter == 'Weekly') {
      final weekly = <ScheduleModel>[];
      for (final s in list) {
        if (!s.repeat) continue;
        final nextDate = _nextWeeklyDate(s.date, today);
        weekly.add(s.copyWith(date: nextDate));
      }
      return weekly;
    }

    if (_selectedFilter == 'Past') {
      return list.where((s) {
        if (s.repeat) return false;
        final d = DateTime(s.date.year, s.date.month, s.date.day);
        return d.isBefore(today);
      }).toList();
    }

    // 'All': Today at top + upcoming dates ascending.
    // Non-repeating past schedules live in 'Past'; repeating schedules project
    // across the current & next 3 weeks so they stay visible on Today/upcoming.
    final active = <ScheduleModel>[];
    for (final s in list) {
      final d = DateTime(s.date.year, s.date.month, s.date.day);
      if (s.repeat) {
        final nextDate = _nextWeeklyDate(d, today);
        for (int w = 0; w < 4; w++) {
          active.add(s.copyWith(date: nextDate.add(Duration(days: w * 7))));
        }
      } else if (!d.isBefore(today)) {
        active.add(s);
      }
    }
    return active;
  }

  List<ScheduleModel> _filterSchedules(List<ScheduleModel> timeScopedList) {
    var filtered = timeScopedList;

    if (_selectedCategory != null) {
      filtered = filtered
          .where((s) => _classifyScheduleType(s) == _selectedCategory)
          .toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      filtered = filtered
          .where(
            (s) => IconExpandSearchToolbar.matchesQuery(
              query: _searchQuery,
              title: s.title,
              leadingField: s.course,
              prefixTags: [if (s.location != null) s.location!],
              substringFields: [s.location, s.teamName],
            ),
          )
          .toList();
    }

    return filtered;
  }

  List<_ScheduleDateGroup> _groupByDate(
    List<ScheduleModel> list, {
    bool descendingDates = false,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final tomorrow = today.add(const Duration(days: 1));

    const dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    final dateMap = <DateTime, List<ScheduleModel>>{};
    for (final item in list) {
      final d = DateTime(item.date.year, item.date.month, item.date.day);
      if (!dateMap.containsKey(d)) {
        dateMap[d] = [];
      }
      dateMap[d]!.add(item);
    }

    final sortedDates = dateMap.keys.toList()
      ..sort((a, b) => descendingDates ? b.compareTo(a) : a.compareTo(b));

    final groups = <_ScheduleDateGroup>[];
    for (final d in sortedDates) {
      final items = dateMap[d]!;

      items.sort((a, b) {
        int statusWeight(String s) {
          final st = s.toLowerCase();
          if (st == 'ongoing') return 0;
          if (st == 'upcoming') return 1;
          return 2;
        }

        final wA = statusWeight(a.status);
        final wB = statusWeight(b.status);
        if (wA != wB) return wA.compareTo(wB);

        final dtA = a.startDateTime ?? DateTime(2000);
        final dtB = b.startDateTime ?? DateTime(2000);
        return dtA.compareTo(dtB);
      });

      final isToday = d.isAtSameMomentAs(today);
      String header;
      if (isToday) {
        header = 'Today ${d.day} ${monthNames[d.month - 1]}';
      } else if (d.isAtSameMomentAs(yesterday)) {
        header = 'Yesterday ${d.day} ${monthNames[d.month - 1]}';
      } else if (d.isAtSameMomentAs(tomorrow)) {
        header = 'Tomorrow ${d.day} ${monthNames[d.month - 1]}';
      } else {
        final dayName = dayNames[d.weekday - 1];
        header = '$dayName ${d.day} ${monthNames[d.month - 1]}';
      }

      groups.add(_ScheduleDateGroup(
        date: d,
        header: header,
        isToday: isToday,
        items: items,
      ));
    }

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final teamTaskRepo = TeamTaskRepository();
    return ListenableBuilder(
      listenable: Listenable.merge([_repo.schedulesNotifier, teamTaskRepo]),
      builder: (context, _) {
        final mergedById = <String, ScheduleModel>{
          for (final s in _repo.schedulesNotifier.value) s.id: s,
        };
        for (final m in teamTaskRepo.allMeetings) {
          mergedById.putIfAbsent(m.id, () => m);
        }
        final allSchedules = mergedById.values.toList();
        final timeScopedList = _scopeSchedulesByTab(allSchedules);
        int lectureCount = 0;
        int meetingCount = 0;
        int externalCount = 0;
        for (final s in timeScopedList) {
          switch (_classifyScheduleType(s)) {
            case 'lecture':
              lectureCount++;
              break;
            case 'external':
              externalCount++;
              break;
            default:
              meetingCount++;
              break;
          }
        }
        final filteredList = _filterSchedules(timeScopedList);
        final groups = _groupByDate(
          filteredList,
          descendingDates: _selectedFilter == 'Past',
        );

        return ImpalGooDropRefresh(
          onRefresh: () async {
            await Future.wait([
              ScheduleRepository().fetchSchedulesFromApi(force: true),
              TeamRepository().fetchTeamsFromApi(force: true).then((_) async {
                await TeamTaskRepository().syncTeamsTasksIfNeeded(
                  TeamRepository().teams,
                  force: true,
                );
              }),
            ]);
            if (mounted) {
              setState(() {});
            }
          },
          child: HomeParallaxScroll(
            scrollViewKey: const ValueKey('schedule_page_scroll'),
            parallaxLayerKey: const ValueKey('schedule_overview_parallax_layer'),
            foregroundSheetKey: const ValueKey('schedule_list_foreground_sheet'),
            foregroundPadding: const EdgeInsets.fromLTRB(20, 7.5, 20, 0),
            physics: const AlwaysScrollableScrollPhysics(),
            controller: _scrollController,
            header: ScheduleHeader(
              userName: widget.userName,
              subtitle: 'Schedule',
              showBackButton: widget.showBackButton,
              onBack: widget.onBack,
            ),
            scheduleSection: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ScheduleOverviewSummary(
                    lectureCount: lectureCount,
                    meetingCount: meetingCount,
                    externalCount: externalCount,
                    selectedCategory: _selectedCategory,
                    onCategorySelected: (cat) =>
                        setState(() => _selectedCategory = cat),
                  ),
                  const SizedBox(
                    height: ScheduleOverviewSummary.filterBarSpacing,
                  ),
                  ScheduleFilterBar(
                    selectedFilter: _selectedFilter,
                    onFilterChanged: (f) {
                      setState(() => _selectedFilter = f);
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
                        hintText: 'Search schedule by title, course, location...',
                        expandButtonKey:
                            const ValueKey('schedule_search_expand_btn'),
                        expandedBoxKey:
                            const ValueKey('schedule_toolbar_search_expanded'),
                        textFieldKey: const ValueKey('schedule_search_bar'),
                        clearButtonKey:
                            const ValueKey('schedule_search_clear_btn'),
                        collapseButtonKey:
                            const ValueKey('schedule_search_collapse_btn'),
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
                              'Schedule',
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
                    if (groups.isEmpty)
                      if (_searchQuery.trim().isNotEmpty)
                        _buildSearchEmptyState()
                      else
                        const ScheduleEmptyState(),
                  ],
                ),
              ),
              if (groups.isNotEmpty)
                ..._buildVirtualizedScheduleSliver(groups),
              SliverToBoxAdapter(
                child: KeyboardBottomSpacer(minHeight: context.rSpacing(116)),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildVirtualizedScheduleSliver(List<_ScheduleDateGroup> groups) {
    final rows = <({
      _ScheduleDateGroup? headerGroup,
      bool isFirstGroup,
      ScheduleModel? item,
      bool isLastInGroup,
    })>[];
    for (int g = 0; g < groups.length; g++) {
      final group = groups[g];
      rows.add((
        headerGroup: group,
        isFirstGroup: g == 0,
        item: null,
        isLastInGroup: false,
      ));
      for (int i = 0; i < group.items.length; i++) {
        rows.add((
          headerGroup: null,
          isFirstGroup: false,
          item: group.items[i],
          isLastInGroup: i == group.items.length - 1,
        ));
      }
    }

    return [
      SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row.headerGroup != null) {
            final group = row.headerGroup!;
            return Padding(
              padding: EdgeInsets.only(top: row.isFirstGroup ? 4 : 14, bottom: 8),
              child: Row(
                children: [
                  Text(
                    group.header,
                    style: TextStyle(
                      color: group.isToday ? Colors.white : AppColors.textMuted,
                      fontSize: 13.5,
                      fontFamily: 'Inter',
                      fontWeight: group.isToday ? FontWeight.w700 : FontWeight.w600,
                      letterSpacing: 0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            );
          }

          final scheduleItem = row.item!;
          final isFocus = _isFocusSchedule(scheduleItem);
          if (isFocus && !_didScrollToFocus) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _didScrollToFocus) return;
              final ctx = _focusScheduleKey.currentContext;
              if (ctx != null && _scrollController.hasClients) {
                _didScrollToFocus = true;
                final box = ctx.findRenderObject() as RenderBox?;
                if (box != null) {
                  final pos = box.localToGlobal(Offset.zero);
                  final target = (_scrollController.offset + pos.dy - 140.0).clamp(
                    0.0,
                    _scrollController.position.maxScrollExtent,
                  );
                  _scrollController.animateTo(
                    target,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                  );
                }
              }
            });
          }

          return Padding(
            key: isFocus ? _focusScheduleKey : null,
            padding: EdgeInsets.only(bottom: row.isLastInGroup ? 0 : 10),
            child: TaskSwipeRevealAction(
              key: ValueKey('schedule_swipe_${scheduleItem.id}'),
              taskTitle: scheduleItem.title,
              enabled: true,
              immediateDoneAction: true,
              margin: EdgeInsets.zero,
              onEdit: () => _openEditSchedule(scheduleItem),
              onDone: () => _deleteSchedule(_resolveMasterSchedule(scheduleItem)),
              doneLabel: 'Delete',
              doneIcon: Icons.delete_outline_rounded,
              doneBackgroundColor: Color.alphaBlend(
                const Color(0xFFFA6144).withValues(alpha: 0.18),
                const Color(0xFF232833),
              ),
              doneForegroundColor: const Color(0xFFFA6144),
              borderRadius: 12.0,
              child: ImpalScheduleCard(
                schedule: scheduleItem,
                isLast: true,
                disableCardTap: true,
                onToggleAlert: () {
                  final item = _resolveMasterSchedule(scheduleItem);
                  final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
                  ScheduleRepository().updateSchedule(updated);
                  final typeStr = item.type.toLowerCase();
                  final isClass = typeStr.contains('lecture') || typeStr.contains('class');
                  final isExternal = typeStr.contains('external');
                  final categoryConfig = isClass
                      ? UserProfileRepository().profile.lectureScheduleAlerts
                      : (isExternal
                          ? UserProfileRepository().profile.externalScheduleAlerts
                          : UserProfileRepository().profile.teamMeetingAlerts);
                  final categoryName = isClass
                      ? 'Lecture Schedule'
                      : (isExternal ? 'External Schedule' : 'Team Meeting');
                  PopUpPemberitahuan.show(
                    context,
                    title: updated.isAlertEnabled ? '$categoryName Alert Active' : '$categoryName Alert Muted',
                    message: updated.isAlertEnabled
                        ? 'Alerts active for this schedule (Following Profile: ${categoryConfig.summary}).'
                        : 'Alerts muted for this schedule.',
                    icon: updated.isAlertEnabled
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                    iconBgColor: updated.isAlertEnabled
                        ? PopUpPemberitahuan.positiveColor
                        : PopUpPemberitahuan.neutralColor,
                  );
                },
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _buildSearchEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primaryAccent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.search_off_rounded,
              color: AppColors.primaryAccent,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No Matching Schedules',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'No schedules match "$_searchQuery". Try searching with another keyword.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
            icon: const Icon(Icons.clear_rounded, size: 16),
            label: const Text('Clear Search'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryAccent,
              side: const BorderSide(color: AppColors.primaryAccent, width: 1),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }
}
