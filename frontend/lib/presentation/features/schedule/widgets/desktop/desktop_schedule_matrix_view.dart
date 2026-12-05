import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../smart_system/models/course_rubric_repository.dart';
import '../../../team/pop_up_create_meeting.dart';
import '../../models/schedule_model.dart';
import '../../models/schedule_repository.dart';
import '../../pop_up_konfirmasi_delete.dart';
import 'desktop_schedule_matrix_card.dart';
import 'desktop_schedule_matrix_table.dart';
import 'desktop_schedule_modal.dart';
import 'desktop_schedule_time_grid.dart';

/// Desktop Schedule workspace matching Home Page's flat dark-slate
/// aesthetic (`220 dp` Left Filter Sidebar with `Views`, `Categories`, & `Overview`,
/// and Full-Width Weekly Calendar Matrix preserving `DesktopScheduleMatrixTable`).
class DesktopScheduleMatrixView extends StatefulWidget {
  final String searchQuery;
  final bool isDrawerOpen;
  final VoidCallback? onAddSchedule;
  final VoidCallback? onResetSearch;

  const DesktopScheduleMatrixView({
    super.key,
    this.searchQuery = '',
    this.isDrawerOpen = false,
    this.onAddSchedule,
    this.onResetSearch,
  });

  @override
  State<DesktopScheduleMatrixView> createState() =>
      _DesktopScheduleMatrixViewState();
}

class _DesktopScheduleMatrixViewState extends State<DesktopScheduleMatrixView> {
  final ScheduleRepository _repo = ScheduleRepository();
  final CourseRubricRepository _courseRepo = CourseRubricRepository();
  final TextEditingController _searchController = TextEditingController();

  String _selectedView = 'Week';
  int _weekOffset = 0;
  DateTime? _selectedMiniCalendarDate;
  DateTime? _customRangeStart;
  DateTime? _customRangeEnd;
  ScheduleMatrixCategory? _selectedCategory;
  final GlobalKey _middleStackKey = GlobalKey();
  ScheduleDraftSlot? _draftSlot;
  bool _isCreateSlideOpen = false;
  Rect? _createAnchorRect;
  ScheduleMatrixItem? _inspectedItem;
  Rect? _detailAnchorRect;

  Rect? _globalToLocalAnchor(Rect? globalRect) {
    if (globalRect == null) return null;
    final ro = _middleStackKey.currentContext?.findRenderObject();
    if (ro is RenderBox && ro.hasSize) {
      final topLeft = ro.globalToLocal(globalRect.topLeft);
      return topLeft & globalRect.size;
    }
    return null;
  }

  final Set<String> _deletedBaseIds = <String>{};
  final Set<String> _mutedBaseIds = <String>{};

  static const Set<String> _defaultRepoIds = {
    'sch_1',
    'sch_2',
    'sch_3',
    'sch_4',
    'sch_5',
  };

  static DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime get _baseWeekStart {
    final today = _todayDate;
    return today.subtract(Duration(days: today.weekday - 1));
  }

