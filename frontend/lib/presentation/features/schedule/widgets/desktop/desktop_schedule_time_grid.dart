import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'desktop_schedule_matrix_card.dart';
import 'desktop_schedule_matrix_table.dart';

/// Compact 1-month mini calendar for the Desktop Schedule left sidebar,
/// inspired by Google Calendar's sidebar month picker. Supports single-day click
/// as well as click-and-drag range selection (1 day, 2–7 days, or up to 4 weeks).
class DesktopMiniMonthCalendar extends StatefulWidget {
  final DateTime activeWeekStart;
  final DateTime todayDate;
  final DateTime? selectedStartDate;
  final DateTime? selectedEndDate;
  final bool highlightFullMonth;
  final void Function(DateTime start, DateTime end) onRangeSelected;

  const DesktopMiniMonthCalendar({
    super.key,
    required this.activeWeekStart,
    required this.todayDate,
    this.selectedStartDate,
    this.selectedEndDate,
    this.highlightFullMonth = false,
    required this.onRangeSelected,
  });

  @override
  State<DesktopMiniMonthCalendar> createState() =>
      _DesktopMiniMonthCalendarState();
}

class _DesktopMiniMonthCalendarState extends State<DesktopMiniMonthCalendar> {
  late DateTime _displayedMonth;
  DateTime? _dragAnchorDate;
  DateTime? _dragHoverDate;

  static const int _maxRangeDays = 28; // 4 weeks max
  static const double _rowTotalHeight = 26.0; // 24 cell + 2 bottom padding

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

  static const List<String> _weekdayInitials = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  DateTime _resolveTargetMonth() {
    if (widget.selectedStartDate != null) {
      return DateTime(
        widget.selectedStartDate!.year,
        widget.selectedStartDate!.month,
      );
    }
    final weekEnd = widget.activeWeekStart.add(const Duration(days: 6));
    if (!widget.todayDate.isBefore(widget.activeWeekStart) &&
        !widget.todayDate.isAfter(weekEnd)) {
      return DateTime(widget.todayDate.year, widget.todayDate.month);
    }
    final midWeek = widget.activeWeekStart.add(const Duration(days: 3));
    return DateTime(midWeek.year, midWeek.month);
  }

  @override
  void initState() {
    super.initState();
    _displayedMonth = _resolveTargetMonth();
  }

  @override
  void didUpdateWidget(covariant DesktopMiniMonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeWeekStart != widget.activeWeekStart ||
        oldWidget.selectedStartDate != widget.selectedStartDate) {
      final newMonth = _resolveTargetMonth();
      if (newMonth != _displayedMonth) {
        _displayedMonth = newMonth;
      }
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
      );
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  ({DateTime start, DateTime end}) _clampRange(DateTime anchor, DateTime other) {
    final a = _dateOnly(anchor);
    final b = _dateOnly(other);
    final rawSpan = (b.difference(a).inDays).abs() + 1;

    if (rawSpan <= 7) {
      return !b.isBefore(a) ? (start: a, end: b) : (start: b, end: a);
    }

    // Snap > 7 days to full week multiples (2 weeks = 14d, 3 weeks = 21d, max 4 weeks = 28d)
    final weeks = ((rawSpan - 1) ~/ 7 + 1).clamp(2, 4);
    final snappedDays = (weeks * 7).clamp(14, _maxRangeDays);

    if (!b.isBefore(a)) {
      return (start: a, end: a.add(Duration(days: snappedDays - 1)));
    } else {
      return (start: a.subtract(Duration(days: snappedDays - 1)), end: a);
    }
  }

  DateTime _dateAtOffset(
    Offset localPosition,
    double gridWidth,
    DateTime gridStart,
  ) {
    final cellW = gridWidth / 7.0;
    final col = (localPosition.dx / cellW).floor().clamp(0, 6);
    final row = (localPosition.dy / _rowTotalHeight).floor().clamp(0, 5);
    return gridStart.add(Duration(days: row * 7 + col));
  }

