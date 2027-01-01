import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/responsive_context.dart';
import '../../../../../core/widgets/unfocus_on_tap.dart';
import '../../../../common_widgets/form_additional_details_section.dart';
import '../../create_task.dart';
import '../../../../common_widgets/impal_date_picker_dialog.dart';
import '../../../../common_widgets/impal_dropdown_field.dart';
import '../../../../common_widgets/impal_time_picker_dialog.dart';
import '../../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../../profile/models/user_profile_model.dart';
import '../../../schedule/pop_up_konfirmasi_delete.dart';
import '../../../smart_system/models/course_rubric_model.dart';
import '../../../smart_system/models/course_rubric_repository.dart';
import '../../models/tag_repository.dart';
import '../../models/task_repository.dart';
import '../task_tag_picker.dart';

/// Centered Desktop Pop-Up Modal for Creating and Editing Personal / College Tasks.
///
/// Mirrors FigCraft `Modal - Create Task Personal (Pop-Up)` (node `6810`) &
/// `Modal - Edit Task Personal (Pop-Up)` (node `7377`) with mobile wording,
/// Title Case field labels (no ALL-CAPS), top bell Alert toggle, and collapsible
/// manual priority pills when `Automatic` is enabled.
class DesktopPersonalTaskModal extends StatefulWidget {
  final TaskItemModel? task;
  final String userInitials;
  final bool embeddedPanel;
  final void Function(TaskItemModel task)? onTaskCreated;
  final void Function(TaskItemModel updatedTask)? onTaskUpdated;
  final VoidCallback? onTaskDeleted;
  final VoidCallback? onClose;

  const DesktopPersonalTaskModal({
    super.key,
    this.task,
    this.userInitials = 'JS',
    this.embeddedPanel = false,
    this.onTaskCreated,
    this.onTaskUpdated,
    this.onTaskDeleted,
    this.onClose,
  });

  static Future<TaskItemModel?> show(
    BuildContext context, {
    TaskItemModel? task,
    String userInitials = 'JS',
    void Function(TaskItemModel task)? onTaskCreated,
    void Function(TaskItemModel updatedTask)? onTaskUpdated,
    VoidCallback? onTaskDeleted,
  }) {
    return showDialog<TaskItemModel>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (dialogContext) => DesktopPersonalTaskModal(
        task: task,
        userInitials: userInitials,
        onTaskCreated: onTaskCreated,
        onTaskUpdated: onTaskUpdated,
        onTaskDeleted: onTaskDeleted,
      ),
    );
  }

  @override
  State<DesktopPersonalTaskModal> createState() =>
      _DesktopPersonalTaskModalState();
}

