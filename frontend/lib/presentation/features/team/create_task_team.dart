import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/unfocus_on_tap.dart';
import '../../common_widgets/desktop_mobile_form_popup.dart';
import '../../common_widgets/impal_dropdown_field.dart';
import '../profile/models/user_profile_model.dart';
import '../schedule/pop_up_konfirmasi_delete.dart';
import '../smart_system/models/course_rubric_model.dart';
import '../smart_system/models/course_rubric_repository.dart';
import '../task/models/tag_repository.dart';
import '../task/models/task_item_model.dart';
import '../task/widgets/course_grade_weight_chips.dart';
import '../task/widgets/task_tag_picker.dart';
import 'models/team_member_model.dart';
import 'models/team_repository.dart';
import 'models/team_task_model.dart';
import 'models/team_task_repository.dart';
import 'pop_up_pemberitahuan_team.dart';
import 'widgets/assignee_dropdown.dart';
import 'widgets/submission_deadline_picker.dart';
import '../task/widgets/pop_up_overdue_task_dialog.dart';

// Re-exports & Aliases for backward compatibility
export 'models/team_member_model.dart';
export 'models/team_task_model.dart';

typedef EditTaskTeamPage = CreateTaskTeamPage;
typedef CreateTaskKelompok = CreateTaskTeamPage;
typedef EditTaskKelompok = CreateTaskTeamPage;
typedef CreateTaskPage = CreateTaskTeamPage;
typedef EditTaskPage = CreateTaskTeamPage;

/// Unified form screen for Creating and Editing team tasks.
///
/// Features:
/// - Dual-Mode Form: Automatically switches between "Create Task" and "Edit Task"
/// - Multi-Assignee: Supports assigning tasks to multiple team members
/// - PopUp Pemberitahuan: Uses standard IMPAL notification popups on success/warnings
///
/// Adheres strictly to AGENTS.md, ResponsiveContext, and 60 FPS performance standards.
class CreateTaskTeamPage extends StatefulWidget {
  final TeamTaskModel? existingTask;
  final void Function(TeamTaskModel task)? onTaskCreated;
  final void Function(TeamTaskModel updatedTask)? onTaskUpdated;
  final VoidCallback? onBack;
  final String? userName;
  final String userInitials;
  final String teamCode;
  final String teamName;
  final List<TeamMemberModel>? groupMembers;
  final bool canDelete;

  const CreateTaskTeamPage({
    super.key,
    this.existingTask,
    this.onTaskCreated,
    this.onTaskUpdated,
    this.onBack,
    this.userName,
    this.userInitials = 'JS',
    this.teamCode = '7X29',
    this.teamName = 'IMPAL Team',
    this.groupMembers,
    this.canDelete = true,
  });

  @override
  State<CreateTaskTeamPage> createState() => _CreateTaskTeamPageState();
}

class _CreateTaskTeamPageState extends State<CreateTaskTeamPage> {
  late final TextEditingController _taskNameController;
  late final TextEditingController _descriptionController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  late List<TeamMemberModel> _availableMembers;
  late List<TeamMemberModel> _selectedMembers;
  late bool _isAlertEnabled;
  String? _selectedMilestoneId;
  RubricComponentModel? _overrideRubricComponent;
  bool _isAutomaticWeight = true;
  TaskPriorityLevel _selectedPriority = TaskPriorityLevel.medium;
  List<String> _selectedTagLabels = [];
  bool _showAdditionalDetails = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    CourseRubricRepository().init();
    TaskTagRepository().init();
    if (CourseRubricRepository().getLinkedRubricForTeam(
          teamId: widget.teamCode,
          teamName: widget.teamName,
        ) ==
        null) {
      TeamRepository().fetchTeamsFromApi();
    }