  static const List<String> _dayShortEn = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _monthNamesEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Exact 14 weekly matrix items matching FigCraft `Desktop - Schedule Matrix (Weekly)` (node 2739).
  static const List<ScheduleMatrixItem> _figcraftBaseItems = [
    // Row 0: 08:00 - 09:30
    ScheduleMatrixItem(
      id: 'mtx_alpro_data',
      title: 'ALPRO & DATA',
      subtitle: 'KU1.02.04 • SIF-45',
      timeRange: '08:00 - 09:30 WIB',
      dayIndex: 4,
      slotIndex: 0,
      badgeLabel: 'Code',
      category: ScheduleMatrixCategory.kuliah,
    ),
    // Row 1: 09:30 - 11:30
    ScheduleMatrixItem(
      id: 'mtx_b_indo_ongoing',
      title: 'UBXCCB2 - B. INDONESIA',
      subtitle: 'KTT B-106 • SSIF-04-REG-GAB02',
      timeRange: '09:30 - 11:30 WIB',
      dayIndex: 0,
      slotIndex: 1,
      badgeLabel: 'Ongoing',
      category: ScheduleMatrixCategory.ongoing,
      isOngoing: true,
    ),
    ScheduleMatrixItem(
      id: 'mtx_pengujian_pl',
      title: 'PENGUJIAN PL',
      subtitle: 'KTT B-204 • SSIF-04',
      timeRange: '09:30 - 11:30 WIB',
      dayIndex: 1,
      slotIndex: 1,
      badgeLabel: 'Testing',
      category: ScheduleMatrixCategory.kuliah,
    ),
    ScheduleMatrixItem(
      id: 'mtx_kecerdasan_ai',
      title: 'KECERDASAN AI',
      subtitle: 'KU2.01.08 • SIF-45',
      timeRange: '09:30 - 11:30 WIB',
      dayIndex: 2,
      slotIndex: 1,
      badgeLabel: 'Lecture',
      category: ScheduleMatrixCategory.kuliah,
    ),
    ScheduleMatrixItem(
      id: 'mtx_b_indo_kamis',
      title: 'B. INDONESIA',
      subtitle: 'KTT B-106 • SSIF-04',
      timeRange: '09:30 - 11:30 WIB',
      dayIndex: 3,
      slotIndex: 1,
      badgeLabel: 'Lecture',
      category: ScheduleMatrixCategory.kuliah,
    ),
    ScheduleMatrixItem(
      id: 'mtx_sprint_review',
      title: 'SPRINT REVIEW',
      subtitle: 'Google Meet • Tim',
      timeRange: '10:00 - 11:30 WIB',
      dayIndex: 5,
      slotIndex: 1,
      badgeLabel: 'Team',
      category: ScheduleMatrixCategory.kelompok,
    ),
    // Row 2: 11:30 - 13:30
    ScheduleMatrixItem(
      id: 'mtx_mentoring',
      title: 'MENTORING',
      subtitle: 'Ruang Dosen KU1',
      timeRange: '11:30 - 12:30 WIB',
      dayIndex: 2,
      slotIndex: 2,
      badgeLabel: 'Personal',
      category: ScheduleMatrixCategory.studyLab,
    ),
    // Row 3: 13:30 - 15:30
    ScheduleMatrixItem(
      id: 'mtx_rekayasa_pl',
      title: 'REKAYASA PL',
      subtitle: 'KU3.03.12 • SIF-45',
      timeRange: '13:30 - 15:30 WIB',
      dayIndex: 0,
      slotIndex: 3,
      badgeLabel: 'Lecture',
      category: ScheduleMatrixCategory.kuliah,
    ),
    ScheduleMatrixItem(
      id: 'mtx_responsi_impal',
      title: 'RESPONSI IMPAL',
      subtitle: 'Lab RPL • Testing',
      timeRange: '13:30 - 15:30 WIB',
      dayIndex: 4,
      slotIndex: 3,
      badgeLabel: 'Testing',
      category: ScheduleMatrixCategory.kuliah,
    ),
    // Row 4: 15:30 - 17:30
    ScheduleMatrixItem(
      id: 'mtx_ai_study_hub',
      title: 'AI STUDY HUB',
      subtitle: 'Lab Cloud KU2',
      timeRange: '15:30 - 17:30 WIB',
      dayIndex: 2,
      slotIndex: 4,
      badgeLabel: 'Study',
      category: ScheduleMatrixCategory.studyLab,
    ),
    ScheduleMatrixItem(
      id: 'mtx_ui_ux_design',
      title: 'UI/UX DESIGN',
      subtitle: 'Lab TULT 03 • Desain',
      timeRange: '15:30 - 17:30 WIB',
      dayIndex: 3,
      slotIndex: 4,
      badgeLabel: 'Figma',
      category: ScheduleMatrixCategory.studyLab,
    ),
    // Row 5: 19:00 - 20:30
    ScheduleMatrixItem(
      id: 'mtx_meeting_impal',
      title: 'MEETING IMPAL',
      subtitle: 'Discord • Group IMPAL',
      timeRange: '19:00 - 20:30 WIB',
      dayIndex: 1,
      slotIndex: 5,
      badgeLabel: 'Team',
      category: ScheduleMatrixCategory.kelompok,
    ),
    ScheduleMatrixItem(
      id: 'mtx_sync_laporan',
      title: 'SYNC LAPORAN',
      subtitle: 'Google Meet • Review',
      timeRange: '19:30 - 21:00 WIB',
      dayIndex: 3,
      slotIndex: 5,
      badgeLabel: 'Team',
      category: ScheduleMatrixCategory.kelompok,
    ),
    ScheduleMatrixItem(
      id: 'mtx_sprint_prep',
      title: 'SPRINT 1 PREP',
      subtitle: 'Discord • Team IMPAL',
      timeRange: '19:00 - 20:30 WIB',
      dayIndex: 6,
      slotIndex: 5,
      badgeLabel: 'Team',
      category: ScheduleMatrixCategory.kelompok,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.searchQuery;
    _repo.init();
    _courseRepo.init();
    _courseRepo.addListener(_onCoursesChanged);
  }

  @override
  void didUpdateWidget(covariant DesktopScheduleMatrixView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery &&
        _searchController.text != widget.searchQuery) {
      _searchController.text = widget.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _courseRepo.removeListener(_onCoursesChanged);
    super.dispose();
  }

  void _onCoursesChanged() {
    if (mounted) setState(() {});
  }

  static const List<String> _monthFullNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  DateTime get _activeWeekStart =>
      _baseWeekStart.add(Duration(days: _weekOffset * 7));

  DateTime get _focusedDayDate => _selectedMiniCalendarDate ?? _baseWeekStart;

  DateTime get _displayedMonth {
    final ref = _selectedMiniCalendarDate ?? _activeWeekStart;
    return DateTime(ref.year, ref.month);
  }

  void _shiftPeriod(int delta) {
    setState(() {
      _customRangeStart = null;
      _customRangeEnd = null;
      if (_selectedView == 'Month') {
        final targetMonth = DateTime(
          _displayedMonth.year,
          _displayedMonth.month + delta,
          1,
        );
        final monday =
            targetMonth.subtract(Duration(days: targetMonth.weekday - 1));
        _selectedMiniCalendarDate = targetMonth;
        _weekOffset = (monday.difference(_baseWeekStart).inDays / 7).round();
      } else if (_selectedView == 'Today') {
        final nextDay = _focusedDayDate.add(Duration(days: delta));
        final monday = nextDay.subtract(Duration(days: nextDay.weekday - 1));
        _selectedMiniCalendarDate = nextDay;
        _weekOffset = (monday.difference(_baseWeekStart).inDays / 7).round();
      } else {
        _weekOffset += delta;
        _selectedMiniCalendarDate = _activeWeekStart;
      }
    });
  }

  List<DateTime>? get _customDatesList {
    if (_customRangeStart == null || _customRangeEnd == null) return null;
    final span = _customRangeEnd!.difference(_customRangeStart!).inDays + 1;
    if (span < 1 || span > 7) return null;
    return List.generate(
      span,
      (i) => _customRangeStart!.add(Duration(days: i)),
    );
  }

  String get _weekRangeLabel {
    if (_customRangeStart != null && _customRangeEnd != null) {
      final start = _customRangeStart!;
      final end = _customRangeEnd!;
      if (start == end) {
        return '${_monthFullNames[start.month - 1]} ${start.day}, ${start.year}';
      }
      final startMonth = _monthNamesEn[start.month - 1];
      final endMonth = _monthNamesEn[end.month - 1];
      if (start.year == end.year) {
        return '$startMonth ${start.day} – $endMonth ${end.day}, ${end.year}';
      }
      return '$startMonth ${start.day}, ${start.year} – $endMonth ${end.day}, ${end.year}';
    }
    if (_selectedView == 'Month') {
      final m = _displayedMonth;
      return '${_monthFullNames[m.month - 1]} ${m.year}';
    }
    if (_selectedView == 'Today') {
      final d = _focusedDayDate;
      return '${_monthFullNames[d.month - 1]} ${d.day}, ${d.year}';
    }
    final start = _activeWeekStart;
    final end = start.add(const Duration(days: 6));
    final startMonth = _monthNamesEn[start.month - 1];
    final endMonth = _monthNamesEn[end.month - 1];
    if (start.year == end.year) {
      return '$startMonth ${start.day} – $endMonth ${end.day}, ${end.year}';
    }
    return '$startMonth ${start.day}, ${start.year} – $endMonth ${end.day}, ${end.year}';
  }

  String get _academicWeekLabel {
    final weekNumber = (8 + _weekOffset).clamp(1, 32);
    final semester = weekNumber <= 16 ? 'Odd Sem' : 'Even Sem';
    return 'Week $weekNumber • $semester';
  }

  List<ScheduleMatrixDayHeader> _dayHeadersFor(List<ScheduleMatrixItem> items) {
    final start = _activeWeekStart;
    final today = _todayDate;
    return List.generate(7, (i) {
      final date = start.add(Duration(days: i));
      final month = _monthNamesEn[date.month - 1];
      final isToday = date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
      return ScheduleMatrixDayHeader(
        label: '${_dayShortEn[i]}, $month ${date.day}',
        isToday: isToday,
      );
    });
  }

  List<ScheduleMatrixItem> _buildAllItems(List<ScheduleModel> repoSchedules) {
    final items = _figcraftBaseItems
        .where((item) => !_deletedBaseIds.contains(item.id))
        .map(
          (item) => item.copyWith(
            isAlertEnabled: !_mutedBaseIds.contains(item.id),
          ),
        )
        .toList();

    final weekStart = DateTime(
      _activeWeekStart.year,
      _activeWeekStart.month,
      _activeWeekStart.day,
    );
    final weekEnd = weekStart.add(const Duration(days: 6));

    for (final s in repoSchedules) {
      if (_defaultRepoIds.contains(s.id) ||
          s.id == 'mock_ongoing_impal' ||
          s.id == 'mock_upcoming_Basdat') {
        continue;
      }
      final d = DateTime(s.date.year, s.date.month, s.date.day);
      if (_selectedView == 'Week' || _selectedView == 'Today') {
        if (d.isBefore(weekStart) || d.isAfter(weekEnd)) continue;
      }
      final dayIdx = d.weekday - 1; // Monday = 0 .. Sunday = 6
      if (dayIdx < 0 || dayIdx > 6) continue;

      final slotIdx = _mapTimeToSlotIndex(s.timeStart);
      final isOngoing = s.status.toLowerCase() == 'ongoing';
      final isMeeting = s.type.toLowerCase() == 'meeting';
      final isExternal = s.type.toLowerCase() == 'external';

      items.add(
        ScheduleMatrixItem(
          id: 'repo_${s.id}',
          title: s.title.toUpperCase(),
          subtitle: s.location ?? s.course ?? 'Classroom',
          timeRange: s.formattedTime,
          dayIndex: dayIdx,
          slotIndex: slotIdx,
          badgeLabel: isOngoing
              ? 'Ongoing'
              : (isMeeting ? 'Team' : (isExternal ? 'Study' : 'Lecture')),
          category: isOngoing
              ? ScheduleMatrixCategory.ongoing
              : (isMeeting
                  ? ScheduleMatrixCategory.kelompok
                  : (isExternal
                      ? ScheduleMatrixCategory.studyLab
                      : ScheduleMatrixCategory.kuliah)),
          isOngoing: isOngoing,
          notes: s.notes,
          teamName: s.teamName,
          statusLabel: s.status,
          isAlertEnabled: s.isAlertEnabled,
          linkedSchedule: s,
        ),
      );
    }
    return items;
  }

  int _mapTimeToSlotIndex(String timeStart) {
    final parts = timeStart.trim().split(':');
    final h = int.tryParse(parts.first) ?? 9;
    if (h < 9) return 0;
    if (h < 11) return 1;
    if (h < 13) return 2;
    if (h < 15) return 3;
    if (h < 18) return 4;
    return 5;
  }

  List<ScheduleMatrixItem> _filterItems(List<ScheduleMatrixItem> source) {
    var list = source;
    if (_selectedCategory != null) {
      list = list.where((item) {
        if (_selectedCategory == ScheduleMatrixCategory.ongoing) {
          return item.isOngoing ||
              item.category == ScheduleMatrixCategory.ongoing;
        }
        return item.category == _selectedCategory;
      }).toList();
    }

    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((item) {
        return item.title.toLowerCase().contains(q) ||
            item.subtitle.toLowerCase().contains(q) ||
            item.badgeLabel.toLowerCase().contains(q) ||
            item.timeRange.toLowerCase().contains(q) ||
            (item.notes?.toLowerCase().contains(q) ?? false);
      }).toList();
    }
    return list;
  }

