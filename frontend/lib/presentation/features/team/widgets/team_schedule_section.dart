import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_schedule_card.dart';
import '../../../common_widgets/impal_section_header.dart';
import '../../schedule/models/schedule_model.dart';
import '../../schedule/models/schedule_repository.dart';
import '../models/team_repository.dart';
import '../models/team_task_repository.dart';

/// Reusable team schedule section for both Team List and Team Dashboard.
class TeamScheduleSection extends StatelessWidget {
  final bool isDashboard;
  final bool showDashboardCreateButton;
  final String? teamName;
  final String? teamCode;
  final List<ScheduleModel>? meetings;
  final VoidCallback onActionTap;
  final VoidCallback? onAddScheduleTap;
  final void Function(ScheduleModel) onEditSchedule;
  final void Function(ScheduleModel)? onDeleteSchedule;
  final void Function(ScheduleModel)? onToggleAlert;
  final double horizontalPadding;
  final Widget? dashboardTrailing;

  const TeamScheduleSection({
    super.key,
    this.isDashboard = false,
    this.showDashboardCreateButton = false,
    this.teamName,
    this.teamCode,
    this.meetings,
    required this.onActionTap,
    this.onAddScheduleTap,
    required this.onEditSchedule,
    this.onDeleteSchedule,
    this.onToggleAlert,
    this.horizontalPadding = 0.0,
    this.dashboardTrailing,
  });

  String _formatScheduleTime(ScheduleModel schedule) {
    final now = DateTime.now();
    final scheduleDate =
        DateTime(schedule.date.year, schedule.date.month, schedule.date.day);
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final yesterday = today.subtract(const Duration(days: 1));

    String dayPrefix;
    if (scheduleDate == today) {
      dayPrefix = 'Today';
    } else if (scheduleDate == tomorrow) {
      dayPrefix = 'Tomorrow';
    } else if (scheduleDate == yesterday) {
      dayPrefix = 'Yesterday';
    } else {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      dayPrefix = '${schedule.date.day} ${months[schedule.date.month - 1]}';
    }

    final timeStr = schedule.timeEnd.isNotEmpty
        ? '${schedule.timeStart} - ${schedule.timeEnd} ${schedule.timeZone}'
        : '${schedule.timeStart} ${schedule.timeZone}';
    return '$dayPrefix • $timeStr';
  }

  bool _matchesTeam(ScheduleModel s, String curTeam, String curCode, bool isImpalTeam) {
    final type = s.type.trim().toLowerCase();
    if (type == 'lecture') return false;

    if (s.id == 'sch_3' || s.id == 'sch_4') {
      return isImpalTeam;
    }

    if (s.teamName != null && s.teamName!.trim().isNotEmpty) {
      final sTeam = s.teamName!.trim().toLowerCase();
      if (curTeam.isNotEmpty &&
          (sTeam == curTeam || curTeam.contains(sTeam) || sTeam.contains(curTeam))) {
        return true;
      }
      if (curCode.isNotEmpty &&
          (sTeam == curCode || curCode.contains(sTeam) || sTeam.contains(curCode))) {
        return true;
      }
      if (curTeam.isEmpty && curCode.isEmpty) return true;
      return false;
    }

    if (curTeam.isNotEmpty && !isImpalTeam) {
      return false;
    }

    if (type == 'team' ||
        type == 'team meeting' ||
        type == 'meeting' ||
        type == 'rapat' ||
        type == 'group') {
      return true;
    }

    final t = s.title.toLowerCase();
    final n = (s.notes ?? '').toLowerCase();
    final loc = (s.location ?? '').toLowerCase();

    if (t.contains('ujian') ||
        t.contains('uts') ||
        t.contains('uas') ||
        t.contains('kuis')) {
      return false;
    }

    return t.contains('meet') ||
        t.contains('rapat') ||
        t.contains('diskusi') ||
        t.contains('team') ||
        t.contains('tim') ||
        t.contains('kelompok') ||
        t.contains('mentoring') ||
        t.contains('briefing') ||
        t.contains('standup') ||
        t.contains('sync') ||
        t.contains('sprint') ||
        t.contains('evaluasi') ||
        t.contains('koordinasi') ||
        n.contains('meet') ||
        n.contains('rapat') ||
        n.contains('diskusi') ||
        n.contains('kelompok') ||
        n.contains('mentoring') ||
        n.contains('sprint') ||
        loc.contains('group') ||
        loc.contains('tim') ||
        loc.contains('team') ||
        loc.contains('discord') ||
        loc.contains('meet') ||
        loc.contains('zoom');
  }

