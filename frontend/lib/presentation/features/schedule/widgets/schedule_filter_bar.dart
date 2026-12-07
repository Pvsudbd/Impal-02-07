import 'package:flutter/material.dart';
import '../../task/widgets/task_filter_bar.dart';

/// Segmented filter pill bar for schedules ('All', 'Weekly', 'Past').
/// Shares the exact spring-damped Sliding Thumb physics, rail geometry, and
/// height ([TaskFilterBar.standardHeight]) as [TaskFilterBar].
class ScheduleFilterBar extends StatelessWidget {
  final String selectedFilter;
  final ValueChanged<String> onFilterChanged;
  final List<String> filters;

  const ScheduleFilterBar({
    super.key,
    required this.selectedFilter,
    required this.onFilterChanged,
    this.filters = const ['All', 'Weekly', 'Past'],
  });

  @override
  Widget build(BuildContext context) {
    return TaskFilterBar(
      selectedFilter: selectedFilter,
      onFilterSelected: onFilterChanged,
      filters: filters,
    );
  }
}
