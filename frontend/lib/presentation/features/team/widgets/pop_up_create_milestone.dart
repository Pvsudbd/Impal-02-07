import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../../core/widgets/unfocus_on_tap.dart';
import '../../../common_widgets/desktop_mobile_form_popup.dart';
import '../../../common_widgets/impal_date_picker_dialog.dart';
import '../../../common_widgets/impal_time_picker_dialog.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../models/team_task_model.dart';
import '../models/team_task_repository.dart';

/// Modal dialog for creating and editing a team task Milestone with a General Deadline.
///
/// Complies with 100% English UI Mandate, ResponsiveContext, and AGENTS.md standards.
class PopUpCreateMilestone extends StatefulWidget {
  final String teamCode;
  final TeamMilestoneModel? existingMilestone;

  const PopUpCreateMilestone({
    super.key,
    required this.teamCode,
    this.existingMilestone,
  });

  /// Convenient helper to open the milestone creation/edit modal.
  static Future<TeamMilestoneModel?> show(
    BuildContext context, {
    required String teamCode,
    TeamMilestoneModel? existingMilestone,
    VoidCallback? onMilestoneDeleted,
    bool canDelete = true,
  }) {
    if (MediaQuery.sizeOf(context).width >= 1024) {
      return showDesktopMobileFormPopup<TeamMilestoneModel>(
        context,
        width: 500.0,
        height: 620.0,
        maxHeightFactor: 0.88,
        child: PopUpCreateMilestone(
          teamCode: teamCode,
          existingMilestone: existingMilestone,
        ),
      );
    }

    return showDialog<TeamMilestoneModel>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      builder: (_) => PopUpCreateMilestone(
        teamCode: teamCode,
        existingMilestone: existingMilestone,
      ),
    );
  }

  @override
  State<PopUpCreateMilestone> createState() => _PopUpCreateMilestoneState();
}