  @override
  Widget build(BuildContext context) {
    final scheduleRepo = ScheduleRepository();
    final teamTaskRepo = TeamTaskRepository();

    return ListenableBuilder(
      listenable: Listenable.merge([
        scheduleRepo.schedulesNotifier,
        teamTaskRepo,
      ]),
      builder: (context, _) {
        final curTeam = (teamName ?? '').trim().toLowerCase();
        final curCode = (teamCode ?? '').trim().toLowerCase();
        final isImpalTeam = curCode == '7x29' ||
            curTeam.contains('impal') ||
            curTeam == 'kelompok impal' ||
            curTeam == 'proyek impal';

        final allSchedules = scheduleRepo.schedulesNotifier.value;
        final mergedById = <String, ScheduleModel>{};

        if (isDashboard) {
          // Mode Group Dashboard: gabungkan meeting dari grup (TeamTaskRepository + ScheduleRepository)
          final groupMeetings = meetings ??
              (curCode.isNotEmpty
                  ? teamTaskRepo.getMeetings(teamCode!)
                  : (curTeam.isNotEmpty ? teamTaskRepo.getMeetings(teamName!) : const <ScheduleModel>[]));
          for (final m in groupMeetings) {
            if (_matchesTeam(m, curTeam, curCode, isImpalTeam)) {
              mergedById[m.id] = m;
            }
          }
          for (final s in allSchedules) {
            if (_matchesTeam(s, curTeam, curCode, isImpalTeam)) {
              mergedById.putIfAbsent(s.id, () => s);
            }
          }
        } else {
          // Mode Team List: gabungkan jadwal tim dari SEMUA team yang diikuti user
          for (final m in teamTaskRepo.allMeetings) {
            mergedById[m.id] = m;
          }
          final joinedTeams = [
            ...TeamRepository().teams,
            ...TeamRepository().teamsNotifier.value,
          ];
          for (final s in allSchedules) {
            final matchesAnyJoined = joinedTeams.any((t) {
              final tName = t.name.trim().toLowerCase();
              final tCode = (t.inviteCode ?? '').trim().toLowerCase();
              final tImpal = tCode == '7x29' ||
                  tName.contains('impal') ||
                  tName == 'kelompok impal' ||
                  tName == 'proyek impal';
              return _matchesTeam(s, tName, tCode, tImpal);
            });
            if (matchesAnyJoined || _matchesTeam(s, curTeam, curCode, isImpalTeam)) {
              mergedById.putIfAbsent(s.id, () => s);
            }
          }
        }

        final now = DateTime.now();
        final filtered = mergedById.values.where((s) {
          if (isDashboard) {
            // Di dalam Group: hanya Upcoming & Ongoing (Overdue tidak tampil)
            return s.status.trim().toLowerCase() != 'overdue';
          }
          // Di Team List: hanya jadwal hari ini dari setiap tim
          return s.date.year == now.year &&
              s.date.month == now.month &&
              s.date.day == now.day;
        }).toList();

        return _buildWithSchedules(
          context,
          filtered,
          isImpalFallback: isImpalTeam,
        );
      },
    );
  }

