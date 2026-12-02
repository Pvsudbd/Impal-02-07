import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/icon_expand_search_toolbar.dart';
import '../../common_widgets/impal_bottom_nav_bar.dart';
import '../../common_widgets/impal_goo_drop_refresh.dart';
import '../../common_widgets/impal_schedule_card.dart';
import '../../common_widgets/impal_section_header.dart';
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

  const SchedulePage({
    super.key,
    this.userName = 'Jarvis',
    this.isStandalone = true,
    this.showBackButton,
    this.onBackToHome,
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

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

    final content = Stack(
      children: [
        ScheduleContentView(
          userName: widget.userName,
          showBackButton: effectiveShowBack,
          onBack: effectiveShowBack ? () => Navigator.of(context).maybePop() : null,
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
      canPop: !canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (canPop) {
          Navigator.of(context).maybePop();
        } else if (_currentTab != 0) {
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

  const ScheduleContentView({
    super.key,
    this.userName = 'Jarvis',
    this.showBackButton = false,
    this.onBack,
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
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _todayTargetKey = GlobalKey();
  String _selectedFilter = 'All';
  String? _selectedCategory;
  String _searchQuery = '';
  bool _isSearchExpanded = false;
  bool _didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    _repo.init();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _scrollToTodayOrOngoing() {
    if (!mounted || !_scrollController.hasClients) return;
    final ctx = _todayTargetKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _openEditSchedule(ScheduleModel item) async {
    if (context.isDesktop) {
      await DesktopScheduleModal.show(context, schedule: item);
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ScheduleFormPage(schedule: item)),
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
      final error = await _repo.deleteSchedule(item.id);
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

  List<ScheduleModel> _filterByTimeRange(List<ScheduleModel> list) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_selectedFilter == 'Today') {
      return list.where((s) {
        final d = DateTime(s.date.year, s.date.month, s.date.day);
        return d.isAtSameMomentAs(today);
      }).toList();
    } else if (_selectedFilter == 'Week') {
      final endOfWeek = today.add(const Duration(days: 7));
      return list.where((s) {
        final d = DateTime(s.date.year, s.date.month, s.date.day);
        return !d.isBefore(today) && d.isBefore(endOfWeek);
      }).toList();
    } else if (_selectedFilter == 'Month') {
      return list.where((s) {
        return s.date.month == now.month && s.date.year == now.year;
      }).toList();
    }
    return list;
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

  List<_ScheduleDateGroup> _groupByDate(List<ScheduleModel> list) {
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

    final sortedDates = dateMap.keys.toList()..sort((a, b) => a.compareTo(b));

    final groups = <_ScheduleDateGroup>[];
    for (final d in sortedDates) {
      final items = dateMap[d]!;

      items.sort((a, b) {
        int statusWeight(String s) {
          final st = s.toLowerCase();
          if (st == 'overdue' || st == 'completed') return 0;
          if (st == 'ongoing') return 1;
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
    return ValueListenableBuilder<List<ScheduleModel>>(
      valueListenable: _repo.schedulesNotifier,
      builder: (context, allSchedules, _) {
        final timeScopedList = _filterByTimeRange(allSchedules);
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
        final groups = _groupByDate(filteredList);

        String? todayOngoingId;
        bool hasTodayGroup = false;
        for (final group in groups) {
          if (group.isToday) {
            hasTodayGroup = true;
            for (final item in group.items) {
              if (item.status.toLowerCase() == 'ongoing') {
                todayOngoingId = item.id;
                break;
              }
            }
            break;
          }
        }

        if (!_didInitialScroll) {
          _didInitialScroll = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToTodayOrOngoing();
          });
        }

        return ImpalGooDropRefresh(
          onRefresh: () async {
            await Future.wait([
              ScheduleRepository().fetchSchedulesFromApi(),
              TeamRepository().fetchTeamsFromApi().then((_) async {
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
            foregroundPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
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
            ongoingSection: Column(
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
                    leadingToolbar: const ImpalSectionHeader(title: 'Schedule'),
                  ),
                ),
                const SizedBox(height: 16),
                if (groups.isEmpty)
                  if (_searchQuery.trim().isNotEmpty)
                    _buildSearchEmptyState()
                  else
                    const ScheduleEmptyState()
                else
                  ...groups.asMap().entries.map((indexedEntry) {
                    final index = indexedEntry.key;
                    final group = indexedEntry.value;
                    final shouldAttachHeaderKey =
                        group.isToday && todayOngoingId == null && hasTodayGroup;
                    return _buildScheduleGroup(
                      group,
                      isFirstGroup: index == 0,
                      todayOngoingId: todayOngoingId,
                      attachTodayHeaderKey: shouldAttachHeaderKey,
                    );
                  }),
                KeyboardBottomSpacer(minHeight: context.rSpacing(96)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildScheduleGroup(
    _ScheduleDateGroup group, {
    bool isFirstGroup = false,
    String? todayOngoingId,
    bool attachTodayHeaderKey = false,
  }) {
    return Column(
      key: attachTodayHeaderKey ? _todayTargetKey : null,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: isFirstGroup ? 4 : 14, bottom: 8),
          child: Row(
            children: [
              if (group.isToday) ...[
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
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
        ),
        for (int i = 0; i < group.items.length; i++)
          ImpalScheduleCard(
            schedule: group.items[i],
            isLast: i == group.items.length - 1,
            targetKey: (group.items[i].id == todayOngoingId) ? _todayTargetKey : null,
            onEdit: () => _openEditSchedule(group.items[i]),
            onDelete: () => _deleteSchedule(group.items[i]),
            onToggleAlert: () {
              final item = group.items[i];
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
      ],
    );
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