  Future<void> _openCardSchedule(ScheduleMatrixItem item) async {
    final start = _activeWeekStart.add(Duration(days: item.dayIndex));
    final times = item.timeRange.replaceAll(' WIB', '').split(' - ');
    final timeStart = times.isNotEmpty ? times[0].trim() : '09:30';
    final timeEnd = times.length > 1 ? times[1].trim() : '11:30';

    final model = item.linkedSchedule ??
        ScheduleModel(
          id: item.id,
          title: item.title,
          type: item.category == ScheduleMatrixCategory.kelompok
              ? 'Meeting'
              : (item.category == ScheduleMatrixCategory.studyLab
                  ? 'External'
                  : 'Lecture'),
          course: item.title,
          location: item.subtitle,
          date: start,
          timeStart: timeStart,
          timeEnd: timeEnd,
          isAlertEnabled: item.isAlertEnabled,
        );

    await _openScheduleModelEditor(model);
  }

  Future<void> _openScheduleModelEditor(ScheduleModel model) async {
    if (model.type.trim().toLowerCase() == 'meeting') {
      await PopUpCreateMeeting.showEdit(context, existingSchedule: model);
    } else {
      await DesktopScheduleModal.show(context, schedule: model);
    }
  }

  Future<void> _handleDeleteItem(ScheduleMatrixItem item) async {
    final isMeeting = item.category == ScheduleMatrixCategory.kelompok ||
        (item.linkedSchedule?.type.trim().toLowerCase() == 'meeting');
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: isMeeting ? 'Delete Meeting?' : 'Delete Schedule?',
      message:
          'Are you sure you want to delete "${item.title}"? This action cannot be undone.',
    );
    if (confirmed != true || !mounted) return;