  Widget _buildWithSchedules(
    BuildContext context,
    List<ScheduleModel> rawTeamSchedules, {
    bool isImpalFallback = false,
  }) {
    final teamSchedules = List<ScheduleModel>.from(rawTeamSchedules);
    teamSchedules.sort((a, b) {
      int statusWeight(String s) {
        final st = s.toLowerCase();
        if (st == 'ongoing') return 0;
        if (st == 'upcoming') return 1;
        return 2; // Overdue (hanya relevan di Team List hari ini)
      }

      final wA = statusWeight(a.status);
      final wB = statusWeight(b.status);
      if (wA != wB) return wA.compareTo(wB);

      final dtA = a.startDateTime ?? DateTime(2000);
      final dtB = b.startDateTime ?? DateTime(2000);
      return dtA.compareTo(dtB);
    });

    final hasRealTeams = TeamRepository().teams.any(
        (t) => t.id != '1' && t.id != '2' && t.id != '3' && t.id != '4');

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final isFullBleed = horizontalPadding > 0.0;
        final contentWidth =
            (availableWidth - horizontalPadding * 2).clamp(0.0, double.infinity);

        Widget scheduleContent;
        if (teamSchedules.isEmpty) {
          scheduleContent = (isDashboard &&
                  isImpalFallback &&
                  !hasRealTeams &&
                  !ScheduleRepository().isApiSynced)
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: ImpalScheduleCard(
                    schedule: ScheduleRepository.defaultTeamSchedule,
                    isHorizontal: false,
                    isLast: true,
                    enforceStandardHeight: true,
                    width: contentWidth,
                    customTimeText: _formatScheduleTime(
                        ScheduleRepository.defaultTeamSchedule),
                    onEdit: () => onEditSchedule(
                        ScheduleRepository.defaultTeamSchedule),
                    onDelete: onDeleteSchedule != null
                        ? () => onDeleteSchedule!(
                            ScheduleRepository.defaultTeamSchedule)
                        : null,
                    onToggleAlert: onToggleAlert != null
                        ? () => onToggleAlert!(
                            ScheduleRepository.defaultTeamSchedule)
                        : null,
                  ),
                )
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(
                      minHeight: ImpalScheduleCard.standardHorizontalCardHeight,
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          isDashboard
                              ? 'No team schedules yet'
                              : 'No team schedules for today',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (!isDashboard || showDashboardCreateButton) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: onAddScheduleTap ?? onActionTap,
                            child: const Text(
                              '+ Add Team Schedule',
                              style: TextStyle(
                                color: AppColors.primaryLight,
                                fontSize: 12.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
            } else if (teamSchedules.length == 1) {
              scheduleContent = Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: ImpalScheduleCard(
                  schedule: teamSchedules.first,
                  isHorizontal: false,
                  isLast: true,
                  enforceStandardHeight: true,
                  width: contentWidth,
                  customTimeText: _formatScheduleTime(teamSchedules.first),
                  onEdit: () => onEditSchedule(teamSchedules.first),
                  onDelete: onDeleteSchedule != null
                      ? () => onDeleteSchedule!(teamSchedules.first)
                      : null,
                  onToggleAlert: onToggleAlert != null
                      ? () => onToggleAlert!(teamSchedules.first)
                      : null,
                ),
              );
            } else {
              scheduleContent = ImpalHorizontalScheduleList(
                scrollKey: isDashboard
                    ? const ValueKey('team_dashboard_schedules_horizontal_scroll')
                    : const ValueKey('team_schedules_horizontal_scroll'),
                schedules: teamSchedules,
                cardWidth: contentWidth,
                cardSpacing: isFullBleed ? 8.0 : 12.0,
                outerHorizontalPadding: horizontalPadding,
                customTimeFormatter: _formatScheduleTime,
                onEdit: onEditSchedule,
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
                    title: "Team's schedule",
                  trailing: isDashboard
                      ? (dashboardTrailing ??
                          (showDashboardCreateButton
                              ? GestureDetector(
                                  key: const ValueKey(
                                      'dashboard_create_meeting_button'),
                                  onTap: onActionTap,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      '+ Create Meeting',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                )
                              : null))
                      : GestureDetector(
                          key: const ValueKey('team_schedule_see_all'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onActionTap,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                                vertical: 4, horizontal: 2),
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
  }
}