    final fallbackName = (widget.userName != null && widget.userName!.trim().isNotEmpty)
        ? widget.userName!
        : (widget.userInitials != 'JS' ? widget.userInitials : 'You');
    final cached = TeamRepository().getCachedMembers(
      widget.teamCode,
      fallbackUserName: fallbackName,
    );
    final initialList = (widget.groupMembers != null && widget.groupMembers!.length >= cached.length)
        ? widget.groupMembers!
        : cached;
    _availableMembers = initialList.isNotEmpty ? initialList : [];

    if (_availableMembers.isEmpty) {
      _availableMembers = [
        TeamMemberModel(
          id: 'member_self',
          name: fallbackName,
          avatarColor: const Color(0xFFF3A683),
        ),
      ];
    }

    TeamRepository()
        .fetchGroupMembers(
      widget.teamCode,
      fallbackUserName: fallbackName,
    )
        .then((fetched) {
      if (mounted && fetched.isNotEmpty) {
        setState(() {
          _availableMembers = fetched;
          if (_selectedMembers.isEmpty ||
              _selectedMembers.every((s) => s.id == 'member_self')) {
            final currentUserMatch = _availableMembers.where((m) =>
                m.name.toLowerCase().contains(fallbackName.toLowerCase())).firstOrNull;
            _selectedMembers = [currentUserMatch ?? _availableMembers.first];
          }
        });
      }
    });