class _DesktopPersonalTaskModalState extends State<DesktopPersonalTaskModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  late bool _isCollegeTask;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  late TaskPriorityLevel _selectedPriority;
  late bool _isAutomaticWeight;
  late bool _isAlertEnabled;
  String? _selectedCourseId;
  String _selectedCourseLabel = '';
  String? _selectedComponentId;
  int? _customWeightPercent;
  List<String> _selectedTagLabels = [];
  final CourseRubricRepository _rubricRepo = CourseRubricRepository();
  bool _showAdditionalDetails = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _rubricRepo.init();
    TaskTagRepository().init();
    _rubricRepo.addListener(_onRubricsChanged);
    final existing = widget.task;
    if (existing != null) {
      _isCollegeTask = existing.isCollegeTask;
      _titleController = TextEditingController(text: existing.title);
      _notesController = TextEditingController(text: existing.notes);
      _selectedDate = existing.deadlineDate;
      _selectedTime = _parseTimeOfDay(existing.formattedDeadline);
      _selectedPriority = existing.priority;
      _isAutomaticWeight = existing.isAutomaticWeight;
      _isAlertEnabled = existing.isAlertEnabled;
      final courseLower = existing.course.trim().toLowerCase();
      final shortCourseLower =
          (courseLower.length > 20 ? courseLower.substring(0, 20) : courseLower)
              .trim();
      _selectedTagLabels = existing.tags
          .where((t) {
            final lower = t.label.trim().toLowerCase();
            return lower != 'task' &&
                lower != 'college' &&
                !t.label.contains('%') &&
                (courseLower.isEmpty ||
                    (lower != courseLower && lower != shortCourseLower));
          })
          .map((t) => t.label)
          .toList();
      final matched = _rubricRepo.getCourseById(existing.rubricCourseId) ??
          _rubricRepo.findCourseByTextOrId(existing.course);
      final resolvedCourse = matched;
      _selectedCourseId = resolvedCourse?.id;
      _selectedCourseLabel =
          resolvedCourse?.displayLabel ?? existing.course.trim();
      final resolvedComp = _rubricRepo.resolveComponentForTask(
        resolvedCourse,
        componentId: existing.rubricComponentId,
        componentName: existing.rubricComponentName,
        gradeWeightPercent: existing.gradeWeightPercent,
        tagLabels: existing.tags.map((t) => t.label),
      );
      _selectedComponentId = resolvedComp?.id;
      if (_selectedComponentId == null &&
          existing.gradeWeightPercent != null) {
        _customWeightPercent = existing.gradeWeightPercent;
      }
    } else {
      _isCollegeTask = true;
      _titleController = TextEditingController();
      _selectedCourseId = null;
      _selectedCourseLabel = '';
      _selectedComponentId = null;
      _notesController = TextEditingController();
      _selectedDate = null;
      _selectedTime = null;
      _selectedPriority = TaskPriorityLevel.high;
      _isAutomaticWeight = true;
      _isAlertEnabled = true;
    }
    _showAdditionalDetails =
        _notesController.text.trim().isNotEmpty || _selectedTagLabels.isNotEmpty;
    _titleController.addListener(_onTitleChanged);
  }

  void _onRubricsChanged() {
    if (!mounted) return;
    setState(() {
      if (_selectedCourseId == null && _rubricRepo.courses.isNotEmpty) {
        final existing = widget.task;
        final resolved = existing != null
            ? (_rubricRepo.getCourseById(existing.rubricCourseId) ??
                _rubricRepo.findCourseByTextOrId(_selectedCourseLabel))
            : null;
        if (resolved != null) {
          _selectedCourseId = resolved.id;
          _selectedCourseLabel = resolved.displayLabel;
          if (existing != null && _selectedComponentId == null) {
            _selectedComponentId = _rubricRepo
                .resolveComponentForTask(
                  resolved,
                  componentId: existing.rubricComponentId,
                  componentName: existing.rubricComponentName,
                  gradeWeightPercent: existing.gradeWeightPercent,
                  tagLabels: existing.tags.map((t) => t.label),
                )
                ?.id;
          }
        }
      }
    });
  }

  CourseRubricModel? get _activeRubricCourse =>
      _rubricRepo.getCourseById(_selectedCourseId) ??
      _rubricRepo.findCourseByTextOrId(_selectedCourseLabel);

  void _onTitleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _rubricRepo.removeListener(_onRubricsChanged);
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static TimeOfDay _parseTimeOfDay(String timeStr) {
    final match = RegExp(r'(\d{1,2}):\s*(\d{2})').firstMatch(timeStr);
    if (match != null) {
      final h = int.tryParse(match.group(1)!) ?? 23;
      final m = int.tryParse(match.group(2)!) ?? 59;
      return TimeOfDay(hour: h, minute: m);
    }
    return const TimeOfDay(hour: 23, minute: 59);
  }

  String _formatDeadline(DateTime date, TimeOfDay time) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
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
    final dayName = days[date.weekday - 1];
    final monthName = months[date.month - 1];
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$dayName ${date.day} $monthName ${date.year}, $h: $m WIB';
  }

  void _close([TaskItemModel? result]) {
    if (widget.embeddedPanel || (widget.onClose != null && result == null)) {
      widget.onClose?.call();
    } else {
      Navigator.of(context).pop(result);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showImpalDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      title: 'Select Submission Date',
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showImpalTimePicker(
      context: context,
      initialTime: _selectedTime ?? const TimeOfDay(hour: 23, minute: 59),
      title: 'Select Submission Time',
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  void _toggleAlert() {
    setState(() => _isAlertEnabled = !_isAlertEnabled);
    final categoryConfig = UserProfileRepository().profile.taskDeadlineAlerts;
    PopUpPemberitahuan.show(
      context,
      title: _isAlertEnabled ? 'Alert Active' : 'Alert Muted',
      message: _isAlertEnabled
          ? 'Task deadline alerts enabled (Following Profile: ${categoryConfig.summary}).'
          : 'Alerts muted for this task.',
      icon: _isAlertEnabled
          ? Icons.notifications_active_rounded
          : Icons.notifications_off_outlined,
      iconBgColor: _isAlertEnabled
          ? PopUpPemberitahuan.positiveColor
          : PopUpPemberitahuan.neutralColor,
    );
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null || _selectedTime == null) {
      PopUpPemberitahuan.warning(
        context,
        title: 'Incomplete Date & Time',
        message: 'Please select a submission date and time.',
      );
      return;
    }

    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    final selectedDate = _selectedDate!;
    final selectedTime = _selectedTime!;
    final activeCourse = _activeRubricCourse;
    final title = _titleController.text.trim();
    final course = _isCollegeTask
        ? (activeCourse?.displayLabel ?? _selectedCourseLabel.trim())
        : '';
    final notes = _notesController.text.trim();
    final fullDeadline = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    final formattedDeadline = _formatDeadline(selectedDate, selectedTime);

    final selectedComp = _rubricRepo.findComponent(
      activeCourse?.id,
      _selectedComponentId,
    );
    final canUseAutomatic = _isCollegeTask &&
        (_activeRubricCourse != null || _selectedCourseLabel.trim().isNotEmpty);
    final effectiveAutomatic = canUseAutomatic && _isAutomaticWeight;
    final resolvedWeight = effectiveAutomatic
        ? (_customWeightPercent ?? selectedComp?.weightPercent)
        : null;
    final customTags = TaskTagRepository().toTaskTagModels(_selectedTagLabels);
    final resolvedCourse = _isCollegeTask ? course : '';
    final mergedTags = <TaskTagModel>[
      if (_isCollegeTask && resolvedCourse.isNotEmpty)
        TaskTagModel(
          label: resolvedCourse.length > 20
              ? resolvedCourse.substring(0, 20)
              : resolvedCourse,
          backgroundColor: const Color(0xFF786FA6),
          textColor: Colors.white,
        )
      else if (_isCollegeTask)
        const TaskTagModel(
          label: 'College',
          backgroundColor: Color(0xFF786FA6),
          textColor: Colors.white,
        ),
      if (effectiveAutomatic && _isCollegeTask && selectedComp != null)
        TaskTagModel(
          label:
              '${selectedComp.name} (${resolvedWeight ?? selectedComp.weightPercent}%)',
          backgroundColor: const Color(0xFF5B93FF),
          textColor: Colors.white,
        ),
      ...customTags,
    ];

    try {
      final computedDue = TaskItemModel.computeDueBadge(fullDeadline);
      if (_isEditing) {
        final updated = widget.task!.copyWith(
          title: title,
          course: _isCollegeTask ? course : '',
          notes: notes,
          deadlineDate: fullDeadline,
          formattedDeadline: formattedDeadline,
          priority: _selectedPriority,
          durationBadge: computedDue.label,
          durationBadgeColor: computedDue.bgColor,
          isAutomaticWeight: effectiveAutomatic,
          isCollegeTask: _isCollegeTask,
          isAlertEnabled: _isAlertEnabled,
          rubricCourseId: _isCollegeTask ? activeCourse?.id : null,
          rubricComponentId:
              _isCollegeTask && _customWeightPercent == null ? selectedComp?.id : null,
          rubricComponentName: _isCollegeTask && _customWeightPercent == null
              ? selectedComp?.name
              : null,
          gradeWeightPercent: resolvedWeight,
          tags: mergedTags,
        );

        await TaskRepository().updateTaskApi(updated);
        widget.onTaskUpdated?.call(updated);
        if (mounted) {
          PopUpPemberitahuan.taskUpdated(context, taskName: title);
          _close(updated);
        }
        return;
      }

      final newTask = TaskItemModel(
        id: '',
        title: title,
        course: _isCollegeTask ? course : '',
        notes: notes,
        deadlineDate: fullDeadline,
        formattedDeadline: formattedDeadline,
        priority: _selectedPriority,
        durationBadge: computedDue.label,
        durationBadgeColor: computedDue.bgColor,
        durationTextColor: computedDue.textColor,
        isAutomaticWeight: effectiveAutomatic,
        isCollegeTask: _isCollegeTask,
        isAlertEnabled: _isAlertEnabled,
        rubricCourseId: _isCollegeTask ? activeCourse?.id : null,
        rubricComponentId:
            _isCollegeTask && _customWeightPercent == null ? selectedComp?.id : null,
        rubricComponentName: _isCollegeTask && _customWeightPercent == null
            ? selectedComp?.name
            : null,
        gradeWeightPercent: resolvedWeight,
        subtitle: 'Personal & Team task',
        tags: mergedTags,
        groupMembers: const ['Personal Task • Jarvis'],
        dateCreated: 'Today',
        centroidDefuzzification: 'z* = 32.4',
        centroidScale: 'scale(0-100)',
      );

      final created = await TaskRepository().createTaskApi(newTask);
      final finalTask = created ?? newTask;
      widget.onTaskCreated?.call(finalTask);
      if (mounted) {
        PopUpPemberitahuan.taskCreated(context, taskName: title);
        _close(finalTask);
      }
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceAll('Exception:', '').trim();
        PopUpPemberitahuan.warning(
          context,
          title: 'Failed to Save Task',
          message: errText.isNotEmpty
              ? errText
              : 'Could not connect to database. Make sure backend server is running.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleDelete() async {
    final target = widget.task;
    if (target == null) return;
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Personal Task?',
      message:
          'Are you sure you want to delete this personal task? This action cannot be undone.',
    );
    if (confirmed == true && mounted) {
      try {
        await TaskRepository().deleteTaskApi(target.id);
        widget.onTaskDeleted?.call();
        if (mounted) {
          PopUpPemberitahuan.taskDeleted(context, taskName: target.title);
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          PopUpPemberitahuan.warning(
            context,
            title: 'Failed to Delete',
            message: e.toString().replaceAll('Exception:', '').trim(),
          );
        }
      }
    }
  }

  Color get _controlSurfaceColor => AppColors.bgCard;

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final duration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final size = MediaQuery.sizeOf(context);
    final maxHeight = size.height * 0.88;
    final fixedDialogHeight = 620.0.clamp(440.0, maxHeight);

    final formShellColumn = Column(
      mainAxisSize: MainAxisSize.max,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            widget.embeddedPanel ? 20 : 22,
            24,
            widget.embeddedPanel ? 16 : 6,
          ),
          child: _buildHeaderRow(context),
        ),
        if (widget.embeddedPanel)
          const Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),
        Expanded(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCategorySelector(context, duration),
                  SizedBox(height: context.rSpacing(14)),
                  _buildTaskTitleField(context),
                  SizedBox(height: context.rSpacing(14)),
                  _buildCourseSection(context, duration),
                  _buildDeadlineSection(context),
                  SizedBox(height: context.rSpacing(14)),
                  _buildTaskGradeWeightSection(context, duration),
                  SizedBox(height: context.rSpacing(14)),
                  FormAdditionalDetailsSection(
                    toggleKey: const ValueKey(
                      'desktop_task_additional_details_toggle',
                    ),
                    isExpanded: _showAdditionalDetails,
                    onToggle: () => setState(
                      () => _showAdditionalDetails = !_showAdditionalDetails,
                    ),
                    summaryParts: [
                      if (_selectedTagLabels.isNotEmpty)
                        '${_selectedTagLabels.length} tag${_selectedTagLabels.length > 1 ? 's' : ''}',
                      if (_notesController.text.trim().isNotEmpty) 'Notes',
                    ],
                    titleFontSize: context.rFont(13, min: 11.5, max: 14.5),
                    subtitleFontSize: context.rFont(11, min: 10, max: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: context.rSpacing(12)),
                        TaskTagSelectorSection(
                          selectedTags: _selectedTagLabels,
                          darkSurface: false,
                          onTagsChanged: (next) =>
                              setState(() => _selectedTagLabels = next),
                        ),
                        SizedBox(height: context.rSpacing(14)),
                        _buildNotesField(context),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.embeddedPanel)
          const Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),
        Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            widget.embeddedPanel ? 16 : 8,
            24,
            22,
          ),
          child: _buildFooterActions(context),
        ),
      ],
    );

    if (widget.embeddedPanel) {
      return UnfocusOnTap(
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.bgPrimary,
            border: Border(
              left: BorderSide(color: AppColors.borderSubtle, width: 1),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: formShellColumn,
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: UnfocusOnTap(
        child: SizedBox(
          width: 500,
          height: fixedDialogHeight,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bgPrimary,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.borderSubtle, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 36,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: formShellColumn,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            _isEditing ? 'Edit Task' : 'Create Task',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: context.rFont(20, min: 18, max: 22),
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        _buildTopBellAlertToggle(context),
        const SizedBox(width: 10),
        Material(
          color: _controlSurfaceColor,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: const ValueKey('desktop_task_modal_close_btn'),
            onTap: () => _close(),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSubtle, width: 1),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.close_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBellAlertToggle(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('desktop_task_modal_alert_toggle'),
        onTap: _toggleAlert,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _isAlertEnabled ? AppColors.primary : _controlSurfaceColor,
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
                color: _isAlertEnabled ? Colors.white : AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                _isAlertEnabled ? 'Alert On' : 'Alert Off',
                style: TextStyle(
                  color: _isAlertEnabled ? Colors.white : AppColors.textMuted,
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

  Widget _buildCategorySelector(BuildContext context, Duration duration) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildLabel(context, 'Task Category'),
        const SizedBox(height: 6),
        Container(
          height: 42,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _controlSurfaceColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildCategoryTab(
                  context,
                  tabKey: const ValueKey('desktop_task_category_college'),
                  label: 'College',
                  icon: Icons.school_rounded,
                  isSelected: _isCollegeTask,
                  duration: duration,
                  onTap: () => setState(() => _isCollegeTask = true),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildCategoryTab(
                  context,
                  tabKey: const ValueKey('desktop_task_category_personal'),
                  label: 'Personal',
                  icon: Icons.person_rounded,
                  isSelected: !_isCollegeTask,
                  duration: duration,
                  onTap: () => setState(() => _isCollegeTask = false),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryTab(
    BuildContext context, {
    required Key tabKey,
    required String label,
    required IconData icon,
    required bool isSelected,
    required Duration duration,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: tabKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeInOut,
          height: 34,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? Colors.white : AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textMuted,
                    fontSize: context.rFont(12, min: 11, max: 13),
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskTitleField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: _buildLabel(context, 'Task Title')),
            const SizedBox(width: 8),
            Text(
              '${_titleController.text.length}/80',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _buildTextField(
          fieldKey: const ValueKey('desktop_task_title_input'),
          controller: _titleController,
          hintText: 'Enter task title...',
          maxLength: 80,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter task title';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildCourseSection(BuildContext context, Duration duration) {
    final activeCourse = _activeRubricCourse;
    final hasLegacyCourse =
        activeCourse == null && _selectedCourseLabel.trim().isNotEmpty;
    final dropdownValue =
        activeCourse?.id ?? (hasLegacyCourse ? '__legacy__' : null);
    final courseItems = <DropdownMenuItem<String>>[
      if (hasLegacyCourse)
        DropdownMenuItem<String>(
          value: '__legacy__',
          child: Text(
            _selectedCourseLabel.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      for (final courseItem in _rubricRepo.courses)
        DropdownMenuItem<String>(
          value: courseItem.id,
          child: Text(
            courseItem.courseCode.isNotEmpty
                ? '${courseItem.courseCode} • ${courseItem.courseName}'
                : courseItem.courseName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      if (_selectedCourseId != null || hasLegacyCourse)
        const DropdownMenuItem<String>(
          value: '',
          child: Text(
            'Select Course (None)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    return AnimatedCrossFade(
      duration: duration,
      crossFadeState: _isCollegeTask
          ? CrossFadeState.showFirst
          : CrossFadeState.showSecond,
      firstChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildLabel(context, 'Course'),
          const SizedBox(height: 6),
          if (courseItems.isNotEmpty)
            ImpalDropdownField<String>(
              key: const ValueKey('desktop_task_course_dropdown'),
              value: dropdownValue,
              hintText: 'Select Course (None)',
              headerColor: _controlSurfaceColor,
              items: courseItems,
              onChanged: (selectedId) {
                if (selectedId == '__legacy__') return;
                if (selectedId == null || selectedId.isEmpty) {
                  setState(() {
                    _selectedCourseId = null;
                    _selectedCourseLabel = '';
                    _customWeightPercent = null;
                    _selectedComponentId = null;
                  });
                  return;
                }
                final matched = _rubricRepo.getCourseById(selectedId);
                if (matched == null) return;
                setState(() {
                  _selectedCourseId = matched.id;
                  _selectedCourseLabel = matched.displayLabel;
                  _customWeightPercent = null;
                  _selectedComponentId = null;
                });
              },
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: _controlSurfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Text(
                'No courses available yet. Add a course in Smart Priority.',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: context.rFont(12, min: 11, max: 13.5),
                  fontFamily: 'Inter',
                ),
              ),
            ),
          SizedBox(height: context.rSpacing(14)),
        ],
      ),
      secondChild: const SizedBox(width: double.infinity, height: 0),
    );
  }

  Widget _buildDeadlineSection(BuildContext context) {
    final dateText = _selectedDate != null
        ? DateFormat('EEE dd MMM yyyy').format(_selectedDate!)
        : 'Select date...';
    final timeText = _selectedTime != null
        ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')} WIB'
        : 'Select time...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildLabel(context, 'Submission Deadline'),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _buildPickerTile(
                context,
                tileKey: const ValueKey('desktop_task_date_picker'),
                icon: Icons.calendar_today_outlined,
                label: dateText,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPickerTile(
                context,
                tileKey: const ValueKey('desktop_task_time_picker'),
                icon: Icons.access_time_rounded,
                label: timeText,
                onTap: _pickTime,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPickerTile(
    BuildContext context, {
    required Key tileKey,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _controlSurfaceColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 14, color: AppColors.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(12, min: 11, max: 13),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Text(
                '▾',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskGradeWeightSection(BuildContext context, Duration duration) {
    final canUseAutomatic = _isCollegeTask &&
        (_activeRubricCourse != null || _selectedCourseLabel.trim().isNotEmpty);
    final effectiveAutomatic = canUseAutomatic && _isAutomaticWeight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: _buildLabel(context, 'Task Grade Weight')),
            const SizedBox(width: 8),
            InkWell(
              key: const ValueKey('desktop_task_automatic_toggle'),
              onTap: canUseAutomatic
                  ? () =>
                      setState(() => _isAutomaticWeight = !_isAutomaticWeight)
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeInOut,
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: !canUseAutomatic
                            ? _controlSurfaceColor.withValues(alpha: 0.45)
                            : (effectiveAutomatic
                                ? AppColors.primary
                                : _controlSurfaceColor),
                        borderRadius: BorderRadius.circular(5),
                        border: effectiveAutomatic
                            ? null
                            : Border.all(
                                color: !canUseAutomatic
                                    ? AppColors.borderSubtle
                                        .withValues(alpha: 0.45)
                                    : AppColors.borderSubtle,
                                width: 1.4,
                              ),
                      ),
                      child: effectiveAutomatic
                          ? const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Automatic',
                      style: TextStyle(
                        color: !canUseAutomatic
                            ? AppColors.textMuted.withValues(alpha: 0.45)
                            : (effectiveAutomatic
                                ? Colors.white
                                : AppColors.textMuted),
                        fontSize: context.rFont(12, min: 11, max: 13),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        AnimatedCrossFade(
          duration: duration,
          crossFadeState: effectiveAutomatic
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: _isCollegeTask
              ? Builder(
                  builder: (context) {
                    final components =
                        _activeRubricCourse?.components ?? const [];
                    if (components.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          height: 48,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: _controlSurfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            'No rubric components for this course yet.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: context.rFont(12, min: 11, max: 13.5),
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        height: 48,
                        child: ImpalDropdownField<String>(
                          key: const ValueKey('desktop_task_grade_weight_rubric'),
                          value:
                              components.any((c) => c.id == _selectedComponentId)
                                  ? _selectedComponentId
                                  : null,
                          hintText: 'Select assessment component',
                          headerColor: _controlSurfaceColor,
                          items: components
                              .map(
                                (comp) => DropdownMenuItem<String>(
                                  value: comp.id,
                                  child: Text(
                                    '${comp.name} (${comp.weightPercent}%)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            final matched = components
                                .where((c) => c.id == val)
                                .firstOrNull;
                            if (matched != null) {
                              setState(() {
                                _selectedComponentId = matched.id;
                                _customWeightPercent = null;
                              });
                            }
                          },
                        ),
                      ),
                    );
                  },
                )
              : const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: _buildPriorityPill(
                    context,
                    pillKey: const ValueKey('desktop_task_priority_high'),
                    level: TaskPriorityLevel.high,
                    label: 'High',
                    duration: duration,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildPriorityPill(
                    context,
                    pillKey: const ValueKey('desktop_task_priority_medium'),
                    level: TaskPriorityLevel.medium,
                    label: 'Medium',
                    duration: duration,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildPriorityPill(
                    context,
                    pillKey: const ValueKey('desktop_task_priority_low'),
                    level: TaskPriorityLevel.low,
                    label: 'Low',
                    duration: duration,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriorityPill(
    BuildContext context, {
    required Key pillKey,
    required TaskPriorityLevel level,
    required String label,
    required Duration duration,
  }) {
    final isSelected = _selectedPriority == level;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: pillKey,
        onTap: () => setState(() => _selectedPriority = level),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeInOut,
          height: 48,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : _controlSurfaceColor,
            borderRadius: BorderRadius.circular(8),
            border: isSelected
                ? null
                : Border.all(color: AppColors.borderSubtle, width: 1),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textMuted,
              fontSize: context.rFont(12, min: 11, max: 13),
              fontFamily: 'Inter',
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotesField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildLabel(context, 'Notes & Instructions'),
        const SizedBox(height: 6),
        _buildTextField(
          fieldKey: const ValueKey('desktop_task_notes_input'),
          controller: _notesController,
          hintText: 'Add assignment details or links...',
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
        ),
      ],
    );
  }

  Widget _buildFooterActions(BuildContext context) {
    final submitLabel = _isEditing ? 'Save Changes' : 'Create Task';
    final showDelete =
        _isEditing && widget.task != null && !widget.task!.isTeamTask;
    const buttonHeight = 44.0;
    const buttonRadius = 10.0;
    const buttonFontSize = 13.5;

    final submitButton = SizedBox(
      height: buttonHeight,
      child: ElevatedButton(
        key: const ValueKey('submit_task_button'),
        onPressed: _isSubmitting ? null : _handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(
            alpha: 0.6,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
        child: _isSubmitting
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      submitLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: buttonFontSize,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                submitLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: buttonFontSize,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );

    final deleteButton = showDelete
        ? SizedBox(
            height: buttonHeight,
            child: OutlinedButton(
              key: const ValueKey('desktop_task_delete_btn'),
              onPressed: _isSubmitting ? null : _handleDelete,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primary, width: 1),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(buttonRadius),
                ),
              ),
              child: const Text(
                'Delete Task',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12.5,
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        : null;

    return Row(
      children: [
        if (deleteButton != null) ...[
          deleteButton,
          const SizedBox(width: 10),
        ],
        Expanded(child: submitButton),
      ],
    );
  }

  Widget _buildLabel(BuildContext context, String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: Colors.white,
        fontSize: context.rFont(13, min: 12, max: 14),
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildTextField({
    required Key fieldKey,
    required TextEditingController controller,
    required String hintText,
    int? minLines,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      buildCounter: maxLength != null
          ? (
              context, {
              required currentLength,
              required isFocused,
              required maxLength,
            }) =>
                null
          : null,
      style: TextStyle(
        color: Colors.white,
        fontSize: context.rFont(13, min: 12, max: 14),
        fontFamily: 'Inter',
      ),
      enableInteractiveSelection: true,
      validator: validator,
      decoration: InputDecoration(
        filled: true,
        fillColor: _controlSurfaceColor,
        hintText: hintText,
        hintStyle: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 12.5,
          fontFamily: 'Inter',
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppColors.borderSubtle,
            width: 1.0,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppColors.borderSubtle,
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.error, width: 1.0),
        ),
      ),
    );
  }
}