  @override
  Widget build(BuildContext context) {
    final firstOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final startOffset = firstOfMonth.weekday - 1; // Monday = 0 .. Sunday = 6
    final gridStart = firstOfMonth.subtract(Duration(days: startOffset));

    final ({DateTime start, DateTime end}) activeRange;
    if (_dragAnchorDate != null && _dragHoverDate != null) {
      activeRange = _clampRange(_dragAnchorDate!, _dragHoverDate!);
    } else if (widget.selectedStartDate != null &&
        widget.selectedEndDate != null) {
      activeRange = _clampRange(
        widget.selectedStartDate!,
        widget.selectedEndDate!,
      );
    } else if (widget.highlightFullMonth) {
      final lastOfMonth =
          DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0);
      activeRange = (
        start: firstOfMonth.subtract(Duration(days: firstOfMonth.weekday - 1)),
        end: lastOfMonth.add(Duration(days: 7 - lastOfMonth.weekday)),
      );
    } else {
      final weekStart = _dateOnly(widget.activeWeekStart);
      activeRange = (
        start: weekStart,
        end: weekStart.add(const Duration(days: 6)),
      );
    }

    return Column(
      key: const ValueKey('desktop_schedule_mini_calendar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_monthFullNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('desktop_mini_cal_prev_month'),
              tooltip: 'Previous Month',
              onPressed: () => _shiftMonth(-1),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              icon: const Icon(
                Icons.chevron_left_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ),
            IconButton(
              key: const ValueKey('desktop_mini_cal_next_month'),
              tooltip: 'Next Month',
              onPressed: () => _shiftMonth(1),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              icon: const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final initial in _weekdayInitials)
              Expanded(
                child: Center(
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: AppColors.textSubtle,
                      fontSize: 10.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, gridConstraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanDown: (details) {
                final d = _dateAtOffset(
                  details.localPosition,
                  gridConstraints.maxWidth,
                  gridStart,
                );
                setState(() {
                  _dragAnchorDate = d;
                  _dragHoverDate = d;
                });
              },
              onPanStart: (details) {
                final d = _dateAtOffset(
                  details.localPosition,
                  gridConstraints.maxWidth,
                  gridStart,
                );
                setState(() {
                  _dragAnchorDate ??= d;
                  _dragHoverDate = d;
                });
              },
              onPanUpdate: (details) {
                if (_dragAnchorDate == null) return;
                final d = _dateAtOffset(
                  details.localPosition,
                  gridConstraints.maxWidth,
                  gridStart,
                );
                if (d != _dragHoverDate) {
                  setState(() => _dragHoverDate = d);
                }
              },
              onPanEnd: (_) {
                if (_dragAnchorDate != null && _dragHoverDate != null) {
                  final r = _clampRange(_dragAnchorDate!, _dragHoverDate!);
                  setState(() {
                    _dragAnchorDate = null;
                    _dragHoverDate = null;
                  });
                  widget.onRangeSelected(r.start, r.end);
                }
              },
              onPanCancel: () {
                setState(() {
                  _dragAnchorDate = null;
                  _dragHoverDate = null;
                });
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int row = 0; row < 6; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        children: [
                          for (int col = 0; col < 7; col++)
                            Expanded(
                              child: _buildDayCell(
                                date:
                                    gridStart.add(Duration(days: row * 7 + col)),
                                inCurrentMonth: gridStart
                                        .add(Duration(days: row * 7 + col))
                                        .month ==
                                    _displayedMonth.month,
                                inSelectedRange: !gridStart
                                        .add(Duration(days: row * 7 + col))
                                        .isBefore(activeRange.start) &&
                                    !gridStart
                                        .add(Duration(days: row * 7 + col))
                                        .isAfter(activeRange.end),
                                isRangeStart: _isSameDay(
                                  gridStart.add(Duration(days: row * 7 + col)),
                                  activeRange.start,
                                ),
                                isRangeEnd: _isSameDay(
                                  gridStart.add(Duration(days: row * 7 + col)),
                                  activeRange.end,
                                ),
                                isToday: _isSameDay(
                                  gridStart.add(Duration(days: row * 7 + col)),
                                  widget.todayDate,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDayCell({
    required DateTime date,
    required bool inCurrentMonth,
    required bool inSelectedRange,
    required bool isRangeStart,
    required bool isRangeEnd,
    required bool isToday,
  }) {
    final BorderRadius? bandRadius;
    if (inSelectedRange && isRangeStart && isRangeEnd) {
      bandRadius = BorderRadius.circular(999);
    } else if (inSelectedRange && (isRangeStart || date.weekday == DateTime.monday)) {
      bandRadius = const BorderRadius.horizontal(left: Radius.circular(999));
    } else if (inSelectedRange && (isRangeEnd || date.weekday == DateTime.sunday)) {
      bandRadius = const BorderRadius.horizontal(right: Radius.circular(999));
    } else {
      bandRadius = null;
    }

    final isEndpoint = isToday || (inSelectedRange && (isRangeStart || isRangeEnd));

    return Container(
      height: 24,
      decoration: BoxDecoration(
        color: inSelectedRange
            ? AppColors.primary.withValues(alpha: 0.16)
            : Colors.transparent,
        borderRadius: bandRadius,
      ),
      child: Center(
        child: InkWell(
          key: ValueKey(
            'desktop_mini_cal_day_${date.year}_${date.month}_${date.day}',
          ),
          onTap: () => widget.onRangeSelected(date, date),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: isToday
                  ? AppColors.primary
                  : (isEndpoint
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : Colors.transparent),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${date.day}',
              style: TextStyle(
                color: isEndpoint
                    ? Colors.white
                    : (inCurrentMonth
                        ? (inSelectedRange ? Colors.white : AppColors.textMuted)
                        : AppColors.textSubtle.withValues(alpha: 0.55)),
                fontSize: 10.5,
                fontFamily: 'Inter',
                fontWeight: isEndpoint || inSelectedRange
                    ? FontWeight.w700
                    : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selected time-range slot produced by dragging vertically on a day column.
class ScheduleDraftSlot {
  final DateTime date;
  final TimeOfDay startTime;
  final TimeOfDay endTime;

  const ScheduleDraftSlot({
    required this.date,
    required this.startTime,
    required this.endTime,
  });
}

/// Google Calendar-inspired hourly time-grid weekly calendar for Desktop Schedule.
class DesktopScheduleTimeGrid extends StatefulWidget {
  final List<ScheduleMatrixDayHeader> dayHeaders;
  final DateTime activeWeekStart;
  final DateTime todayDate;
  final List<DateTime>? customDates;
  final List<ScheduleMatrixItem> items;
  final int? focusedDayIndex;
  final ScheduleDraftSlot? draftSlot;
  final ValueChanged<ScheduleMatrixItem>? onCardTap;
  final void Function(ScheduleMatrixItem item, Rect? globalRect)?
      onCardTapWithRect;
  final ValueChanged<ScheduleMatrixItem>? onDeleteCard;
  final ValueChanged<ScheduleMatrixItem>? onToggleAlertCard;
  final void Function(ScheduleDraftSlot draft, Rect? globalRect)?
      onCreateSlotSelected;

  const DesktopScheduleTimeGrid({
    super.key,
    required this.dayHeaders,
    required this.activeWeekStart,
    required this.todayDate,
    this.customDates,
    required this.items,
    this.focusedDayIndex,
    this.draftSlot,
    this.onCardTap,
    this.onCardTapWithRect,
    this.onDeleteCard,
    this.onToggleAlertCard,
    this.onCreateSlotSelected,
  });

  @override
  State<DesktopScheduleTimeGrid> createState() =>
      _DesktopScheduleTimeGridState();
}

class _DesktopScheduleTimeGridState extends State<DesktopScheduleTimeGrid> {
  static const int _startHour = 0;
  static const int _endHour = 24;
  static const double _hourHeight = 52.0;
  static const double _timeColWidth = 62.0;
  static const double _headerHeight = 58.0;
  static const double _minTableWidth = 760.0;

  static const List<String> _weekdayShortUpper = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  late final ScrollController _verticalScrollController;
  DateTime? _dragDate;
  int? _dragStartMin;
  int? _dragEndMin;

  int _snapMinutes(double dy) {
    final raw = (_startHour * 60 + (dy / _hourHeight) * 60).round();
    final snapped = ((raw / 30).round() * 30).clamp(0, 24 * 60);
    return snapped;
  }

  ScheduleDraftSlot _buildDraft(DateTime date, int aMin, int bMin) {
    final startMin = aMin <= bMin ? aMin : bMin;
    var endMin = aMin <= bMin ? bMin : aMin;
    if (endMin - startMin < 30) {
      endMin = (startMin + 60).clamp(30, 24 * 60);
    }
    return ScheduleDraftSlot(
      date: date,
      startTime: TimeOfDay(hour: startMin ~/ 60, minute: startMin % 60),
      endTime: TimeOfDay(
        hour: (endMin ~/ 60).clamp(0, 23),
        minute: endMin >= 24 * 60 ? 59 : endMin % 60,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _verticalScrollController = ScrollController(
      initialScrollOffset: _computeEarliestHour() * _hourHeight,
    );
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    super.dispose();
  }

  int _computeEarliestHour() {
    final visibleDates = _visibleDates();
    final visibleDayIndices = visibleDates.map((d) => d.weekday - 1).toSet();
    final relevant = widget.items
        .where((item) => visibleDayIndices.contains(item.dayIndex))
        .toList();
    final source = relevant.isNotEmpty ? relevant : widget.items;
    if (source.isEmpty) return 8;

    int earliestMinutes = 23 * 60;
    for (final item in source) {
      final range = _parseTimeRange(item.timeRange);
      if (range.start < earliestMinutes) {
        earliestMinutes = range.start.floor();
      }
    }
    return (earliestMinutes ~/ 60).clamp(_startHour, _endHour - 4);
  }

  List<DateTime> _visibleDates() {
    if (widget.customDates != null && widget.customDates!.isNotEmpty) {
      return widget.customDates!;
    }
    return [
      for (int i = 0; i < widget.dayHeaders.length; i++)
        if (widget.focusedDayIndex == null || widget.focusedDayIndex == i)
          widget.activeWeekStart.add(Duration(days: i)),
    ];
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final visibleDates = _visibleDates();
    const totalHours = _endHour - _startHour;
    const gridBodyHeight = totalHours * _hourHeight;

    return Container(
      key: const ValueKey('desktop_schedule_time_grid'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.bgSidebar,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minWidth =
              visibleDates.length <= 2 ? 360.0 : _minTableWidth;
          final tableWidth = constraints.maxWidth < minWidth
              ? minWidth
              : constraints.maxWidth;

          final content = SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                _buildDayHeaders(visibleDates),
                Expanded(
                  child: SingleChildScrollView(
                    key: const ValueKey('desktop_schedule_time_grid_scroll'),
                    controller: _verticalScrollController,
                    child: SizedBox(
                      height: gridBodyHeight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTimeAxis(totalHours),
                          for (int idx = 0; idx < visibleDates.length; idx++)
                            Expanded(
                              child: _buildDayColumn(
                                columnDate: visibleDates[idx],
                                dayIndex: visibleDates[idx].weekday - 1,
                                isToday: _isSameDay(
                                  visibleDates[idx],
                                  widget.todayDate,
                                ),
                                isLastColumn: idx == visibleDates.length - 1,
                                totalHours: totalHours,
                                gridBodyHeight: gridBodyHeight,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );

          if (constraints.maxWidth < minWidth) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: content,
            );
          }

          return content;
        },
      ),
    );
  }

  Widget _buildDayHeaders(List<DateTime> visibleDates) {
    return Container(
      height: _headerHeight,
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            width: _timeColWidth,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'WIB',
                  style: TextStyle(
                    color: AppColors.textSubtle,
                    fontSize: 10,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          for (final date in visibleDates)
            Expanded(
              child: _buildSingleDayHeader(
                date: date,
                isToday: _isSameDay(date, widget.todayDate),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSingleDayHeader({
    required DateTime date,
    required bool isToday,
  }) {
    final dayIndex = date.weekday - 1;

    return Container(
      decoration: BoxDecoration(
        color: isToday
            ? AppColors.primary.withValues(alpha: 0.06)
            : Colors.transparent,
        border: const Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _weekdayShortUpper[dayIndex.clamp(0, 6)],
            style: TextStyle(
              color: isToday ? AppColors.primaryAccent : AppColors.textMuted,
              fontSize: 10.5,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: isToday ? AppColors.primary : Colors.transparent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${date.day}',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontFamily: 'Inter',
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeAxis(int totalHours) {
    return SizedBox(
      width: _timeColWidth,
      child: Column(
        children: [
          for (int h = 0; h < totalHours; h++)
            SizedBox(
              height: _hourHeight,
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: Text(
                    '${(_startHour + h).toString().padLeft(2, '0')}:00',
                    style: const TextStyle(
                      color: AppColors.textSubtle,
                      fontSize: 10.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDayColumn({
    required DateTime columnDate,
    required int dayIndex,
    required bool isToday,
    required bool isLastColumn,
    required int totalHours,
    required double gridBodyHeight,
  }) {
    final dayItems = widget.items.where((i) => i.dayIndex == dayIndex).toList();
    final positionedEvents = _computePositionedEvents(dayItems);

    ScheduleDraftSlot? activePreview;
    if (_dragDate != null &&
        _isSameDay(_dragDate!, columnDate) &&
        _dragStartMin != null &&
        _dragEndMin != null) {
      activePreview = _buildDraft(columnDate, _dragStartMin!, _dragEndMin!);
    } else if (widget.draftSlot != null &&
        _isSameDay(widget.draftSlot!.date, columnDate)) {
      activePreview = widget.draftSlot;
    }

    return Container(
      decoration: BoxDecoration(
        color: isToday
            ? AppColors.primary.withValues(alpha: 0.03)
            : Colors.transparent,
        border: const Border(
          left: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: LayoutBuilder(
        builder: (colContext, colConstraints) {
          final colWidth = colConstraints.maxWidth;
          // Current-time marker at 10:15 on Today column (matches Ongoing slot)
          const nowMinutesFromStart = (10 - _startHour) * 60 + 15;
          const nowTop = (nowMinutesFromStart / 60.0) * _hourHeight;

          return GestureDetector(
            key: ValueKey(
              'desktop_schedule_day_col_${columnDate.year}_${columnDate.month}_${columnDate.day}',
            ),
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: widget.onCreateSlotSelected == null
                ? null
                : (details) {
                    final m = _snapMinutes(details.localPosition.dy);
                    setState(() {
                      _dragDate = columnDate;
                      _dragStartMin = m;
                      _dragEndMin = (m + 60).clamp(30, 24 * 60);
                    });
                  },
            onVerticalDragUpdate: widget.onCreateSlotSelected == null
                ? null
                : (details) {
                    if (_dragStartMin == null) return;
                    final m = _snapMinutes(details.localPosition.dy);
                    if (m != _dragEndMin) {
                      setState(() => _dragEndMin = m);
                    }
                  },
            onVerticalDragEnd: widget.onCreateSlotSelected == null
                ? null
                : (_) {
                    if (_dragDate != null &&
                        _dragStartMin != null &&
                        _dragEndMin != null) {
                      final draft = _buildDraft(
                        _dragDate!,
                        _dragStartMin!,
                        _dragEndMin!,
                      );
                      Rect? globalRect;
                      final ro = colContext.findRenderObject();
                      if (ro is RenderBox && ro.hasSize) {
                        final topY = ((draft.startTime.hour * 60 +
                                    draft.startTime.minute) /
                                60.0) *
                            _hourHeight;
                        final h = (((draft.endTime.hour * 60 +
                                        draft.endTime.minute) -
                                    (draft.startTime.hour * 60 +
                                        draft.startTime.minute)) /
                                60.0 *
                                _hourHeight)
                            .clamp(28.0, gridBodyHeight);
                        final topLeft =
                            ro.localToGlobal(Offset(4, topY));
                        globalRect = topLeft & Size(colWidth - 8, h);
                      }
                      setState(() {
                        _dragDate = null;
                        _dragStartMin = null;
                        _dragEndMin = null;
                      });
                      widget.onCreateSlotSelected?.call(draft, globalRect);
                    }
                  },
            onVerticalDragCancel: () {
              setState(() {
                _dragDate = null;
                _dragStartMin = null;
                _dragEndMin = null;
              });
            },
            child: Stack(
              children: [
                // Hour gridlines
                Column(
                  children: [
                    for (int h = 0; h < totalHours; h++)
                      Container(
                        height: _hourHeight,
                        decoration: BoxDecoration(
                          border: h < totalHours - 1
                              ? const Border(
                                  bottom: BorderSide(
                                    color: AppColors.borderSubtle,
                                    width: 0.6,
                                  ),
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
                // Event blocks
                for (final ev in positionedEvents)
                  Positioned(
                    top: ev.top.clamp(2.0, gridBodyHeight - 28.0),
                    left: 3 + ev.laneIndex * ((colWidth - 6) / ev.laneCount),
                    width: ((colWidth - 6) / ev.laneCount) - 2,
                    height: ev.height.clamp(26.0, gridBodyHeight - ev.top),
                    child: Builder(
                      builder: (cardContext) => _TimeGridEventBlock(
                        item: ev.item,
                        height: ev.height,
                        onTap: () {
                          Rect? globalRect;
                          final ro = cardContext.findRenderObject();
                          if (ro is RenderBox && ro.hasSize) {
                            globalRect =
                                ro.localToGlobal(Offset.zero) & ro.size;
                          }
                          widget.onCardTap?.call(ev.item);
                          widget.onCardTapWithRect?.call(ev.item, globalRect);
                        },
                        onDelete: () => widget.onDeleteCard?.call(ev.item),
                        onToggleAlert: () =>
                            widget.onToggleAlertCard?.call(ev.item),
                      ),
                    ),
                  ),
                // Live drag-to-create preview card
                if (activePreview != null)
                  Positioned(
                    top: ((activePreview.startTime.hour * 60 +
                                activePreview.startTime.minute) /
                            60.0) *
                        _hourHeight,
                    left: 4,
                    right: 4,
                    height: (((activePreview.endTime.hour * 60 +
                                    activePreview.endTime.minute) -
                                (activePreview.startTime.hour * 60 +
                                    activePreview.startTime.minute)) /
                            60.0 *
                            _hourHeight)
                        .clamp(28.0, gridBodyHeight),
                    child: _DragCreatePreviewCard(draft: activePreview),
                  ),
                // Current time line on Today column
                if (isToday && nowTop > 0 && nowTop < gridBodyHeight)
                  Positioned(
                    top: nowTop,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 1.5,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<_PositionedGridEvent> _computePositionedEvents(
    List<ScheduleMatrixItem> dayItems,
  ) {
    final parsed = <({
      ScheduleMatrixItem item,
      double startMinutes,
      double endMinutes,
    })>[];

    for (final item in dayItems) {
      final range = _parseTimeRange(item.timeRange);
      parsed.add((
        item: item,
        startMinutes: range.start,
        endMinutes: range.end,
      ));
    }

    parsed.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    // Group into connected overlap clusters so every event in a cluster
    // shares the same laneCount and never overlaps horizontally.
    final result = <_PositionedGridEvent>[];
    int clusterStartIdx = 0;
    while (clusterStartIdx < parsed.length) {
      double clusterEnd = parsed[clusterStartIdx].endMinutes;
      int clusterEndIdx = clusterStartIdx + 1;
      while (clusterEndIdx < parsed.length &&
          parsed[clusterEndIdx].startMinutes < clusterEnd) {
        if (parsed[clusterEndIdx].endMinutes > clusterEnd) {
          clusterEnd = parsed[clusterEndIdx].endMinutes;
        }
        clusterEndIdx++;
      }

      final lanesEnd = <double>[];
      final laneForIndex = <int, int>{};
      for (int i = clusterStartIdx; i < clusterEndIdx; i++) {
        final ev = parsed[i];
        int assigned = -1;
        for (int l = 0; l < lanesEnd.length; l++) {
          if (lanesEnd[l] <= ev.startMinutes) {
            assigned = l;
            lanesEnd[l] = ev.endMinutes;
            break;
          }
        }
        if (assigned == -1) {
          assigned = lanesEnd.length;
          lanesEnd.add(ev.endMinutes);
        }
        laneForIndex[i] = assigned;
      }

      final clusterLaneCount = lanesEnd.length;
      for (int i = clusterStartIdx; i < clusterEndIdx; i++) {
        final ev = parsed[i];
        final top = ((ev.startMinutes - _startHour * 60) / 60.0) * _hourHeight;
        final durationHours = ((ev.endMinutes - ev.startMinutes) / 60.0)
            .clamp(0.5, (_endHour - _startHour).toDouble());
        final height = durationHours * _hourHeight - 2;

        result.add(
          _PositionedGridEvent(
            item: ev.item,
            top: top + 1,
            height: height,
            laneIndex: laneForIndex[i]!,
            laneCount: clusterLaneCount,
          ),
        );
      }

      clusterStartIdx = clusterEndIdx;
    }

    return result;
  }

  ({double start, double end}) _parseTimeRange(String timeRange) {
    final cleaned = timeRange.replaceAll('WIB', '').trim();
    final parts = cleaned.split('-');
    final start = _parseMinutes(parts.isNotEmpty ? parts[0] : '09:00');
    var end = _parseMinutes(parts.length > 1 ? parts[1] : '10:30');
    if (end <= start) end = start + 60;
    return (
      start: start.clamp(_startHour * 60.0, (_endHour - 0.5) * 60.0),
      end: end.clamp(_startHour * 60.0 + 30, _endHour * 60.0),
    );
  }

  double _parseMinutes(String raw) {
    final pieces = raw.trim().split(':');
    final h = int.tryParse(pieces.first) ?? 9;
    final m = pieces.length > 1 ? (int.tryParse(pieces[1]) ?? 0) : 0;
    return h * 60.0 + m;
  }
}

class _PositionedGridEvent {
  final ScheduleMatrixItem item;
  final double top;
  final double height;
  final int laneIndex;
  final int laneCount;

  const _PositionedGridEvent({
    required this.item,
    required this.top,
    required this.height,
    required this.laneIndex,
    required this.laneCount,
  });
}

class _TimeGridEventBlock extends StatelessWidget {
  final ScheduleMatrixItem item;
  final double height;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onToggleAlert;

  const _TimeGridEventBlock({
    required this.item,
    required this.height,
    required this.onTap,
    required this.onDelete,
    required this.onToggleAlert,
  });

  Color get _accent {
    if (item.isOngoing || item.category == ScheduleMatrixCategory.ongoing) {
      return AppColors.primary;
    }
    return switch (item.category) {
      ScheduleMatrixCategory.kuliah => const Color(0xFF0EA5E9),
      ScheduleMatrixCategory.kelompok => const Color(0xFF7B61FF),
      ScheduleMatrixCategory.studyLab => const Color(0xFF10B981),
      ScheduleMatrixCategory.ongoing => AppColors.primary,
    };
  }

  Color get _bgColor {
    if (item.isOngoing || item.category == ScheduleMatrixCategory.ongoing) {
      return const Color(0xFF512729);
    }
    return switch (item.category) {
      ScheduleMatrixCategory.kuliah => const Color(0xFF1A3A52),
      ScheduleMatrixCategory.kelompok => const Color(0xFF2D2554),
      ScheduleMatrixCategory.studyLab => const Color(0xFF193C38),
      ScheduleMatrixCategory.ongoing => const Color(0xFF512729),
    };
  }

  @override
  Widget build(BuildContext context) {
    final compact = height < 68;

    return Material(
      color: _bgColor,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: _accent),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: compact ? 3 : 5,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          InkWell(
                            key: ValueKey('desktop_schedule_alert_${item.id}'),
                            onTap: onToggleAlert,
                            child: Icon(
                              item.isAlertEnabled
                                  ? Icons.notifications_active_rounded
                                  : Icons.notifications_off_outlined,
                              size: 13,
                              color: item.isAlertEnabled
                                  ? (item.isOngoing
                                      ? const Color(0xFFFF7D65)
                                      : const Color(0xFF8E95A5))
                                  : const Color(0xFF8E95A5),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            key: ValueKey('desktop_schedule_delete_${item.id}'),
                            onTap: onDelete,
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              size: 12,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.timeRange.replaceAll(' WIB', ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _accent.withValues(alpha: 0.95),
                            fontSize: 10,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (height >= 84) ...[
                          const SizedBox(height: 1),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 10,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Google Calendar-inspired 1-month grid view for Desktop Schedule (`Month` view).
class DesktopScheduleMonthGrid extends StatelessWidget {
  final DateTime displayedMonth;
  final DateTime todayDate;
  final DateTime? rangeStartDate;
  final DateTime? rangeEndDate;
  final List<ScheduleMatrixItem> items;
  final ValueChanged<ScheduleMatrixItem>? onCardTap;
  final void Function(ScheduleMatrixItem item, Rect? globalRect)?
      onCardTapWithRect;
  final ValueChanged<DateTime>? onDayTap;

  const DesktopScheduleMonthGrid({
    super.key,
    required this.displayedMonth,
    required this.todayDate,
    this.rangeStartDate,
    this.rangeEndDate,
    required this.items,
    this.onCardTap,
    this.onCardTapWithRect,
    this.onDayTap,
  });

  static const double _minTableWidth = 760.0;
  static const double _headerHeight = 36.0;
  static const double _rowHeight = 122.0;

  static const List<String> _weekdayShortUpper = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
  ];

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Color _dotColor(ScheduleMatrixItem item) {
    if (item.isOngoing || item.category == ScheduleMatrixCategory.ongoing) {
      return AppColors.primary;
    }
    return switch (item.category) {
      ScheduleMatrixCategory.kuliah => const Color(0xFF0EA5E9),
      ScheduleMatrixCategory.kelompok => const Color(0xFF7B61FF),
      ScheduleMatrixCategory.studyLab => const Color(0xFF10B981),
      ScheduleMatrixCategory.ongoing => AppColors.primary,
    };
  }

  List<ScheduleMatrixItem> _itemsForDate(DateTime date) {
    final dayIdx = date.weekday - 1;
    final list = items.where((item) {
      final linked = item.linkedSchedule;
      if (linked != null) {
        return _isSameDay(linked.date, date);
      }
      return item.dayIndex == dayIdx;
    }).toList();
    list.sort((a, b) => a.timeRange.compareTo(b.timeRange));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final DateTime gridStart;
    final int weekRows;
    if (rangeStartDate != null && rangeEndDate != null) {
      final startMon = rangeStartDate!
          .subtract(Duration(days: rangeStartDate!.weekday - 1));
      final endSun =
          rangeEndDate!.add(Duration(days: 7 - rangeEndDate!.weekday));
      final totalDays = endSun.difference(startMon).inDays + 1;
      gridStart = DateTime(startMon.year, startMon.month, startMon.day);
      weekRows = (totalDays / 7).ceil().clamp(2, 4);
    } else {
      final firstOfMonth =
          DateTime(displayedMonth.year, displayedMonth.month, 1);
      final startOffset = firstOfMonth.weekday - 1;
      gridStart = firstOfMonth.subtract(Duration(days: startOffset));
      final lastOfMonth =
          DateTime(displayedMonth.year, displayedMonth.month + 1, 0);
      final totalCells = startOffset + lastOfMonth.day;
      weekRows = (totalCells / 7).ceil().clamp(5, 6);
    }

    return Container(
      key: const ValueKey('desktop_schedule_month_grid'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.bgSidebar,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = constraints.maxWidth < _minTableWidth
              ? _minTableWidth
              : constraints.maxWidth;

          final content = SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                Container(
                  height: _headerHeight,
                  decoration: const BoxDecoration(
                    color: AppColors.bgPrimary,
                    border: Border(
                      bottom:
                          BorderSide(color: AppColors.borderSubtle, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (int col = 0; col < 7; col++)
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: col > 0
                                  ? const Border(
                                      left: BorderSide(
                                        color: AppColors.borderSubtle,
                                        width: 1,
                                      ),
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _weekdayShortUpper[col],
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    key: const ValueKey('desktop_schedule_month_grid_scroll'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int row = 0; row < weekRows; row++)
                          SizedBox(
                            height: _rowHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (int col = 0; col < 7; col++)
                                  Expanded(
                                    child: _buildDayCell(
                                      date: gridStart
                                          .add(Duration(days: row * 7 + col)),
                                      inCurrentMonth: gridStart
                                              .add(Duration(
                                                  days: row * 7 + col))
                                              .month ==
                                          displayedMonth.month,
                                      hasLeftBorder: col > 0,
                                      hasBottomBorder: row < weekRows - 1,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );

          if (constraints.maxWidth < _minTableWidth) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: content,
            );
          }

          return content;
        },
      ),
    );
  }

  Widget _buildDayCell({
    required DateTime date,
    required bool inCurrentMonth,
    required bool hasLeftBorder,
    required bool hasBottomBorder,
  }) {
    final isToday = _isSameDay(date, todayDate);
    final dayItems = _itemsForDate(date);
    final visibleItems = dayItems.take(4).toList();
    final overflowCount = dayItems.length - visibleItems.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      decoration: BoxDecoration(
        color: isToday
            ? AppColors.primary.withValues(alpha: 0.05)
            : (inCurrentMonth
                ? Colors.transparent
                : AppColors.bgPrimary.withValues(alpha: 0.35)),
        border: Border(
          left: hasLeftBorder
              ? const BorderSide(color: AppColors.borderSubtle, width: 1)
              : BorderSide.none,
          bottom: hasBottomBorder
              ? const BorderSide(color: AppColors.borderSubtle, width: 1)
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: InkWell(
              onTap: onDayTap != null ? () => onDayTap!(date) : null,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: isToday ? AppColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    color: isToday
                        ? Colors.white
                        : (inCurrentMonth
                            ? Colors.white
                            : AppColors.textSubtle.withValues(alpha: 0.55)),
                    fontSize: 11,
                    fontFamily: 'Inter',
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          for (final item in visibleItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                child: Builder(
                  builder: (itemContext) => InkWell(
                    onTap: () {
                      Rect? globalRect;
                      final ro = itemContext.findRenderObject();
                      if (ro is RenderBox && ro.hasSize) {
                        globalRect = ro.localToGlobal(Offset.zero) & ro.size;
                      }
                      onCardTap?.call(item);
                      onCardTapWithRect?.call(item, globalRect);
                    },
                    hoverColor: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(5),
                    child: (item.isOngoing && isToday)
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${item.timeRange.split(' ').first} ${item.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _dotColor(item),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '${item.timeRange.split(' ').first} ${item.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: inCurrentMonth
                                          ? AppColors.textMuted
                                          : AppColors.textSubtle,
                                      fontSize: 9.5,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
          if (overflowCount > 0)
            Text(
              '+$overflowCount more',
              style: const TextStyle(
                color: AppColors.textSubtle,
                fontSize: 9.5,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class _DragCreatePreviewCard extends StatelessWidget {
  final ScheduleDraftSlot draft;

  const _DragCreatePreviewCard({required this.draft});

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('desktop_schedule_drag_preview_card'),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 4, color: AppColors.primary),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '(No title)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${_fmt(draft.startTime)} - ${_fmt(draft.endTime)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryAccent,
                      fontSize: 10,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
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
}