    final task = widget.existingTask;
    _isAlertEnabled = task?.isAlertEnabled ?? true;
    if (task != null) {
      _taskNameController = TextEditingController(text: task.title);
      _descriptionController =
          TextEditingController(text: task.description ?? '');
      final now = DateTime.now();
      _selectedDate = task.deadline ?? DateTime(now.year, now.month, now.day);
      _selectedTime = _parseTimeOfDay(task.timeRange);
      _selectedMembers = _matchMembers(task.assignedTo, assignedMemberId: task.assignedMemberId);
      _selectedTagLabels = task.tags.map((t) => t.label).toList();
      final existingMilestone =
          TeamTaskRepository().getMilestoneForTask(widget.teamCode, task.id);
      _selectedMilestoneId = existingMilestone?.id;
      _selectedPriority = _toPriorityLevel(task.priority);
      _isAutomaticWeight = task.rubricComponentId != null ||
          task.isFuzzyAuto ||
          (task.gradeWeightPercent != null && task.gradeWeightPercent! > 0);
      _showAdditionalDetails = (task.description?.trim().isNotEmpty ?? false) ||
          _selectedTagLabels.isNotEmpty ||
          _selectedMilestoneId != null;
      if (_isAutomaticWeight) {
        final linked = CourseRubricRepository().getLinkedRubricForTeam(
          teamId: widget.teamCode,
          teamName: widget.teamName,
        );
        final match = CourseRubricRepository().resolveComponentForTask(
          linked?.course,
          componentId: task.rubricComponentId,
          componentName: task.rubricComponentName,
          gradeWeightPercent: task.gradeWeightPercent,
          tagLabels: task.tags.map((t) => t.label),
        );
        if (match != null) {
          _overrideRubricComponent = match;
        }
      }
    } else {
      _taskNameController = TextEditingController();
      _descriptionController = TextEditingController();
      _selectedDate = null;
      _selectedTime = null;
      _selectedMembers =
          _availableMembers.isNotEmpty ? [_availableMembers.first] : [];
      _selectedMilestoneId = null;
    }
    if (widget.existingTask != null) {
      _initialFormSnapshot = _currentFormSnapshot();
    }
  }

  String? _initialFormSnapshot;

  String _currentFormSnapshot() {
    final d = _selectedDate;
    final dateStr = d == null ? '' : '${d.year}-${d.month}-${d.day}';
    final tStr = _selectedTime == null
        ? ''
        : '${_selectedTime!.hour}:${_selectedTime!.minute}';
    final sortedTags = List<String>.from(_selectedTagLabels)..sort();
    final members = _selectedMembers
        .map((m) => m.name.trim().toLowerCase())
        .toList()
      ..sort();
    return [
      _taskNameController.text.trim(),
      _descriptionController.text.trim(),
      dateStr,
      tStr,
      _selectedPriority.name,
      _isAutomaticWeight.toString(),
      _overrideRubricComponent?.id ?? '',
      _isAlertEnabled.toString(),
      _selectedMilestoneId ?? '',
      sortedTags.join(','),
      members.join(','),
    ].join('|');
  }

  TaskPriorityLevel _toPriorityLevel(TaskPriority p) {
    switch (p) {
      case TaskPriority.high:
        return TaskPriorityLevel.high;
      case TaskPriority.medium:
        return TaskPriorityLevel.medium;
      case TaskPriority.low:
        return TaskPriorityLevel.low;
    }
  }

  TaskPriority _toTeamPriority(TaskPriorityLevel p) {
    switch (p) {
      case TaskPriorityLevel.high:
        return TaskPriority.high;
      case TaskPriorityLevel.medium:
        return TaskPriority.medium;
      case TaskPriorityLevel.low:
        return TaskPriority.low;
    }
  }

  @override
  void dispose() {
    _taskNameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  static TimeOfDay _parseTimeOfDay(String timeRange) {
    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeRange);
    if (match != null) {
      final h = int.tryParse(match.group(1)!) ?? 23;
      final m = int.tryParse(match.group(2)!) ?? 59;
      return TimeOfDay(hour: h, minute: m);
    }
    return const TimeOfDay(hour: 23, minute: 59);
  }

  List<TeamMemberModel> _matchMembers(String assignedTo, {String? assignedMemberId}) {
    if (assignedMemberId != null && assignedMemberId.isNotEmpty) {
      final cleanId = assignedMemberId.toLowerCase();
      final idMatch = _availableMembers.where((m) =>
          m.id.toLowerCase() == cleanId ||
          cleanId.contains(m.id.toLowerCase()) ||
          m.id.toLowerCase().contains(cleanId)).firstOrNull;
      if (idMatch != null) {
        return [idMatch];
      }
    }
    final names = assignedTo
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toList();

    final matched = <TeamMemberModel>[];
    for (final member in _availableMembers) {
      if (names.contains(member.name.toLowerCase())) {
        matched.add(member);
      }
    }
    return matched.isNotEmpty
        ? matched
        : (_availableMembers.isNotEmpty ? [_availableMembers.first] : []);
  }

  Future<void> _handleSaveTask() async {
    if (_isSubmitting) return;
    if (widget.existingTask != null &&
        _initialFormSnapshot != null &&
        _currentFormSnapshot() == _initialFormSnapshot) {
      Navigator.of(context).pop();
      return;
    }
    final taskName = _taskNameController.text.trim();
    if (taskName.isEmpty) {
      PopUpPemberitahuanTeam.warning(
        context,
        title: 'Task Name Required',
        message: 'Please provide a name for this team task.',
      );
      return;
    }

    if (_selectedMembers.isEmpty) {
      PopUpPemberitahuanTeam.warning(
        context,
        title: 'Assignee Required',
        message: 'Please select at least one person to assign this task.',
      );
      return;
    }

    if (_selectedDate == null || _selectedTime == null) {
      PopUpPemberitahuanTeam.warning(
        context,
        title: 'Incomplete Date & Time',
        message: 'Please select a submission date and time.',
      );
      return;
    }

    final selectedDate = _selectedDate!;
    final selectedTime = _selectedTime!;

    final fullDeadline = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    final isPastDeadline = fullDeadline.isBefore(DateTime.now());
    final timeStr =
        '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')} WIB';

    if (isPastDeadline) {
      final formattedDeadline = '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}, $timeStr';
      final confirmed = await PopUpOverdueTaskDialog.show(
        context,
        formattedDeadline: formattedDeadline,
      );
      if (confirmed != true) {
        return;
      }
    }

    setState(() => _isSubmitting = true);

    // Simulate short network / processing delay
    await Future.delayed(const Duration(milliseconds: 300));

    final assignedNames = _selectedMembers.map((m) => m.name).join(', ');
    final primaryAvatarColor = _selectedMembers.first.avatarColor;
    final assignedColors = _selectedMembers.map((m) => m.avatarColor).toList();
    final primaryMemberId = _selectedMembers.isNotEmpty ? _selectedMembers.first.id : null;

    final daysDiff = selectedDate.difference(DateTime.now()).inDays;
    final dueBadgeStr = isPastDeadline ? 'Overdue' : (daysDiff > 0 ? '${daysDiff}d' : '12h');
    final linkedRubric = CourseRubricRepository().getLinkedRubricForTeam(
      teamId: widget.teamCode,
      teamName: widget.teamName,
    );
    final hasRubricComponents =
        linkedRubric != null && linkedRubric.course.components.isNotEmpty;
    final effectiveAutomatic = hasRubricComponents && _isAutomaticWeight;
    final effectiveComp = effectiveAutomatic ? _overrideRubricComponent : null;
    final resolvedPriority = _toTeamPriority(_selectedPriority);
    final tagModels = TaskTagRepository().toTaskTagModels(
      _selectedTagLabels,
      teamCodeOrId: widget.teamCode,
    );

    if (_isEditing) {
      final updatedTask = widget.existingTask!.copyWith(
        title: taskName,
        priority: resolvedPriority,
        assignedTo: assignedNames,
        assignedMemberId: primaryMemberId,
        assigneeColor: primaryAvatarColor,
        assigneeColors: assignedColors,
        timeRange: timeStr,
        description: _descriptionController.text.trim(),
        deadline: fullDeadline,
        dueBadge: dueBadgeStr,
        isAlertEnabled: _isAlertEnabled,
        isFuzzyAuto: effectiveAutomatic,
        clearRubric: !effectiveAutomatic,
        rubricComponentId: effectiveComp?.id,
        rubricComponentName: effectiveComp?.name,
        gradeWeightPercent: effectiveComp?.weightPercent,
        tags: tagModels,
      );

      TeamTaskRepository().setTaskMilestone(
        teamCode: widget.teamCode,
        taskId: updatedTask.id,
        milestoneId: _selectedMilestoneId,
      );

      if (mounted) {
        setState(() => _isSubmitting = false);
        PopUpPemberitahuanTeam.taskUpdated(context, taskName: taskName);
        widget.onTaskUpdated?.call(updatedTask);
        widget.onTaskCreated?.call(updatedTask);
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(updatedTask);
        }
      }
    } else {
      final newTaskId = 'task_${DateTime.now().millisecondsSinceEpoch}';
      final newTask = TeamTaskModel(
        id: newTaskId,
        title: taskName,
        priority: resolvedPriority,
        assignedTo: assignedNames,
        assignedMemberId: primaryMemberId,
        assigneeColor: primaryAvatarColor,
        assigneeColors: assignedColors,
        timeRange: timeStr,
        description: _descriptionController.text.trim(),
        deadline: fullDeadline,
        dueBadge: dueBadgeStr,
        isAlertEnabled: _isAlertEnabled,
        isFuzzyAuto: effectiveAutomatic,
        rubricComponentId: effectiveComp?.id,
        rubricComponentName: effectiveComp?.name,
        gradeWeightPercent: effectiveComp?.weightPercent,
        tags: tagModels,
      );

      // 1. Add task to repository FIRST so it exists before milestone association.
      TeamTaskRepository().addTask(widget.teamCode, newTask, milestoneId: _selectedMilestoneId);

      // 2. THEN link to milestone (task must already be in repository for setTaskMilestone to work).
      if (_selectedMilestoneId != null) {
        TeamTaskRepository().setTaskMilestone(
          teamCode: widget.teamCode,
          taskId: newTaskId,
          milestoneId: _selectedMilestoneId,
        );
      }

      if (mounted) {
        setState(() => _isSubmitting = false);
        PopUpPemberitahuanTeam.taskCreated(
          context,
          taskName: taskName,
          assignees: assignedNames,
        );
        // 3. Notify parent (addTask is idempotent so double-add is safe).
        widget.onTaskCreated?.call(newTask);
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(newTask);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = context.isMobile;

    final Widget pageBody = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.rSpacing(20),
        context.rSpacing(12),
        context.rSpacing(20),
        context.rSpacing(32),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                  // Top Navigation Bar (Back Button + Avatar Initials)
                  _buildTopHeader(context),
                  SizedBox(height: context.rSpacing(18)),

                  // Header Row with Title & Alert Bell Toggle Button (Direct page layout without card)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          _isEditing ? 'Edit Team Task' : 'Team Task Details',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(18, min: 16, max: 22),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildAlertToggle(context),
                    ],
                  ),
                  SizedBox(height: context.rSpacing(16)),

                  // Task Name Field
                  _buildSectionLabel(context, 'Task Name'),
                  const SizedBox(height: 6),
                  _buildInputField(
                    context,
                    controller: _taskNameController,
                    hintText: 'Enter task title...',
                    minLines: 1,
                    maxLines: 1,
                  ),
                  SizedBox(height: context.rSpacing(14)),

                  // Submission Deadline (Date & Time)
                  SubmissionDeadlinePicker(
                    selectedDate: _selectedDate,
                    selectedTime: _selectedTime,
                    onDateChanged: (d) => setState(() => _selectedDate = d),
                    onTimeChanged: (t) => setState(() => _selectedTime = t),
                  ),
                  SizedBox(height: context.rSpacing(14)),

                  // Assign To Dropdown (Multi-Select)
                  AssigneeDropdown(
                    members: _availableMembers,
                    selectedMembers: _selectedMembers,
                    onMembersChanged: (members) =>
                        setState(() => _selectedMembers = members),
                  ),
                  SizedBox(height: context.rSpacing(14)),

                  // Task Grade Weight (Automatic Rubric Dropdown or Manual Priority Chips)
                  ListenableBuilder(
                    listenable: CourseRubricRepository(),
                    builder: (context, _) {
                      final linked = CourseRubricRepository().getLinkedRubricForTeam(
                        teamId: widget.teamCode,
                        teamName: widget.teamName,
                      );
                      final components = linked?.course.components ?? const <RubricComponentModel>[];
                      final hasRubric = linked != null && components.isNotEmpty;
                      final activeCompId = _overrideRubricComponent?.id;

                      return CourseGradeWeightChips(
                        selectedPriority: _selectedPriority,
                        isAutomatic: _isAutomaticWeight,
                        isCollegeTask: hasRubric,
                        rubricComponents: components,
                        selectedComponentId: activeCompId,
                        onComponentSelected: (comp) => setState(() {
                          _overrideRubricComponent = comp;
                        }),
                        onPriorityChanged: (p) =>
                            setState(() => _selectedPriority = p),
                        onAutomaticChanged: (a) =>
                            setState(() => _isAutomaticWeight = a),
                      );
                    },
                  ),
                  SizedBox(height: context.rSpacing(14)),

                  // Collapsible Additional Details (Milestone, Tags, Description)
                  _buildAdditionalDetailsToggle(context),
                  AnimatedCrossFade(
                    duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    crossFadeState: _showAdditionalDetails
                        ? CrossFadeState.showFirst
                        : CrossFadeState.showSecond,
                    firstChild: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: context.rSpacing(12)),
                        _buildSectionLabel(context, 'Milestone (Optional)'),
                        const SizedBox(height: 6),
                        _buildMilestoneSelector(context),
                        SizedBox(height: context.rSpacing(14)),

                        TaskTagSelectorSection(
                          selectedTags: _selectedTagLabels,
                          teamCodeOrId: widget.teamCode,
                          onTagsChanged: (next) =>
                              setState(() => _selectedTagLabels = next),
                        ),
                        SizedBox(height: context.rSpacing(14)),

                        _buildSectionLabel(context, 'Description'),
                        const SizedBox(height: 6),
                        _buildInputField(
                          context,
                          controller: _descriptionController,
                          hintText: 'Add assignment details or links...',
                          minLines: 2,
                          maxLines: 4,
                        ),
                      ],
                    ),
                    secondChild: const SizedBox(
                      width: double.infinity,
                      height: 0,
                    ),
                  ),
                ],
              ),
            ),
          );

    final footerActions = Row(
      children: [
        if (_isEditing && widget.canDelete) ...[
          _buildDeleteButton(context),
          const SizedBox(width: 10),
        ],
        Expanded(child: _buildSubmitButton(context)),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: UnfocusOnTap(
        child: SafeArea(
          top: true,
          bottom: false,
          child: isMobile
              ? pageBody
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: pageBody,
                  ),
                ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(20),
            context.rSpacing(10),
            context.rSpacing(20),
            context.rSpacing(14),
          ),
          decoration: const BoxDecoration(
            color: AppColors.bgPrimary,
            border: Border(
              top: BorderSide(color: AppColors.borderSubtle, width: 0.8),
            ),
          ),
          child: isMobile
              ? footerActions
              : Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: footerActions,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    final isDesktopPopup = DesktopMobileFormPopupScope.isPopupContext(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Back Button & Page Title
        Expanded(
          child: Row(
            children: [
              if (!isDesktopPopup) ...[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF323846),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: const Color(0xFF3B4150), width: 1.0),
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    onPressed:
                        widget.onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                ),
                SizedBox(width: context.rSpacing(12)),
              ],
              Flexible(
                child: Text(
                  widget.existingTask != null
                      ? 'Edit Team Task'
                      : 'Create Team Task',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(20, min: 18, max: 24),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isDesktopPopup) ...[
          const SizedBox(width: 8),
          DesktopPopupCloseButton(onClose: widget.onBack),
        ],
      ],
    );
  }

  Widget _buildSectionLabel(BuildContext context, String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppColors.textWhite,
        fontSize: context.rFont(13, min: 11, max: 15),
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildAdditionalDetailsToggle(BuildContext context) {
    final disableMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final tagCount = _selectedTagLabels.length;
    final hasDesc = _descriptionController.text.trim().isNotEmpty;
    final hasMilestone = _selectedMilestoneId != null;
    final summaryParts = <String>[
      if (hasMilestone) 'Milestone',
      if (tagCount > 0) '$tagCount tag${tagCount > 1 ? 's' : ''}',
      if (hasDesc) 'Description',
    ];
    final subtitle =
        summaryParts.isEmpty ? 'Optional' : summaryParts.join(' • ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('team_task_additional_details_toggle'),
        onTap: () =>
            setState(() => _showAdditionalDetails = !_showAdditionalDetails),
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: _showAdditionalDetails || summaryParts.isNotEmpty
                      ? AppColors.primaryAccent
                      : AppColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        'Additional Details',
                        style: TextStyle(
                          color: AppColors.textWhite,
                          fontSize: context.rFont(13, min: 11.5, max: 14.5),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: summaryParts.isNotEmpty
                                ? AppColors.primaryAccent
                                : AppColors.textMuted,
                            fontSize: context.rFont(11, min: 10, max: 12),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                            fontFeatures: tagCount > 0
                                ? const [FontFeature.tabularFigures()]
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _showAdditionalDetails ? 0.5 : 0.0,
                  duration: disableMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: _showAdditionalDetails
                        ? AppColors.primaryAccent
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAlertToggle(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() => _isAlertEnabled = !_isAlertEnabled);
          final categoryConfig =
              UserProfileRepository().profile.teamTaskAlerts;
          PopUpPemberitahuanTeam.show(
            context,
            title: _isAlertEnabled ? 'Team Alert Active' : 'Team Alert Muted',
            message: _isAlertEnabled
                ? 'Team task alerts enabled (Following Profile: ${categoryConfig.summary}).'
                : 'Alerts muted for this team task.',
            icon: _isAlertEnabled
                ? Icons.notifications_active_rounded
                : Icons.notifications_off_outlined,
            iconBgColor: _isAlertEnabled
                ? const Color(0xFF10B981)
                : const Color(0xFF475569),
          );
        },
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: _isAlertEnabled
                ? AppColors.primary
                : const Color(0xFF323846),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _isAlertEnabled
                  ? AppColors.primary
                  : AppColors.borderSubtle,
              width: 1,
            ),
            boxShadow: _isAlertEnabled
                ? const [
                    BoxShadow(
                      color: Color(0x40FA6144),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isAlertEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_outlined,
                size: 15,
                color: _isAlertEnabled
                    ? Colors.white
                    : AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                _isAlertEnabled ? 'Alert On' : 'Alert Off',
                style: TextStyle(
                  color: _isAlertEnabled
                      ? Colors.white
                      : AppColors.textMuted,
                  fontSize: context.rFont(12, min: 11, max: 13),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField(
    BuildContext context, {
    required TextEditingController controller,
    required String hintText,
    required int minLines,
    required int maxLines,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.borderSubtle,
          width: 1,
        ),
      ),
      child: TextFormField(
        controller: controller,
        minLines: minLines,
        maxLines: maxLines,
        enableInteractiveSelection: true,
        style: TextStyle(
          color: AppColors.textWhite,
          fontSize: context.rFont(14, min: 13, max: 15),
          fontFamily: 'Inter',
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: AppColors.textMuted,
            fontSize: context.rFont(13, min: 12, max: 14),
            fontFamily: 'Inter',
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(14),
            vertical: context.rSpacing(12),
          ),
        ),
      ),
    );
  }

  Widget _buildSubmitButton(BuildContext context) {
    final buttonLabel = _isEditing ? 'Save Changes' : 'Create Task';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isSubmitting ? null : _handleSaveTask,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40FA6144),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isSubmitting) ...[
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                SizedBox(width: context.rSpacing(10)),
              ],
              Text(
                buttonLabel,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: context.rFont(15, min: 14, max: 16),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMilestoneSelector(BuildContext context) {
    final milestones = TeamTaskRepository().getMilestones(widget.teamCode);

    return ImpalDropdownField<String?>(
      value: _selectedMilestoneId,
      hintText: 'None (No Milestone)',
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text(
            'None (No Milestone)',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 13.5,
              fontFamily: 'Inter',
            ),
          ),
        ),
        for (final m in milestones)
          DropdownMenuItem<String?>(
            value: m.id,
            child: Row(
              children: [
                const Icon(Icons.flag_rounded, size: 14, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  m.effectiveDueBadge,
                  style: const TextStyle(
                    color: Color(0xFF8E95A5),
                    fontSize: 11,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (val) {
        setState(() => _selectedMilestoneId = val);
      },
    );
  }

  Widget _buildDeleteButton(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: () async {
          final confirmed = await PopUpKonfirmasiDelete.show(
            context,
            title: 'Delete Team Task?',
            message:
                'Are you sure you want to delete this team task? This action cannot be undone.',
          );
          if (confirmed == true && context.mounted) {
            PopUpPemberitahuan.taskDeleted(
              context,
              taskName: widget.existingTask!.title,
            );
            Navigator.of(context).pop();
          }
        },
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFFF5E4D), width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Text(
          'Delete',
          style: TextStyle(
            color: Color(0xFFFF5E4D),
            fontSize: 13,
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
