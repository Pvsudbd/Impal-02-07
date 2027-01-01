import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_schedule_card.dart';
import '../../../common_widgets/impal_section_header.dart';
import '../../schedule/models/schedule_model.dart';
import '../../schedule/models/schedule_repository.dart';
import '../models/dashboard_models.dart';

/// Today's schedule section on the dashboard with horizontal scroll support.
class HomeScheduleSection extends StatelessWidget {
  final List<ScheduleItem> fallbackSchedules;
  final VoidCallback onSeeAll;
  final void Function(ScheduleModel) onEditSchedule;
  final void Function(ScheduleModel)? onDeleteSchedule;
  final void Function(ScheduleModel)? onToggleAlert;
  final double horizontalPadding;

  const HomeScheduleSection({
    super.key,
    required this.fallbackSchedules,
    required this.onSeeAll,
    required this.onEditSchedule,
    this.onDeleteSchedule,
    this.onToggleAlert,
    this.horizontalPadding = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ScheduleModel>>(
      valueListenable: ScheduleRepository().schedulesNotifier,
      builder: (context, repoSchedules, _) {
        final List<ScheduleModel> rawItems;
        if (repoSchedules.isNotEmpty) {
          final now = DateTime.now();
          rawItems = repoSchedules.where((s) {
            final isToday = s.date.year == now.year &&
                s.date.month == now.month &&
                s.date.day == now.day;
            if (!isToday) return false;
            return s.status.trim().toLowerCase() != 'overdue';
          }).toList();
        } else {
          rawItems = [];
        }

        // Sort items: Ongoing (0) -> Upcoming (1), chronologically by start time
        final sortedItems = List<ScheduleModel>.from(rawItems);
        sortedItems.sort((a, b) {
          int statusWeight(String s) {
            final st = s.trim().toLowerCase();
            if (st == 'ongoing') return 0;
            return 1; // Upcoming
          }

          final wA = statusWeight(a.status);
          final wB = statusWeight(b.status);
          if (wA != wB) return wA.compareTo(wB);

          final dtA = a.startDateTime ?? DateTime(2000);
          final dtB = b.startDateTime ?? DateTime(2000);
          return dtA.compareTo(dtB);
        });

        final shouldUseStaticFallback = sortedItems.isEmpty &&
            repoSchedules.isEmpty &&
            !ScheduleRepository().isApiSynced &&
            fallbackSchedules.isNotEmpty;

        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth;
            final isFullBleed = horizontalPadding > 0.0;
            final contentWidth =
                (availableWidth - horizontalPadding * 2).clamp(0.0, double.infinity);

            Widget scheduleContent;
            if (shouldUseStaticFallback) {
              final isHorizontal = fallbackSchedules.length > 1;
              final effectiveWidth = isFullBleed
                  ? contentWidth
                  : ImpalHorizontalScheduleList.resolveSnapPeekCardWidth(
                      contentWidth,
                      fallbackSchedules.length,
                    );
              final cardSpacing = isFullBleed ? 8.0 : 12.0;
              final cardWidgets = <Widget>[];
              for (int i = 0; i < fallbackSchedules.length; i++) {
                final isLast = i == fallbackSchedules.length - 1;
                cardWidgets.add(_buildStaticScheduleCard(
                  context,
                  fallbackSchedules[i],
                  cardWidth: effectiveWidth,
                  horizontalSpacing: cardSpacing,
                  isHorizontal: isHorizontal,
                  isLast: isLast,
                ));
              }
              scheduleContent = isHorizontal
                  ? ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: SingleChildScrollView(
                        key: const ValueKey('today_schedules_horizontal_scroll'),
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                        ),
                        physics: const BouncingScrollPhysics(),
                        clipBehavior: Clip.none,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: cardWidgets,
                        ),
                      ),
                    )
                  : Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: cardWidgets.first,
                    );
            } else if (sortedItems.isEmpty) {
              scheduleContent = Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'No upcoming schedules for today',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            } else if (sortedItems.length == 1) {
              scheduleContent = Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: ImpalScheduleCard(
                  schedule: sortedItems.first,
                  isHorizontal: false,
                  isLast: true,
                  enforceStandardHeight: true,
                  width: contentWidth,
                  onTap: () => onEditSchedule(sortedItems.first),
                  onEdit: () => onEditSchedule(sortedItems.first),
                  onDelete: onDeleteSchedule != null
                      ? () => onDeleteSchedule!(sortedItems.first)
                      : null,
                  onToggleAlert: onToggleAlert != null
                      ? () => onToggleAlert!(sortedItems.first)
                      : null,
                ),
              );
            } else {
              scheduleContent = ImpalHorizontalScheduleList(
                key: const ValueKey('home_today_schedule_list'),
                scrollKey: const ValueKey('today_schedules_horizontal_scroll'),
                schedules: sortedItems,
                cardWidth: contentWidth,
                cardSpacing: isFullBleed ? 8.0 : 12.0,
                outerHorizontalPadding: horizontalPadding,
                onCardTap: (s) => onEditSchedule(s),
                onEdit: (s) => onEditSchedule(s),
                onDelete: onDeleteSchedule,
                onToggleAlert: onToggleAlert,
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: ImpalSectionHeader(
                    title: "Today's schedule",
                    trailing: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onSeeAll,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                        child: Text(
                          'See all',
                          style: TextStyle(
                            color: AppColors.primaryLight,
                            fontSize: 12,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: context.rSpacing(10)),
                scheduleContent,
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStaticScheduleCard(
    BuildContext context,
    ScheduleItem schedule, {
    double? cardWidth,
    double horizontalSpacing = 12.0,
    bool isHorizontal = false,
    bool isLast = false,
  }) {
    return GestureDetector(
      onTap: onSeeAll,
      child: Container(
        margin: EdgeInsets.only(
          right: isHorizontal ? (isLast ? 0 : horizontalSpacing) : 0,
          bottom: !isHorizontal ? (isLast ? 0 : 10) : 0,
        ),
        width: isHorizontal ? (cardWidth ?? 285) : double.infinity,
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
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
              // Left primary colored accent stripe
              Container(
                width: 5,
                color: AppColors.primaryLight,
              ),
              // Card Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              schedule.courseCode,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (schedule.status.toLowerCase() == 'ongoing')
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Ongoing',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.25,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        schedule.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryAccent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.access_time_filled_rounded,
                              size: 10,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            schedule.time,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w500,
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
      ),
    );
  }
}