    final linked = item.linkedSchedule;
    if (linked != null && _repo.getById(linked.id) != null) {
      await _repo.deleteSchedule(linked.id);
      if (!mounted) return;
      _showDeleteFeedbackAndUndo(
        isMeeting: isMeeting,
        onUndo: () => _repo.addSchedule(linked),
      );
      return;
    }

    setState(() => _deletedBaseIds.add(item.id));
    _showDeleteFeedbackAndUndo(
      isMeeting: isMeeting,
      onUndo: () {
        if (mounted) {
          setState(() => _deletedBaseIds.remove(item.id));
        }
      },
    );
  }

  void _showDeleteFeedbackAndUndo({
    required bool isMeeting,
    required VoidCallback onUndo,
  }) {
    if (isMeeting) {
      PopUpPemberitahuan.meetingDeleted(context);
    } else {
      PopUpPemberitahuan.scheduleDeleted(context);
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          backgroundColor: AppColors.bgCard,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          content: Text(
            isMeeting ? 'Meeting deleted' : 'Schedule deleted',
            style: const TextStyle(color: Colors.white, fontFamily: 'Inter'),
          ),
          action: SnackBarAction(
            label: 'UNDO',
            textColor: AppColors.primaryAccent,
            onPressed: onUndo,
          ),
        ),
      );
    }
  }

  Future<void> _handleToggleAlertItem(ScheduleMatrixItem item) async {
    final linked = item.linkedSchedule;
    if (linked != null && _repo.getById(linked.id) != null) {
      await _toggleRepoModelAlert(linked);
      return;
    }

    final bool isNowActive = _mutedBaseIds.contains(item.id);
    setState(() {
      if (isNowActive) {
        _mutedBaseIds.remove(item.id);
      } else {
        _mutedBaseIds.add(item.id);
      }
    });

    PopUpPemberitahuan.show(
      context,
      title: isNowActive ? 'Schedule Alert Active' : 'Schedule Alert Muted',
      message: isNowActive
          ? 'Reminders enabled for "${item.title}".'
          : 'Reminders muted for "${item.title}".',
      icon: isNowActive
          ? Icons.notifications_active_rounded
          : Icons.notifications_off_outlined,
      iconBgColor: isNowActive
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.neutralColor,
    );
  }

  Future<void> _toggleRepoModelAlert(ScheduleModel model) async {
    final updated = model.copyWith(isAlertEnabled: !model.isAlertEnabled);
    await _repo.updateSchedule(updated);
    if (!mounted) return;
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
    return Container(
      color: AppColors.bgPrimary,
      child: ValueListenableBuilder<List<ScheduleModel>>(
        valueListenable: _repo.schedulesNotifier,
        builder: (context, repoSchedules, _) {
          final allItems = _buildAllItems(repoSchedules);
          final filteredItems = _filterItems(allItems);

          final addedRepo = repoSchedules
              .where((s) => !_defaultRepoIds.contains(s.id))
              .toList();
          final deletedDefaultRepoCount = _defaultRepoIds
              .where((id) => !repoSchedules.any((s) => s.id == id))
              .length;
          final deletedBaseItems = _figcraftBaseItems
              .where((i) => _deletedBaseIds.contains(i.id))
              .toList();
          final deletedTeamCount = deletedBaseItems
              .where((i) => i.category == ScheduleMatrixCategory.kelompok)
              .length;
          final deletedTodayCount =
              deletedBaseItems.where((i) => i.dayIndex == 0).length;
          final addedTeamCount = addedRepo
              .where((s) => s.type.toLowerCase() == 'meeting')
              .length;

          final totalSessions = (15 -
                  _deletedBaseIds.length -
                  deletedDefaultRepoCount +
                  addedRepo.length)
              .clamp(0, 999);
          final todayClasses = (2 - deletedTodayCount).clamp(0, 99);
          final teamMeetings =
              (5 - deletedTeamCount + addedTeamCount).clamp(0, 99);
          final studyHours = (totalSessions * 2).clamp(0, 999);

          final liveSks = _courseRepo.courses.fold<int>(
            0,
            (sum, c) => sum + c.credits,
          );
          final activeSks = liveSks > 0 ? liveSks : 18;

          return LayoutBuilder(
            builder: (context, constraints) {
              final showLeftPane =
                  !widget.isDrawerOpen && constraints.maxWidth >= 820;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showLeftPane)
                    SizedBox(
                      width: 240.0,
                      child: _buildLeftFilterPane(
                        allItems: allItems,
                        totalSessions: totalSessions,
                        todayClasses: todayClasses,
                        studyHours: studyHours,
                        activeSks: activeSks,
                        teamMeetings: teamMeetings,
                      ),
                    ),
                  Expanded(
                    child: _buildMiddleCalendarPane(
                      filteredItems: filteredItems,
                      repoSchedules: repoSchedules,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildLeftFilterPane({
    required List<ScheduleMatrixItem> allItems,
    required int totalSessions,
    required int todayClasses,
    required int studyHours,
    required int activeSks,
    required int teamMeetings,
  }) {
    final lectureCount = allItems
        .where((i) => i.category == ScheduleMatrixCategory.kuliah)
        .length;
    final teamCount = allItems
        .where((i) => i.category == ScheduleMatrixCategory.kelompok)
        .length;
    final studyLabCount = allItems
        .where((i) => i.category == ScheduleMatrixCategory.studyLab)
        .length;
    final ongoingCount = allItems
        .where(
          (i) => i.isOngoing || i.category == ScheduleMatrixCategory.ongoing,
        )
        .length;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          right: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        children: [
          DesktopMiniMonthCalendar(
            activeWeekStart: _activeWeekStart,
            todayDate: _todayDate,
            selectedStartDate: _customRangeStart,
            selectedEndDate: _customRangeEnd,
            onRangeSelected: (start, end) {
              final monday = start.subtract(Duration(days: start.weekday - 1));
              final diffDays = monday.difference(_baseWeekStart).inDays;
              final span = end.difference(start).inDays + 1;
              setState(() {
                _selectedMiniCalendarDate = start;
                _weekOffset = (diffDays / 7).round();
                _customRangeStart = start;
                _customRangeEnd = end;
                if (span == 1) {
                  _selectedView = 'Today';
                } else if (span <= 7) {
                  _selectedView = 'Week';
                } else {
                  _selectedView = 'Month';
                }
              });
            },
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 14),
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
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_schedule_view_Today'),
            icon: Icons.today_rounded,
            label: 'Today',
            count: todayClasses,
            isSelected: _selectedView == 'Today',
            onTap: () => setState(() {
              _selectedView = 'Today';
              _weekOffset = 0;
              _selectedMiniCalendarDate = _todayDate;
              _customRangeStart = null;
              _customRangeEnd = null;
            }),
          ),
          const SizedBox(height: 2),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_schedule_view_Week'),
            icon: Icons.view_week_rounded,
            label: 'Week',
            count: totalSessions,
            isSelected: _selectedView == 'Week',
            onTap: () => setState(() {
              _selectedView = 'Week';
              _customRangeStart = null;
              _customRangeEnd = null;
            }),
          ),
          const SizedBox(height: 2),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_schedule_view_Month'),
            icon: Icons.date_range_rounded,
            label: 'Month',
            count: allItems.length,
            isSelected: _selectedView == 'Month',
            onTap: () => setState(() {
              _selectedView = 'Month';
              _customRangeStart = null;
              _customRangeEnd = null;
            }),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Categories',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_legend_kuliah'),
            dotColor: const Color(0xFF6CD2DB),
            label: 'Lecture',
            count: lectureCount,
            isSelected: _selectedCategory == ScheduleMatrixCategory.kuliah,
            onTap: () => setState(() {
              _selectedCategory =
                  _selectedCategory == ScheduleMatrixCategory.kuliah
                      ? null
                      : ScheduleMatrixCategory.kuliah;
            }),
          ),
          const SizedBox(height: 2),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_legend_kelompok'),
            dotColor: const Color(0xFF7B61FF),
            label: 'Team',
            count: teamCount,
            isSelected: _selectedCategory == ScheduleMatrixCategory.kelompok,
            onTap: () => setState(() {
              _selectedCategory =
                  _selectedCategory == ScheduleMatrixCategory.kelompok
                      ? null
                      : ScheduleMatrixCategory.kelompok;
            }),
          ),
          const SizedBox(height: 2),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_legend_studyLab'),
            dotColor: const Color(0xFF60A5FA),
            label: 'Study / Lab',
            count: studyLabCount,
            isSelected: _selectedCategory == ScheduleMatrixCategory.studyLab,
            onTap: () => setState(() {
              _selectedCategory =
                  _selectedCategory == ScheduleMatrixCategory.studyLab
                      ? null
                      : ScheduleMatrixCategory.studyLab;
            }),
          ),
          const SizedBox(height: 2),
          _ScheduleLeftNavRow(
            itemKey: const ValueKey('desktop_legend_ongoing'),
            dotColor: AppColors.primary,
            label: 'Ongoing',
            count: ongoingCount,
            isSelected: _selectedCategory == ScheduleMatrixCategory.ongoing,
            onTap: () => setState(() {
              _selectedCategory =
                  _selectedCategory == ScheduleMatrixCategory.ongoing
                      ? null
                      : ScheduleMatrixCategory.ongoing;
            }),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Overview',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          _ScheduleOverviewRow(
            icon: Icons.schedule_rounded,
            label: 'Study Hours',
            value: '${studyHours}h',
          ),
          const SizedBox(height: 2),
          _ScheduleOverviewRow(
            icon: Icons.school_outlined,
            label: 'Active SKS',
            value: '$activeSks',
          ),
          const SizedBox(height: 2),
          _ScheduleOverviewRow(
            icon: Icons.groups_outlined,
            label: 'Team Meetings',
            value: '$teamMeetings',
          ),
        ],
      ),
    );
  }

  Widget _buildMiddleCalendarPane({
    required List<ScheduleMatrixItem> filteredItems,
    required List<ScheduleModel> repoSchedules,
  }) {
    ScheduleMatrixItem? liveInspected;
    if (_inspectedItem != null) {
      liveInspected = allItemsFallback(filteredItems, _inspectedItem!);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopToolbar(),
        Expanded(
          child: LayoutBuilder(
            builder: (context, stackConstraints) {
              final stackW = stackConstraints.maxWidth;
              final stackH = stackConstraints.maxHeight;

              // Position Create panel next to the dragged card (prefer left of card)
              const double createPanelW = 390.0;
              final double createPanelH =
                  (stackH - 28).clamp(320.0, 560.0);
              double createLeft = (stackW - createPanelW - 24).clamp(12.0, stackW);
              double createTop = 12.0;
              Offset createSlideBegin = const Offset(0.35, 0.0);
              if (_createAnchorRect != null) {
                final a = _createAnchorRect!;
                if (a.left - 12 >= createPanelW) {
                  createLeft = a.left - createPanelW - 12;
                  createSlideBegin = const Offset(0.35, 0.0);
                } else {
                  createLeft = (a.right + 12)
                      .clamp(12.0, (stackW - createPanelW - 12).clamp(12.0, stackW));
                  createSlideBegin = const Offset(-0.35, 0.0);
                }
                createTop = a.top.clamp(
                  12.0,
                  (stackH - createPanelH - 12).clamp(12.0, stackH),
                );
              }

              // Position Detail panel next to the clicked card (prefer right of card)
              const double detailPanelW = 340.0;
              double detailLeft = 28.0;
              double detailTop = 16.0;
              Offset detailSlideBegin = const Offset(-0.35, 0.0);
              if (_detailAnchorRect != null) {
                final a = _detailAnchorRect!;
                if (stackW - a.right - 12 >= detailPanelW) {
                  detailLeft = a.right + 12;
                  detailSlideBegin = const Offset(-0.35, 0.0);
                } else {
                  detailLeft = (a.left - detailPanelW - 12)
                      .clamp(12.0, (stackW - detailPanelW - 12).clamp(12.0, stackW));
                  detailSlideBegin = const Offset(0.35, 0.0);
                }
                detailTop = a.top.clamp(
                  12.0,
                  (stackH - 320.0 - 12).clamp(12.0, stackH),
                );
              }

              return Stack(
                key: _middleStackKey,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: _searchController.text.trim().isNotEmpty &&
                            filteredItems.isEmpty
                        ? Align(
                            alignment: Alignment.topCenter,
                            child: _buildEmptySearchBanner(),
                          )
                        : (_selectedView == 'Month'
                            ? DesktopScheduleMonthGrid(
                                displayedMonth: _displayedMonth,
                                todayDate: _todayDate,
                                rangeStartDate: _customRangeStart,
                                rangeEndDate: _customRangeEnd,
                                items: filteredItems,
                                onCardTap: (item) => setState(() {
                                  _inspectedItem = item;
                                  _detailAnchorRect = null;
                                  _isCreateSlideOpen = false;
                                  _draftSlot = null;
                                }),
                                onDayTap: (date) {
                                  final monday = date.subtract(
                                    Duration(days: date.weekday - 1),
                                  );
                                  setState(() {
                                    _selectedMiniCalendarDate = date;
                                    _customRangeStart = date;
                                    _customRangeEnd = date;
                                    _weekOffset = (monday
                                                .difference(_baseWeekStart)
                                                .inDays /
                                            7)
                                        .round();
                                    _selectedView = 'Today';
                                  });
                                },
                              )
                            : DesktopScheduleTimeGrid(
                                dayHeaders: _dayHeadersFor(filteredItems),
                                activeWeekStart: _activeWeekStart,
                                todayDate: _todayDate,
                                customDates: _customDatesList,
                                items: filteredItems,
                                focusedDayIndex: _selectedView == 'Today'
                                    ? (_focusedDayDate.weekday - 1)
                                    : null,
                                draftSlot: _draftSlot,
                                onCardTapWithRect: (item, globalRect) =>
                                    setState(() {
                                  _inspectedItem = item;
                                  _detailAnchorRect =
                                      _globalToLocalAnchor(globalRect);
                                  _isCreateSlideOpen = false;
                                  _draftSlot = null;
                                  _createAnchorRect = null;
                                }),
                                onDeleteCard: _handleDeleteItem,
                                onToggleAlertCard: _handleToggleAlertItem,
                                onCreateSlotSelected: (draft, globalRect) =>
                                    setState(() {
                                  _draftSlot = draft;
                                  _createAnchorRect =
                                      _globalToLocalAnchor(globalRect);
                                  _isCreateSlideOpen = true;
                                  _inspectedItem = null;
                                  _detailAnchorRect = null;
                                }),
                              )),
                  ),
                  // Non-dimming Detail Panel anchored next to clicked card
                  Positioned(
                    left: detailLeft,
                    top: detailTop,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => SlideTransition(
                        position: Tween<Offset>(
                          begin: detailSlideBegin,
                          end: Offset.zero,
                        ).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: liveInspected == null
                          ? const SizedBox.shrink()
                          : _FloatingScheduleDetailCard(
                              key: ValueKey('detail_${liveInspected.id}'),
                              item: liveInspected,
                              activeWeekStart: _activeWeekStart,
                              onClose: () => setState(() {
                                _inspectedItem = null;
                              }),
                              onEdit: () {
                                final target = liveInspected!;
                                setState(() {
                                  _inspectedItem = null;
                                });
                                _openCardSchedule(target);
                              },
                              onDelete: () async {
                                final target = liveInspected!;
                                setState(() {
                                  _inspectedItem = null;
                                });
                                await _handleDeleteItem(target);
                              },
                              onToggleAlert: () =>
                                  _handleToggleAlertItem(liveInspected!),
                            ),
                    ),
                  ),
                  // Non-dimming Create Schedule Panel anchored next to dragged card
                  Positioned(
                    left: createLeft,
                    top: createTop,
                    height: createPanelH,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => SlideTransition(
                        position: Tween<Offset>(
                          begin: createSlideBegin,
                          end: Offset.zero,
                        ).animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: (!_isCreateSlideOpen || _draftSlot == null)
                          ? const SizedBox.shrink()
                          : Container(
                              key: const ValueKey(
                                'desktop_schedule_slide_create_panel',
                              ),
                              width: createPanelW,
                              decoration: BoxDecoration(
                                color: AppColors.bgSidebar,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: AppColors.borderSubtle),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x44000000),
                                    blurRadius: 20,
                                    offset: Offset(-4, 6),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: DesktopScheduleModal(
                                embeddedPanel: true,
                                initialDate: _draftSlot!.date,
                                initialStartTime: _draftSlot!.startTime,
                                initialEndTime: _draftSlot!.endTime,
                                onClose: () {
                                  if (mounted) {
                                    setState(() {
                                      _isCreateSlideOpen = false;
                                      _draftSlot = null;
                                    });
                                  }
                                },
                              ),
                            ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  ScheduleMatrixItem? allItemsFallback(
    List<ScheduleMatrixItem> list,
    ScheduleMatrixItem current,
  ) {
    for (final item in list) {
      if (item.id == current.id) return item;
    }
    return current;
  }

  Widget _buildTopToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Text(
                  'Schedule',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: AppColors.bgSidebar,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const ValueKey('desktop_schedule_prev_week'),
                        tooltip: 'Previous',
                        onPressed: () => _shiftPeriod(-1),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        icon: const Icon(
                          Icons.chevron_left_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          _weekRangeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('desktop_schedule_next_week'),
                        tooltip: 'Next',
                        onPressed: () => _shiftPeriod(1),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.skyBadge,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _academicWeekLabel,
                        style: const TextStyle(
                          color: Color(0xFF1E398A),
                          fontSize: 11,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  key: const ValueKey('desktop_schedule_today_btn'),
                  onPressed: () => setState(() {
                    _weekOffset = 0;
                    _selectedMiniCalendarDate = _todayDate;
                    _customRangeStart = null;
                    _customRangeEnd = null;
                    _selectedView = 'Week';
                  }),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryAccent,
                    side: const BorderSide(color: AppColors.borderSubtle),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Today'),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 175,
                  height: 36,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF475569)),
                    ),
                    child: TextField(
                      key: const ValueKey('desktop_schedule_search_field'),
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFamily: 'Inter',
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search schedule...',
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
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 34,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 8,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.textMuted,
                                  size: 16,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  widget.onResetSearch?.call();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    key: const ValueKey('desktop_schedule_add_btn'),
                    onPressed: widget.onAddSchedule ??
                        () => DesktopScheduleModal.show(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Schedule'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySearchBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.bgSidebar,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.event_busy_rounded,
            size: 32,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'No schedules match "${_searchController.text.trim()}"',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Try searching another course, room, or reset the search query.',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            key: const ValueKey('desktop_schedule_clear_search_btn'),
            onPressed: () {
              _searchController.clear();
              widget.onResetSearch?.call();
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Clear Search',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleLeftNavRow extends StatelessWidget {
  final Key? itemKey;
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _ScheduleLeftNavRow({
    this.itemKey,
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
      color: isSelected
          ? AppColors.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: itemKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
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
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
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
                    color: isSelected ? Colors.white : AppColors.textMuted,
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textSubtle,
                  fontSize: 11.5,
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

class _ScheduleOverviewRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ScheduleOverviewRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingScheduleDetailCard extends StatelessWidget {
  final ScheduleMatrixItem item;
  final DateTime activeWeekStart;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleAlert;

  const _FloatingScheduleDetailCard({
    super.key,
    required this.item,
    required this.activeWeekStart,
    required this.onClose,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleAlert,
  });

  static const List<String> _dayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  Color get _accent {
    if (item.isOngoing || item.category == ScheduleMatrixCategory.ongoing) {
      return const Color(0xFFFF826E);
    }
    return switch (item.category) {
      ScheduleMatrixCategory.kuliah => const Color(0xFFFF7D65),
      ScheduleMatrixCategory.kelompok => const Color(0xFF4A90E2),
      ScheduleMatrixCategory.studyLab => const Color(0xFF38EF7D),
      ScheduleMatrixCategory.ongoing => const Color(0xFFFF826E),
    };
  }

  Future<void> _launchMeetingUrl(BuildContext context, String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(
      trimmed.contains('://') ? trimmed : 'https://$trimmed',
    );
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final date = activeWeekStart.add(Duration(days: item.dayIndex));
    final dayLabel = _dayShort[item.dayIndex.clamp(0, 6)];
    final monthLabel = _monthShort[date.month - 1];
    final linked = item.linkedSchedule;
    final hasMeetingUrl = linked?.hasMeetingUrl == true;
    final statusText = item.isOngoing
        ? 'Ongoing'
        : (linked?.status ?? item.statusLabel);
    final isOngoingStatus = statusText.toLowerCase() == 'ongoing';

    return Container(
      key: const ValueKey('desktop_schedule_detail_slide_panel'),
      width: 344,
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: _accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isOngoingStatus
                                ? const Color(0xFFFF826E)
                                : const Color(0xFF8E95A5)
                                    .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                            border: isOngoingStatus
                                ? null
                                : Border.all(
                                    color: const Color(0xFF8E95A5)
                                        .withValues(alpha: 0.35),
                                  ),
                          ),
                          child: Text(
                            statusText,
                            style: TextStyle(
                              color: isOngoingStatus
                                  ? Colors.white
                                  : const Color(0xFF8E95A5),
                              fontSize: 9.5,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$dayLabel, $monthLabel ${date.day}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF8E95A5),
                              fontSize: 11,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey(
                            'desktop_schedule_detail_close_btn',
                          ),
                          onPressed: onClose,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Color(0xFF8E95A5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8E95A5),
                        fontSize: 11,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.bgSidebar,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: _accent.withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.access_time_filled_rounded,
                                  size: 11,
                                  color: _accent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.timeRange,
                                  style: const TextStyle(
                                    color: Color(0xFF8E95A5),
                                    fontSize: 11,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                item.isAlertEnabled
                                    ? Icons.notifications_active_outlined
                                    : Icons.notifications_off_outlined,
                                size: 15,
                                color: item.isAlertEnabled
                                    ? AppColors.primaryAccent
                                    : const Color(0xFF8E95A5),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Reminder Alert',
                                  style: TextStyle(
                                    color: Color(0xFF8E95A5),
                                    fontSize: 11,
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              InkWell(
                                key: const ValueKey(
                                  'desktop_schedule_detail_alert_pill',
                                ),
                                onTap: onToggleAlert,
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.isAlertEnabled
                                        ? AppColors.primaryAccent
                                            .withValues(alpha: 0.16)
                                        : AppColors.bgCard,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: item.isAlertEnabled
                                          ? AppColors.primaryAccent
                                              .withValues(alpha: 0.45)
                                          : AppColors.borderSubtle,
                                    ),
                                  ),
                                  child: Stack(
                                    alignment: AlignmentDirectional.centerStart,
                                    children: [
                                      const Opacity(
                                        opacity: 0,
                                        child: ExcludeSemantics(
                                          child: Text(
                                            'Active',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontFamily: 'Inter',
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        item.isAlertEnabled
                                            ? 'Active'
                                            : 'Muted',
                                        style: TextStyle(
                                          color: item.isAlertEnabled
                                              ? AppColors.primaryAccent
                                              : const Color(0xFF8E95A5),
                                          fontSize: 10,
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (item.notes != null &&
                              item.notes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.notes!,
                              style: const TextStyle(
                                color: Color(0xFF8E95A5),
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasMeetingUrl) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          key: const ValueKey(
                            'desktop_schedule_detail_join_call_btn',
                          ),
                          onPressed: () => _launchMeetingUrl(
                            context,
                            linked!.meetingUrl!,
                          ),
                          icon: const Icon(Icons.videocam_rounded, size: 15),
                          label: const Text('Join Call'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey(
                              'desktop_schedule_detail_edit_btn',
                            ),
                            onPressed: onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(
                                color: AppColors.borderSubtle,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey(
                              'desktop_schedule_detail_delete_btn',
                            ),
                            onPressed: onDelete,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 15,
                            ),
                            label: const Text('Delete'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFFA6144),
                              side: const BorderSide(
                                color: AppColors.borderSubtle,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