class _PopUpCreateMilestoneState extends State<PopUpCreateMilestone>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final AnimationController _tasksFoldController;
  late final Animation<double> _tasksFoldAnimation;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  static final DateFormat _dateFormat = DateFormat('EEE dd MMM yyyy');
  late final Set<String> _selectedTaskIds;
  bool _isTasksExpanded = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existingMilestone != null;

  @override
  void initState() {
    super.initState();
    _tasksFoldController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _tasksFoldAnimation = CurvedAnimation(
      parent: _tasksFoldController,
      curve: const Cubic(0.2, 0.9, 0.3, 1.0),
      reverseCurve: Curves.easeInOutCubic,
    );
    final m = widget.existingMilestone;
    if (m != null) {
      _titleController = TextEditingController(text: m.title);
      _descController = TextEditingController(text: m.description ?? '');
      _selectedDate = m.deadline;
      _selectedTime = TimeOfDay(hour: m.deadline.hour, minute: m.deadline.minute);
      _selectedTaskIds = Set<String>.from(m.taskIds);
    } else {
      _titleController = TextEditingController();
      _descController = TextEditingController();
      _selectedDate = null;
      _selectedTime = null;
      _selectedTaskIds = <String>{};
    }
    if (_isEditing) {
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
    final sortedIds = _selectedTaskIds.toList()..sort();
    return [
      _titleController.text.trim(),
      _descController.text.trim(),
      dateStr,
      tStr,
      sortedIds.join(','),
    ].join('|');
  }

  @override
  void dispose() {
    _tasksFoldController.dispose();
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _toggleTasksDropdown() {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    setState(() {
      _isTasksExpanded = !_isTasksExpanded;
      if (reduceMotion) {
        _tasksFoldController.value = _isTasksExpanded ? 1.0 : 0.0;
      } else if (_isTasksExpanded) {
        _tasksFoldController.forward();
      } else {
        _tasksFoldController.reverse();
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final current = _selectedDate;
    final picked = await showImpalDatePicker(
      context: context,
      initialDate: (current == null || current.isBefore(now)) ? now : current,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      title: 'Select Milestone Deadline',
    );
    if (picked != null) {
      final t = _selectedTime ?? const TimeOfDay(hour: 23, minute: 59);
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          t.hour,
          t.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showImpalTimePicker(
      context: context,
      initialTime: _selectedTime ?? const TimeOfDay(hour: 23, minute: 59),
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        if (_selectedDate != null) {
          _selectedDate = DateTime(
            _selectedDate!.year,
            _selectedDate!.month,
            _selectedDate!.day,
            picked.hour,
            picked.minute,
          );
        }
      });
    }
  }

  void _submit() {
    if (_isEditing &&
        _initialFormSnapshot != null &&
        _currentFormSnapshot() == _initialFormSnapshot) {
      Navigator.of(context).pop();
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a deadline date and time.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final title = _titleController.text.trim();
    final desc = _descController.text.trim();
    final deadline = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );

    final milestone = TeamMilestoneModel(
      id: widget.existingMilestone?.id ?? const Uuid().v4(),
      teamCode: widget.teamCode,
      title: title,
      description: desc.isNotEmpty ? desc : null,
      deadline: deadline,
      taskIds: _selectedTaskIds.toList(),
      dateCreated: widget.existingMilestone?.dateCreated ?? DateTime.now(),
    );

    if (_isEditing) {
      TeamTaskRepository().updateMilestone(widget.teamCode, milestone);
      PopUpPemberitahuan.milestoneUpdated(context, title: title);
    } else {
      TeamTaskRepository().addMilestone(widget.teamCode, milestone);
      PopUpPemberitahuan.milestoneCreated(
        context,
        title: title,
        taskCount: _selectedTaskIds.length,
      );
    }

    Navigator.of(context).pop(milestone);
  }

  @override
  Widget build(BuildContext context) {
    final allTasks = TeamTaskRepository().getTasks(widget.teamCode);
    final isDesktopPopup = DesktopMobileFormPopupScope.isPopupContext(context);

    final isMobile = context.isMobile;
    final horizontalPad = isMobile ? 18.0 : 28.0;
    final verticalPad = isMobile ? 18.0 : 24.0;
    final sectionGap = isMobile ? 14.0 : 16.0;

    final formContent = Form(
      key: _formKey,
      child: Column(
        mainAxisSize: isDesktopPopup ? MainAxisSize.max : MainAxisSize.min,
        children: [
          // 1. Dialog Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  _isEditing ? 'Edit Milestone' : 'Create Milestone',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textWhite,
                    fontSize: context.rFont(20, min: 18, max: 24),
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isDesktopPopup)
                const DesktopPopupCloseButton()
              else
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textMuted,
                        size: 16,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: isDesktopPopup ? context.rSpacing(24) : sectionGap),

          // 2. Scrollable Form Body
          Flexible(
            fit: isDesktopPopup ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Milestone Title
                          _buildFieldLabel('Milestone Title'),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _titleController,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontFamily: 'Inter'),
                            decoration: _inputDecoration('Enter milestones title...'),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Please enter a milestone title';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: sectionGap),

                          // General Deadline Picker (matched with SubmissionDeadlinePicker)
                          _buildFieldLabel('General Deadline'),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: _pickDate,
                                    borderRadius: BorderRadius.circular(9),
                                    child: Container(
                                      height: 38,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: context.rSpacing(10),
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.bgPrimary,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: AppColors.borderSubtle,
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.calendar_today_outlined,
                                            size: context.rIcon(13.5),
                                            color: AppColors.textMuted,
                                          ),
                                          SizedBox(width: context.rSpacing(6)),
                                          Flexible(
                                            child: Text(
                                              _selectedDate != null
                                                  ? _dateFormat
                                                      .format(_selectedDate!)
                                                  : 'Select date...',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _selectedDate != null
                                                    ? AppColors.textWhite
                                                    : AppColors.textMuted,
                                                fontSize: context.rFont(
                                                  11.5,
                                                  min: 10.5,
                                                  max: 13,
                                                ),
                                                fontFamily: 'Inter',
                                                fontWeight: FontWeight.w500,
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
                              SizedBox(width: context.rSpacing(8)),
                              Expanded(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: _pickTime,
                                    borderRadius: BorderRadius.circular(9),
                                    child: Container(
                                      height: 38,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: context.rSpacing(10),
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.bgPrimary,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: AppColors.borderSubtle,
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.access_time_rounded,
                                            size: context.rIcon(13.5),
                                            color: AppColors.textMuted,
                                          ),
                                          SizedBox(width: context.rSpacing(6)),
                                          Flexible(
                                            child: Text(
                                              _selectedTime != null
                                                  ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')} WIB'
                                                  : 'Select time...',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _selectedTime != null
                                                    ? AppColors.textWhite
                                                    : AppColors.textMuted,
                                                fontSize: context.rFont(
                                                  11.5,
                                                  min: 10.5,
                                                  max: 13,
                                                ),
                                                fontFamily: 'Inter',
                                                fontWeight: FontWeight.w500,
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
                            ],
                          ),
                          SizedBox(height: sectionGap),

                          // Tasks Selection Section (Fold-Down Dropdown)
                          SizedBox(
                            height: 24,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                _buildFieldLabel('Select Tasks to Include'),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${_selectedTaskIds.length} Selected',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 10.5,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (allTasks.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                              decoration: BoxDecoration(
                                color: AppColors.bgPrimary,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.borderSubtle, width: 1),
                              ),
                              child: const Center(
                                child: Text(
                                  'No team tasks found. Please create team tasks first.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ),
                            )
                          else
                            _buildTasksFoldDropdown(allTasks),
                          SizedBox(height: sectionGap),

                          // Description (Optional) at the bottom of the form (single optional field)
                          _buildFieldLabel('Objective / Notes (Optional)'),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _descController,
                            maxLines: 2,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontFamily: 'Inter',
                            ),
                            decoration: _inputDecoration(
                              'Add notes or key objectives for this milestone...',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: isMobile ? 18 : 22),

                  // 3. Action Button Footer (matched with PopUpCreateTeam)
                  SizedBox(
                    width: double.infinity,
                    height: isMobile ? 44 : 46,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isSubmitting) ...[
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            _isEditing ? 'Save Changes' : 'Save Milestone',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: context.rFont(14.5, min: 13.5, max: 15.5),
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
            );

    if (isDesktopPopup) {
      return Material(
        type: MaterialType.transparency,
        child: UnfocusOnTap(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              context.rSpacing(20),
              context.rSpacing(20),
              context.rSpacing(20),
              context.rSpacing(16),
            ),
            child: formContent,
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 20 : 24,
      ),
      child: UnfocusOnTap(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isMobile ? 360 : 480,
            maxHeight: 680,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(isMobile ? 20 : 24),
              border: Border.all(color: AppColors.borderSubtle, width: 1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 30,
                  offset: Offset(0, 15),
                ),
              ],
            ),
            child: formContent,
          ),
        ),
      ),
    );
  }

  Widget _buildTasksFoldDropdown(List<TeamTaskModel> allTasks) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final hasSelection = _selectedTaskIds.isNotEmpty;
    final headerText = hasSelection
        ? '${_selectedTaskIds.length} Task${_selectedTaskIds.length > 1 ? 's' : ''} Selected'
        : 'Select tasks to include';

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final headerWidth =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;
          final insetWidth = math.max(120.0, headerWidth - 10.0);

          return AnimatedBuilder(
            animation: _tasksFoldAnimation,
            builder: (context, _) {
              final progress = reduceMotion
                  ? (_isTasksExpanded ? 1.0 : 0.0)
                  : _tasksFoldAnimation.value;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleTasksDropdown,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isTasksExpanded
                              ? AppColors.primary
                              : AppColors.borderSubtle,
                          width: _isTasksExpanded ? 1.5 : 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              headerText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: hasSelection
                                    ? Colors.white
                                    : AppColors.textMuted,
                                fontSize: context.rFont(13.5, min: 12, max: 15),
                                fontFamily: 'Inter',
                                fontWeight: hasSelection
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            turns: progress * 0.5,
                            duration: Duration.zero,
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: _isTasksExpanded
                                  ? Colors.white
                                  : AppColors.textMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (progress > 0.001)
                    Container(
                      width: insetWidth,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2128),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(12),
                        ),
                        border: const Border(
                          left: BorderSide(
                            color: AppColors.borderSubtle,
                            width: 1.0,
                          ),
                          right: BorderSide(
                            color: AppColors.borderSubtle,
                            width: 1.0,
                          ),
                          bottom: BorderSide(
                            color: AppColors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                Colors.black.withValues(alpha: 0.25 * progress),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(11),
                        ),
                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.topCenter,
                            heightFactor: progress,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 200),
                              child: SingleChildScrollView(
                                physics: const ClampingScrollPhysics(),
                                padding:
                                    const EdgeInsets.only(top: 4.0, bottom: 6.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int i = 0; i < allTasks.length; i++)
                                      _buildFoldTaskRow(
                                        index: i,
                                        total: allTasks.length,
                                        progress: progress,
                                        task: allTasks[i],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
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

  Widget _buildFoldTaskRow({
    required int index,
    required int total,
    required double progress,
    required TeamTaskModel task,
  }) {
    final safeTotal = math.max(1, total);
    final start = (index / safeTotal) * 0.45;
    final end = math.min(1.0, start + 0.42);
    final span = math.max(0.01, end - start);
    final rowT = ((progress - start) / span).clamp(0.0, 1.0);
    final rowEase = Curves.easeOutCubic.transform(rowT);
    final foldAngle = (1.0 - rowEase) * (-math.pi / 2);
    final shadowOpacity = (1.0 - rowEase) * 0.45;
    final isSelected = _selectedTaskIds.contains(task.id);

    return Transform(
      alignment: Alignment.topCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateX(foldAngle),
      child: Opacity(
        opacity: (rowT * 1.4).clamp(0.0, 1.0),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      _selectedTaskIds.remove(task.id);
                    } else {
                      _selectedTaskIds.add(task.id);
                    }
                  });
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.borderMedium,
                            width: 1.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                size: 12,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontFamily: 'Inter',
                                fontWeight:
                                    isSelected ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 4.5,
                                  backgroundColor: task.assigneeColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    task.assignedTo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF8E95A5),
                                      fontSize: 10.5,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          task.priority.label,
                          style: TextStyle(
                            color: task.priority == TaskPriority.high
                                ? AppColors.primary
                                : task.priority == TaskPriority.medium
                                    ? const Color(0xFFFBBF24)
                                    : const Color(0xFF6EE7B7),
                            fontSize: 9.5,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (shadowOpacity > 0.01)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: shadowOpacity),
                            Colors.black.withValues(alpha: shadowOpacity * 0.25),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        color: AppColors.textWhite,
        fontSize: context.rFont(13, min: 11, max: 15),
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
      filled: true,
      fillColor: AppColors.bgPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}
