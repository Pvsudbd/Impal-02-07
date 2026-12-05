import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../common_widgets/impal_schedule_card.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../schedule/models/schedule_model.dart';
import '../../../schedule/models/schedule_repository.dart';
import '../../../smart_system/models/course_rubric_repository.dart';
import '../../../task/models/task_item_model.dart';
import '../../../../../core/widgets/task_card_title.dart';
import '../../../task/widgets/task_tag_picker.dart';
import '../../models/team_member_model.dart';
import '../../models/team_task_model.dart';
import '../../models/team_task_repository.dart';
import '../team_milestone_card.dart';

/// Shared interactive Discord Voice badge.
class DesktopVoiceActiveBadge extends StatelessWidget {
  final int onlineCount;

  const DesktopVoiceActiveBadge({
    super.key,
    this.onlineCount = 3,
  });

  static Future<void> launchVoiceChannel(BuildContext context) async {
    const discordUrl = 'https://discord.com/channels/@me';
    final uri = Uri.parse(discordUrl);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    try {
      await Clipboard.setData(const ClipboardData(text: discordUrl));
    } catch (_) {}
    if (!context.mounted) return;
    PopUpPemberitahuan.show(
      context,
      title: launched ? 'Joining Discord Voice' : 'Voice Channel Link Copied',
      message: launched
          ? 'Opening Discord Group IMPAL voice channel.'
          : 'Discord voice channel link copied to clipboard.',
      icon: Icons.headset_mic_rounded,
      iconBgColor: PopUpPemberitahuan.positiveColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgCard,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: const ValueKey('desktop_workspace_voice_active_badge'),
        onTap: () => launchVoiceChannel(context),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          padding: EdgeInsets.symmetric(horizontal: context.rSpacing(12)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.mic_none_rounded,
                size: context.rIcon(15),
                color: const Color(0xFF4EB089),
              ),
              SizedBox(width: context.rSpacing(8)),
              Text(
                'Voice Active ($onlineCount Online)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: context.rFont(11, min: 10, max: 12),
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

enum _WorkspaceTimeFilter { all, today, next7Days }

/// 3-pane Desktop Dashboard Team workspace matching Home Page & Team List
/// (`#282D37` background, collapsible Left Filter Pane with `Milestones`,
/// Middle Task List reusing `TeamTaskCard`, and collapsible Right Detail
/// Inspector with `ImpalScheduleCard` / `ImpalHorizontalScheduleList`).
class DesktopGroupWorkspaceView extends StatefulWidget {
  final String userName;
  final String teamName;
  final String teamCode;
  final String? inviteCode;
  final String searchQuery;
  final List<Color> memberColors;
  final List<TeamMilestoneModel> milestones;
  final List<TeamTaskModel> allTasks;
  final List<TeamMemberModel>? groupMembers;
  final String? selectedMilestoneId;
  final bool assignedToMeOnly;
  final ScrollController scrollController;
  final ScrollController milestonesScrollController;
  final GlobalKey firstActiveMilestoneKey;
  final ValueChanged<String> onMilestoneSelected;
  final VoidCallback onAddMilestone;
  final ValueChanged<TeamMilestoneModel> onEditMilestone;
  final ValueChanged<TeamMilestoneModel> onDeleteMilestone;
  final ValueChanged<bool> onAssignedToMeChanged;
  final VoidCallback onCreateMeeting;
  final VoidCallback? onCreateTask;
  final ValueChanged<TeamTaskModel> onEditTask;
  final ValueChanged<TeamTaskModel> onToggleTaskCompletion;
  final ValueChanged<ScheduleModel> onEditSchedule;
  final ValueChanged<ScheduleModel> onDeleteSchedule;
  final VoidCallback onMembersTap;
  final VoidCallback? onSettingsTap;
  final bool Function(TeamTaskModel) isAssignedToCurrentUser;
  final List<ScheduleModel>? meetings;
  final bool isCurrentUserLeader;
  final VoidCallback? onBackToTeamList;
  final VoidCallback? onOpenScheduleTap;

  const DesktopGroupWorkspaceView({
    super.key,
    required this.userName,
    required this.teamName,
    required this.teamCode,
    this.inviteCode,
    this.searchQuery = '',
    required this.memberColors,
    required this.milestones,
    required this.allTasks,
    this.groupMembers,
    required this.selectedMilestoneId,
    required this.assignedToMeOnly,
    required this.scrollController,
    required this.milestonesScrollController,
    required this.firstActiveMilestoneKey,
    required this.onMilestoneSelected,
    required this.onAddMilestone,
    required this.onEditMilestone,
    required this.onDeleteMilestone,
    required this.onAssignedToMeChanged,
    required this.onCreateMeeting,
    this.onCreateTask,
    required this.onEditTask,
    required this.onToggleTaskCompletion,
    required this.onEditSchedule,
    required this.onDeleteSchedule,
    required this.onMembersTap,
    this.onSettingsTap,
    required this.isAssignedToCurrentUser,
    this.meetings,
    this.isCurrentUserLeader = false,
    this.onBackToTeamList,
    this.onOpenScheduleTap,
  });

  @override
  State<DesktopGroupWorkspaceView> createState() =>
      _DesktopGroupWorkspaceViewState();
}

class _DesktopGroupWorkspaceViewState extends State<DesktopGroupWorkspaceView> {
  final TextEditingController _searchController = TextEditingController();
  final TeamTaskRepository _teamTaskRepo = TeamTaskRepository();

  bool _isRightPaneCollapsed = false;
  _WorkspaceTimeFilter _timeFilter = _WorkspaceTimeFilter.all;
  bool _showCompletedOnly = false;
  TaskPriority? _selectedPriority;
  String? _selectedTagLabel;
  String? _selectedTaskId;
  final Map<String, TaskTagModel> _customTeamTags = {};

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.searchQuery;
  }

  @override
  void didUpdateWidget(covariant DesktopGroupWorkspaceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery &&
        _searchController.text != widget.searchQuery) {
      _searchController.text = widget.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isDueToday(TeamTaskModel task, DateTime now) {
    final d = task.deadline;
    if (d == null) return task.isUrgent;
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  bool _isDueNext7Days(TeamTaskModel task, DateTime now) {
    final d = task.deadline;
    if (d == null) return false;
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 7));
    return !d.isBefore(start) && d.isBefore(end);
  }

  List<TeamTaskModel> get _filteredTasks {
    final now = DateTime.now();
    var list = widget.allTasks.where((t) {
      if (_showCompletedOnly) return t.isDone;
      return !t.isDone;
    }).toList();

    if (!_showCompletedOnly) {
      if (_timeFilter == _WorkspaceTimeFilter.today) {
        list = list.where((t) => _isDueToday(t, now) || t.isUrgent).toList();
      } else if (_timeFilter == _WorkspaceTimeFilter.next7Days) {
        list = list.where((t) => _isDueNext7Days(t, now)).toList();
      }
    }

    if (widget.assignedToMeOnly) {
      list = list.where(widget.isAssignedToCurrentUser).toList();
    }

    if (widget.selectedMilestoneId != null &&
        widget.selectedMilestoneId!.trim().isNotEmpty) {
      TeamMilestoneModel? selectedMilestone;
      for (final m in widget.milestones) {
        if (m.id == widget.selectedMilestoneId) {
          selectedMilestone = m;
          break;
        }
      }
      if (selectedMilestone != null) {
        list = selectedMilestone.getMemberTasks(list);
      }
    }

    if (_selectedPriority != null) {
      list = list.where((t) => t.priority == _selectedPriority).toList();
    }

    if (_selectedTagLabel != null) {
      final target = _selectedTagLabel!.toLowerCase();
      list = list
          .where(
            (t) => t.tags.any((tag) => tag.label.trim().toLowerCase() == target),
          )
          .toList();
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((t) {
        return t.title.toLowerCase().contains(query) ||
            (t.description ?? '').toLowerCase().contains(query) ||
            t.assignedTo.toLowerCase().contains(query) ||
            t.tags.any((tag) => tag.label.toLowerCase().contains(query));
      }).toList();
    }

    list.sort((a, b) {
      final prio = a.priority.index.compareTo(b.priority.index);
      if (prio != 0) return prio;
      return TeamTaskModel.compareTeamTaskDeadlines(a, b);
    });
    return list;
  }

  TeamTaskModel? _resolveSelectedTask(List<TeamTaskModel> visible) {
    if (_selectedTaskId == null) return null;
    for (final t in visible) {
      if (t.id == _selectedTaskId) return t;
    }
    for (final t in widget.allTasks) {
      if (t.id == _selectedTaskId) return t;
    }
    return null;
  }

  String get _displayInviteCode {
    final explicit = widget.inviteCode?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    return widget.teamCode.trim();
  }

  Future<void> _openAddTagDialog() async {
    final created = await AddCustomTagDialog.show(context);
    if (created != null && mounted) {
      final key = created.label.trim().toLowerCase();
      setState(() {
        if (key.isNotEmpty) {
          _customTeamTags[key] = TaskTagModel(
            label: created.label.trim(),
            backgroundColor: created.backgroundColor,
            textColor: created.textColor,
          );
        }
        _selectedTagLabel = created.label.trim();
      });
    }
  }

  Future<void> _copyTeamCode() async {
    final code = _displayInviteCode;
    if (code.isEmpty) return;
    HapticFeedback.lightImpact();
    try {
      await Clipboard.setData(ClipboardData(text: code));
    } catch (_) {}
    if (!mounted) return;
    PopUpPemberitahuan.codeCopied(context, code: code);
  }

  @override
  Widget build(BuildContext context) {
    final visibleTasks = _filteredTasks;
    final selectedTask = _resolveSelectedTask(visibleTasks);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        color: AppColors.bgPrimary,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showLeftPane = constraints.maxWidth >= 820;
            const leftWidth = 240.0;
            final rightWidth = (constraints.maxWidth * 0.34).clamp(
              320.0,
              430.0,
            );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLeftPane)
                  SizedBox(
                    width: leftWidth,
                    child: _buildLeftFilterPane(),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      _buildMiddleWorkspacePane(visibleTasks, selectedTask),
                      if (_isRightPaneCollapsed)
                        Positioned(
                          right: 0,
                          top: 20,
                          child: _buildRightPaneEdgeHandle(
                            protrudeInwardRightPane: false,
                          ),
                        ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: _isRightPaneCollapsed ? 0.0 : rightWidth,
                  clipBehavior: Clip.hardEdge,
                  decoration: const BoxDecoration(color: AppColors.bgPrimary),
                  child: _isRightPaneCollapsed
                      ? const SizedBox.shrink()
                      : OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: rightWidth,
                          maxWidth: rightWidth,
                          child: Container(
                            width: rightWidth,
                            decoration: const BoxDecoration(
                              color: AppColors.bgPrimary,
                              border: Border(
                                left: BorderSide(color: AppColors.borderSubtle),
                              ),
                            ),
                            child: Stack(
                              children: [
                                _buildRightDetailPane(selectedTask),
                                Positioned(
                                  left: 0,
                                  top: 20,
                                  child: _buildRightPaneEdgeHandle(
                                    protrudeInwardRightPane: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRightPaneEdgeHandle({required bool protrudeInwardRightPane}) {
    final radius = protrudeInwardRightPane
        ? const BorderRadius.only(
            topRight: Radius.circular(6),
            bottomRight: Radius.circular(6),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(6),
            bottomLeft: Radius.circular(6),
          );
    const borderSide = BorderSide(color: AppColors.borderSubtle, width: 1);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            setState(() => _isRightPaneCollapsed = !_isRightPaneCollapsed),
        child: Container(
          width: 14,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.bgPrimary,
            borderRadius: radius,
            border: Border(
              top: borderSide,
              bottom: borderSide,
              right: protrudeInwardRightPane ? borderSide : BorderSide.none,
              left: protrudeInwardRightPane ? BorderSide.none : borderSide,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            _isRightPaneCollapsed
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            size: 13,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildLeftFilterPane() {
    final now = DateTime.now();
    final activeTasks = widget.allTasks.where((t) => !t.isDone).toList();
    final completedCount = widget.allTasks.where((t) => t.isDone).length;
    final todayCount =
        activeTasks.where((t) => _isDueToday(t, now) || t.isUrgent).length;
    final next7Count =
        activeTasks.where((t) => _isDueNext7Days(t, now)).length;
    final assignedToMeCount =
        activeTasks.where(widget.isAssignedToCurrentUser).length;
    final highCount =
        activeTasks.where((t) => t.priority == TaskPriority.high).length;
    final medCount =
        activeTasks.where((t) => t.priority == TaskPriority.medium).length;
    final lowCount =
        activeTasks.where((t) => t.priority == TaskPriority.low).length;

    final tagSet = <String, TaskTagModel>{};
    for (final task in activeTasks) {
      for (final tag in task.tags) {
        final key = tag.label.trim().toLowerCase();
        if (key.isNotEmpty) {
          tagSet.putIfAbsent(key, () => tag);
        }
      }
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgPrimary,
        border: Border(
          right: BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
              children: [
                _FilterNavItem(
                  leadingIcon: Icons.all_inbox_rounded,
                  label: 'All',
                  count: activeTasks.length,
                  isSelected: !_showCompletedOnly &&
                      !widget.assignedToMeOnly &&
                      _timeFilter == _WorkspaceTimeFilter.all,
                  onTap: () {
                    setState(() {
                      _showCompletedOnly = false;
                      _timeFilter = _WorkspaceTimeFilter.all;
                    });
                    if (widget.assignedToMeOnly) {
                      widget.onAssignedToMeChanged(false);
                    }
                  },
                ),
                const SizedBox(height: 2),
                _FilterNavItem(
                  leadingIcon: Icons.today_rounded,
                  label: 'Today',
                  count: todayCount,
                  isSelected: !_showCompletedOnly &&
                      _timeFilter == _WorkspaceTimeFilter.today,
                  onTap: () => setState(() {
                    _showCompletedOnly = false;
                    _timeFilter = _WorkspaceTimeFilter.today;
                  }),
                ),
                const SizedBox(height: 2),
                _FilterNavItem(
                  leadingIcon: Icons.date_range_rounded,
                  label: 'Next 7 Days',
                  count: next7Count,
                  isSelected: !_showCompletedOnly &&
                      _timeFilter == _WorkspaceTimeFilter.next7Days,
                  onTap: () => setState(() {
                    _showCompletedOnly = false;
                    _timeFilter = _WorkspaceTimeFilter.next7Days;
                  }),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Lists',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _FilterNavItem(
                  dotColor: const Color(0xFF5B93FF),
                  label: 'All Tasks',
                  count: activeTasks.length,
                  isSelected: !_showCompletedOnly && !widget.assignedToMeOnly,
                  onTap: () {
                    setState(() {
                      _showCompletedOnly = false;
                      _timeFilter = _WorkspaceTimeFilter.all;
                    });
                    if (widget.assignedToMeOnly) {
                      widget.onAssignedToMeChanged(false);
                    }
                  },
                ),
                const SizedBox(height: 2),
                _FilterNavItem(
                  dotColor: AppColors.primary,
                  label: 'Assigned to Me',
                  count: assignedToMeCount,
                  isSelected: !_showCompletedOnly && widget.assignedToMeOnly,
                  onTap: () {
                    setState(() {
                      _showCompletedOnly = false;
                      _timeFilter = _WorkspaceTimeFilter.all;
                    });
                    if (!widget.assignedToMeOnly) {
                      widget.onAssignedToMeChanged(true);
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Priority',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _FilterNavItem(
                  dotColor: AppColors.primary,
                  label: 'High',
                  count: highCount,
                  isSelected: _selectedPriority == TaskPriority.high,
                  onTap: () => setState(
                    () => _selectedPriority =
                        _selectedPriority == TaskPriority.high
                            ? null
                            : TaskPriority.high,
                  ),
                ),
                const SizedBox(height: 2),
                _FilterNavItem(
                  dotColor: const Color(0xFFFBBF24),
                  label: 'Medium',
                  count: medCount,
                  isSelected: _selectedPriority == TaskPriority.medium,
                  onTap: () => setState(
                    () => _selectedPriority =
                        _selectedPriority == TaskPriority.medium
                            ? null
                            : TaskPriority.medium,
                  ),
                ),
                const SizedBox(height: 2),
                _FilterNavItem(
                  dotColor: const Color(0xFF6EE7B7),
                  label: 'Low',
                  count: lowCount,
                  isSelected: _selectedPriority == TaskPriority.low,
                  onTap: () => setState(
                    () => _selectedPriority =
                        _selectedPriority == TaskPriority.low
                            ? null
                            : TaskPriority.low,
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Milestones',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                if (widget.milestones.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'No milestones yet.',
                      style: TextStyle(
                        color: AppColors.textSubtle,
                        fontSize: 11,
                        fontFamily: 'Inter',
                      ),
                    ),
                  )
                else
                  for (final m in widget.milestones) ...[
                    _FilterNavItem(
                      dotColor: m.isAllCompleted(widget.allTasks)
                          ? const Color(0xFF10B981)
                          : m.isUrgent
                              ? const Color(0xFFFF826E)
                              : const Color(0xFF55E6C1),
                      label: m.title,
                      count: m.getMemberTasks(activeTasks).length,
                      isSelected: widget.selectedMilestoneId == m.id,
                      onTap: () => widget.onMilestoneSelected(m.id),
                    ),
                    const SizedBox(height: 2),
                  ],
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 14),
                Builder(
                  builder: (context) {
                    final teamTags = <String, TaskTagModel>{
                      ...tagSet,
                      ..._customTeamTags,
                    };
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Tags',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              InkWell(
                                key: const ValueKey(
                                  'desktop_team_add_tag_btn',
                                ),
                                onTap: _openAddTagDialog,
                                borderRadius: BorderRadius.circular(6),
                                child: const Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 16,
                                    color: AppColors.primaryAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (teamTags.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'Tap + to create a custom tag filter.',
                              style: TextStyle(
                                color: AppColors.textSubtle,
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: teamTags.values.map((tag) {
                                final isSel =
                                    _selectedTagLabel?.toLowerCase() ==
                                    tag.label.trim().toLowerCase();
                                final accent =
                                    tag.backgroundColor.computeLuminance() <
                                            0.15
                                        ? (tag.textColor.computeLuminance() >=
                                                0.15
                                            ? tag.textColor
                                            : Color.lerp(
                                                tag.backgroundColor,
                                                Colors.white,
                                                0.35,
                                              )!)
                                        : tag.backgroundColor;
                                return InkWell(
                                  onTap: () => setState(
                                    () => _selectedTagLabel =
                                        isSel ? null : tag.label.trim(),
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(
                                        alpha: isSel ? 0.35 : 0.20,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isSel
                                            ? accent
                                            : Colors.transparent,
                                      ),
                                    ),
                                    child: Text(
                                      tag.label,
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 11,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.borderSubtle),
                const SizedBox(height: 10),
                _FilterNavItem(
                  leadingIcon: Icons.check_box_outlined,
                  label: 'Completed',
                  count: completedCount,
                  isSelected: _showCompletedOnly,
                  onTap: () =>
                      setState(() => _showCompletedOnly = !_showCompletedOnly),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiddleWorkspacePane(
    List<TeamTaskModel> tasks,
    TeamTaskModel? selectedTask,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopToolbar(),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            children: [
              Text(
                _showCompletedOnly
                    ? 'Completed (${tasks.length})'
                    : 'Tasks (${tasks.length})',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              if (tasks.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 42,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: const Center(
                    child: Text(
                      'No tasks match the current filter.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                )
              else
                ...tasks.map((task) {
                  final isSelected = selectedTask?.id == task.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _WorkspaceTaskRow(
                      key: ValueKey('workspace_task_${task.id}'),
                      task: task,
                      isSelected: isSelected,
                      deadlineText: task.deadline != null
                          ? TaskItemModel.formatDeadlineDateTime(task.deadline!)
                          : task.timeRange,
                      onSelect: () => setState(() {
                        _selectedTaskId =
                            _selectedTaskId == task.id ? null : task.id;
                      }),
                      onToggleCompletion: () =>
                          widget.onToggleTaskCompletion(task),
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.onBackToTeamList != null) ...[
                  InkWell(
                    onTap: widget.onBackToTeamList,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.teamName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_displayInviteCode.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _copyTeamCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgPrimary,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.primary,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.copy_rounded,
                              color: AppColors.primary,
                              size: 12,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _displayInviteCode,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 11.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 180,
            height: 38,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF475569)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontFamily: 'Inter',
                ),
                decoration: InputDecoration(
                  hintText: 'Search tasks...',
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
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textMuted,
                            size: 15,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 9),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildMembersToolbarButton(),
          if (widget.onSettingsTap != null) ...[
            const SizedBox(width: 8),
            _buildSettingsToolbarButton(),
          ],
          const SizedBox(width: 10),
          SizedBox(
            height: 38,
            child: ElevatedButton.icon(
              onPressed: widget.onCreateTask,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Create Task',
                style: TextStyle(
                  fontSize: 12.5,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersToolbarButton() {
    final members = widget.groupMembers ?? const <TeamMemberModel>[];
    final memberCount =
        members.isNotEmpty ? members.length : widget.memberColors.length;
    final previewMembers = members.take(3).toList();
    final previewColors = widget.memberColors.take(3).toList();
    final avatarCount =
        previewMembers.isNotEmpty ? previewMembers.length : previewColors.length;

    return Tooltip(
      message: 'Team Members & Permissions',
      child: Material(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const ValueKey('desktop_workspace_members_button'),
          onTap: widget.onMembersTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF475569)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (avatarCount > 0) ...[
                  SizedBox(
                    width: 22.0 + (avatarCount - 1) * 14.0,
                    height: 22,
                    child: Stack(
                      children: [
                        for (int i = 0; i < avatarCount; i++)
                          Positioned(
                            left: i * 14.0,
                            top: 0,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: previewMembers.isNotEmpty
                                    ? previewMembers[i].avatarColor
                                    : previewColors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.bgCard,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: previewMembers.isNotEmpty
                                  ? Text(
                                      previewMembers[i].initials,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8.5,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.w700,
                                        height: 1.0,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person_rounded,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                ] else ...[
                  const Icon(
                    Icons.group_outlined,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  '$memberCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsToolbarButton() {
    return Tooltip(
      message: 'Team Settings',
      child: Material(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const ValueKey('desktop_workspace_settings_button'),
          onTap: widget.onSettingsTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF475569)),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.settings_outlined,
              size: 17,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRightDetailPane(TeamTaskModel? selectedTask) {
    final linkedRubric = CourseRubricRepository().getLinkedRubricForTeam(
      teamId: widget.teamCode,
      teamName: widget.teamName,
    );
    final milestone = selectedTask == null
        ? null
        : _teamTaskRepo.getMilestoneForTask(widget.teamCode, selectedTask.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WorkspaceScheduleStrip(
          meetings: widget.meetings,
          onCreateMeeting: widget.onCreateMeeting,
          onSeeAllTap: widget.onOpenScheduleTap ?? () {},
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text(
                    'Milestones',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: widget.onAddMilestone,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(
                        '+ Create Milestone',
                        style: TextStyle(
                          color: AppColors.primaryAccent,
                          fontSize: 11.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (widget.milestones.isEmpty)
                const Text(
                  'No milestones yet.',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontFamily: 'Inter',
                  ),
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: widget.milestones.map((m) {
                    return TeamMilestoneCard(
                      milestone: m,
                      allTasks: widget.allTasks,
                      isSelected: widget.selectedMilestoneId == m.id,
                      onTap: () => widget.onMilestoneSelected(m.id),
                      onEdit: () => widget.onEditMilestone(m),
                      onDelete: () => widget.onDeleteMilestone(m),
                      cardWidth: 142,
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        Expanded(
          child: selectedTask == null
              ? const Center(
                  child: Text(
                    'Select a task to inspect details',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontFamily: 'Inter',
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              selectedTask.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: () => widget.onEditTask(selectedTask),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFE2E8F0),
                              backgroundColor: AppColors.bgCard,
                              side: const BorderSide(color: Color(0xFF475569)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 32),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Edit',
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Text(
                            'Task Details',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          _DetailPriorityPill(priority: selectedTask.priority),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: selectedTask.isUrgent
                                  ? const Color(0xFFFF7D65)
                                  : const Color(0xFF5B93FF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              selectedTask.effectiveDueBadge,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _MetaRow(
                        label: 'Milestone',
                        value: milestone?.title ?? '-',
                      ),
                      const SizedBox(height: 8),
                      _MetaRow(
                        label: 'Grade Weight',
                        value: selectedTask.rubricComponentName != null &&
                                selectedTask.rubricComponentName!.isNotEmpty
                            ? '${selectedTask.rubricComponentName} (${selectedTask.gradeWeightPercent ?? 0}%)'
                            : (linkedRubric != null
                                ? '${linkedRubric.course.courseName} · ${linkedRubric.component.name} (${linkedRubric.component.weightPercent}%)'
                                : '-'),
                        valueColor: AppColors.primaryAccent,
                      ),
                      const SizedBox(height: 8),
                      _MetaRow(
                        label: 'Deadline',
                        value: selectedTask.deadline != null
                            ? TaskItemModel.formatDeadlineDateTime(
                                selectedTask.deadline!,
                              )
                            : selectedTask.timeRange,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Assigned To',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        selectedTask.assignedTo.trim().isNotEmpty
                            ? selectedTask.assignedTo
                            : 'Unassigned',
                        style: const TextStyle(
                          color: Color(0xFFCBD5E1),
                          fontSize: 12.5,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Notes & Instructions',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (selectedTask.description != null &&
                                selectedTask.description!.trim().isNotEmpty)
                            ? selectedTask.description!.trim()
                            : 'No notes provided.',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                          fontFamily: 'Inter',
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _FilterNavItem extends StatelessWidget {
  final String label;
  final int? count;
  final Color? dotColor;
  final IconData? leadingIcon;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterNavItem({
    required this.label,
    this.count,
    this.dotColor,
    this.leadingIcon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.bgCard : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              if (leadingIcon != null)
                Icon(
                  leadingIcon,
                  size: 16,
                  color: isSelected
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                )
              else if (dotColor != null)
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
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
                    color: isSelected ? Colors.white : AppColors.textBody,
                    fontSize: 13,
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (count != null)
                Text(
                  '$count',
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.primaryAccent
                        : AppColors.textMuted,
                    fontSize: 12,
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

class _WorkspaceScheduleStrip extends StatelessWidget {
  final List<ScheduleModel>? meetings;
  final VoidCallback onCreateMeeting;
  final VoidCallback onSeeAllTap;

  const _WorkspaceScheduleStrip({
    this.meetings,
    required this.onCreateMeeting,
    required this.onSeeAllTap,
  });

  void _handleToggleAlert(BuildContext context, ScheduleModel item) {
    final updated = item.copyWith(isAlertEnabled: !item.isAlertEnabled);
    ScheduleRepository().updateSchedule(updated);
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 12),
      child: ValueListenableBuilder<List<ScheduleModel>>(
        valueListenable: ScheduleRepository().schedulesNotifier,
        builder: (context, schedules, _) {
          final now = DateTime.now();
          final source = (meetings != null && meetings!.isNotEmpty)
              ? meetings!
              : schedules;
          final displaySchedules = source.isNotEmpty
              ? source
              : [
                  ScheduleModel(
                    id: 'fallback_workspace_meeting',
                    title: 'Team Sync',
                    type: 'Team Meeting',
                    date: now,
                    timeStart: '19:00',
                    timeEnd: '20:30',
                    location: 'Discord Voice',
                  ),
                ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 20, 10),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Team's Schedule",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: onCreateMeeting,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          '+ Meeting',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onSeeAllTap,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'See all →',
                          style: TextStyle(
                            color: AppColors.primaryAccent,
                            fontSize: 11.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  const outerPadding = 22.0;
                  final contentWidth =
                      (constraints.maxWidth - (outerPadding * 2))
                          .clamp(220.0, 420.0);

                  if (displaySchedules.length == 1) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: outerPadding,
                      ),
                      child: ImpalScheduleCard(
                        schedule: displaySchedules.first,
                        isHorizontal: false,
                        isLast: true,
                        enforceStandardHeight: true,
                        width: contentWidth,
                        onTap: onSeeAllTap,
                        onToggleAlert: () => _handleToggleAlert(
                          context,
                          displaySchedules.first,
                        ),
                      ),
                    );
                  }

                  return ImpalHorizontalScheduleList(
                    schedules: displaySchedules,
                    cardWidth: contentWidth,
                    cardSpacing: 10.0,
                    outerHorizontalPadding: outerPadding,
                    onCardTap: (_) => onSeeAllTap(),
                    onToggleAlert: (item) => _handleToggleAlert(context, item),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MetaRow({
    required this.label,
    required this.value,
    this.valueColor = const Color(0xFFCBD5E1),
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor,
              fontSize: 12.5,
              fontFamily: 'Inter',
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailPriorityPill extends StatelessWidget {
  final TaskPriority priority;

  const _DetailPriorityPill({required this.priority});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (priority) {
      TaskPriority.high => (AppColors.primary, Colors.white),
      TaskPriority.medium => (
        const Color(0xFFFBBF24),
        const Color(0xFF1F2937),
      ),
      TaskPriority.low => (
        const Color(0xFF6EE7B7),
        const Color(0xFF064E3B),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        priority.label,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _WorkspaceTaskRow extends StatelessWidget {
  final TeamTaskModel task;
  final bool isSelected;
  final String deadlineText;
  final VoidCallback onSelect;
  final VoidCallback onToggleCompletion;

  const _WorkspaceTaskRow({
    super.key,
    required this.task,
    required this.isSelected,
    required this.deadlineText,
    required this.onSelect,
    required this.onToggleCompletion,
  });

  ({String label, Color bg, Color text}) get _priorityTokens =>
      switch (task.priority) {
        TaskPriority.high => (
            label: 'High',
            bg: AppColors.primary,
            text: Colors.white,
          ),
        TaskPriority.medium => (
            label: 'Medium',
            bg: const Color(0xFFFBBF24),
            text: const Color(0xFF1F2937),
          ),
        TaskPriority.low => (
            label: 'Low',
            bg: const Color(0xFF6EE7B7),
            text: const Color(0xFF064E3B),
          ),
      };

  Color get _priorityColor => _priorityTokens.bg;

  Widget _buildTagPill(TaskTagModel tag) {
    final accent = tag.backgroundColor.computeLuminance() < 0.15
        ? (tag.textColor.computeLuminance() >= 0.15
            ? tag.textColor
            : Color.lerp(tag.backgroundColor, Colors.white, 0.35)!)
        : tag.backgroundColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontSize: 10.5,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dueBadge = task.effectiveDueBadge;
    final isUrgentDue =
        task.isUrgent || dueBadge.toLowerCase() == 'overdue';
    final dueBg =
        isUrgentDue ? const Color(0xFFFF7D65) : const Color(0xFF5B93FF);
    final visibleTags = task.tags.take(3).toList();
    final extraTagCount = task.tags.length - visibleTags.length;

    return Material(
      color: isSelected ? const Color(0xFF383F4F) : AppColors.bgCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryAccent.withValues(alpha: 0.65)
                  : AppColors.borderSubtle,
              width: 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 3.5,
                height: 36,
                decoration: BoxDecoration(
                  color: _priorityColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: onToggleCompletion,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: task.isDone
                        ? AppColors.statusCompleted
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: task.isDone
                          ? AppColors.statusCompleted
                          : _priorityColor,
                      width: 1.6,
                    ),
                  ),
                  child: task.isDone
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: TaskCardTitle(
                            title: task.title,
                            teamName: '',
                            isTeamTask: false,
                            isCompleted: task.isDone,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _priorityTokens.bg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _priorityTokens.label,
                                style: TextStyle(
                                  color: _priorityTokens.text,
                                  fontSize: 10,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: dueBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                dueBadge,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (deadlineText.trim().isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 13,
                                height: 13,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFF826E),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.access_time_filled_rounded,
                                  size: 8.5,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                deadlineText,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11.5,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        for (final tag in visibleTags) _buildTagPill(tag),
                        if (extraTagCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.borderSubtle.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '+$extraTagCount',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
