import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/desktop_mobile_form_popup.dart';
import '../../common_widgets/impal_date_picker_dialog.dart';
import '../../common_widgets/impal_liquid_toggle.dart';
import '../../common_widgets/impal_time_picker_dialog.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import '../schedule/models/schedule_model.dart';
import '../schedule/models/schedule_repository.dart';
import '../profile/models/user_profile_model.dart';
import '../schedule/pop_up_konfirmasi_delete.dart';
import '../schedule/pop_up_schedule_conflict_dialog.dart';
import '../schedule/widgets/team_meeting_autocomplete.dart';
import 'models/team_task_repository.dart';
import 'widgets/desktop/desktop_team_meeting_modal.dart';

/// Aliases for backwards compatibility with routes & components
typedef FormCreateMeeting = PopUpCreateMeeting;
typedef PopUpEditMeeting = PopUpCreateMeeting;
typedef FormEditMeeting = PopUpCreateMeeting;
typedef MeetingFormPage = PopUpCreateMeeting;
typedef CreateMeetingPage = PopUpCreateMeeting;
typedef EditMeetingPage = PopUpCreateMeeting;

/// Screen page for creating or editing a meeting matching the Add Schedule design
class PopUpCreateMeeting extends StatefulWidget {
  final String initialName;
  final String initialLocation;
  final String initialDescription;
  final DateTime? initialDate;
  final TimeOfDay? initialTime;
  final TimeOfDay? initialEndTime;
  final bool initialRepeatWeekly;
  final String? teamName;
  final bool showTeamMeetingOption;
  final ScheduleModel? existingSchedule;
  final ValueChanged<ScheduleModel>? onCreated;
  final ValueChanged<ScheduleModel>? onUpdated;
  final bool canDelete;

  const PopUpCreateMeeting({
    super.key,
    this.initialName = '',
    this.initialLocation = '',
    this.initialDescription = '',
    this.initialDate,
    this.initialTime,
    this.initialEndTime,
    this.initialRepeatWeekly = false,
    this.teamName,
    this.showTeamMeetingOption = true,
    this.existingSchedule,
    this.onCreated,
    this.onUpdated,
    this.canDelete = true,
  });

  /// Helper to open the Create Meeting form (desktop centered dialog or mobile page)
  static Future<ScheduleModel?> show(
    BuildContext context, {
    String initialName = '',
    String initialLocation = '',
    String initialDescription = '',
    DateTime? initialDate,
    TimeOfDay? initialTime,
    TimeOfDay? initialEndTime,
    bool initialRepeatWeekly = false,
    String? teamName,
    bool showTeamMeetingOption = true,
    ValueChanged<ScheduleModel>? onCreated,
  }) {
    if (context.isDesktop) {
      return DesktopTeamMeetingModal.show(
        context,
        initialName: initialName,
        initialLocation: initialLocation,
        initialDescription: initialDescription,
        initialDate: initialDate,
        initialTime: initialTime,
        initialEndTime: initialEndTime,
        initialRepeatWeekly: initialRepeatWeekly,
        teamName: teamName,
        showTeamMeetingOption: showTeamMeetingOption,
        onCreated: onCreated,
      );
    }
    return Navigator.of(context).push<ScheduleModel>(
      MaterialPageRoute(
        builder: (ctx) => PopUpCreateMeeting(
          initialName: initialName,
          initialLocation: initialLocation,
          initialDescription: initialDescription,
          initialDate: initialDate,
          initialTime: initialTime,
          initialEndTime: initialEndTime,
          initialRepeatWeekly: initialRepeatWeekly,
          teamName: teamName,
          showTeamMeetingOption: showTeamMeetingOption,
          onCreated: onCreated,
        ),
      ),
    );
  }

  /// Helper to open the Edit Meeting form for an existing schedule
  static Future<ScheduleModel?> showEdit(
    BuildContext context, {
    ScheduleModel? schedule,
    ScheduleModel? existingSchedule,
    String? teamName,
    bool showTeamMeetingOption = true,
    ValueChanged<ScheduleModel>? onUpdated,
    bool canDelete = true,
  }) {
    final target = schedule ?? existingSchedule;
    assert(target != null, 'Either schedule or existingSchedule must be provided');
    if (context.isDesktop) {
      return DesktopTeamMeetingModal.showEdit(
        context,
        existingSchedule: target,
        teamName: teamName,
        showTeamMeetingOption: showTeamMeetingOption,
        onUpdated: onUpdated,
        canDelete: canDelete,
      );
    }
    return Navigator.of(context).push<ScheduleModel>(
      MaterialPageRoute(
        builder: (ctx) => PopUpCreateMeeting(
          existingSchedule: target,
          teamName: teamName,
          showTeamMeetingOption: showTeamMeetingOption,
          onUpdated: onUpdated,
          canDelete: canDelete,
        ),
      ),
    );
  }

  @override
  State<PopUpCreateMeeting> createState() => _PopUpCreateMeetingState();
}

class _PopUpCreateMeetingState extends State<PopUpCreateMeeting> {
  late final TextEditingController _nameController;
  late final TextEditingController _teamController;
  late final TextEditingController _locationController;
  late final TextEditingController _meetingUrlController;
  late final TextEditingController _descController;
  late bool _isTeamMeeting;
  DateTime? _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  late bool _repeatWeekly;
  late bool _isAlertEnabled;
  bool _showAdditionalDetails = false;
  bool _isSubmitting = false;

  bool get isEdit => widget.existingSchedule != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSchedule;
    _isAlertEnabled = existing?.isAlertEnabled ?? true;
    if (existing != null) {
      _nameController = TextEditingController(text: existing.title);
      _locationController = TextEditingController(text: existing.location ?? '');
      _meetingUrlController = TextEditingController(text: existing.meetingUrl ?? '');
      _descController = TextEditingController(text: existing.notes ?? '');
      _selectedDate = existing.date;
      _startTime = _parseTimeOfDay(existing.timeStart);
      final parsedEnd = _parseTimeOfDay(existing.timeEnd);
      if (parsedEnd.hour == _startTime!.hour &&
          parsedEnd.minute == _startTime!.minute) {
        _endTime = TimeOfDay(
          hour: (_startTime!.hour + 1) % 24,
          minute: _startTime!.minute,
        );
      } else {
        _endTime = parsedEnd;
      }
      _repeatWeekly = existing.repeat;
      _isTeamMeeting = (existing.teamName != null && existing.teamName!.isNotEmpty) ||
          (widget.teamName != null && widget.teamName!.isNotEmpty);
      _teamController = TextEditingController(
        text: existing.teamName ?? widget.teamName ?? '',
      );
    } else {
      _nameController = TextEditingController(text: widget.initialName);
      _locationController = TextEditingController(text: widget.initialLocation);
      _meetingUrlController = TextEditingController();
      _descController = TextEditingController(text: widget.initialDescription);
      _selectedDate = widget.initialDate;
      _startTime = widget.initialTime;
      _endTime = widget.initialEndTime;
      _repeatWeekly = widget.initialRepeatWeekly;
      _isTeamMeeting = widget.teamName != null && widget.teamName!.isNotEmpty;
      _teamController = TextEditingController(text: widget.teamName ?? '');
    }
    _showAdditionalDetails = _meetingUrlController.text.trim().isNotEmpty ||
        _descController.text.trim().isNotEmpty;
    if (isEdit) {
      _initialFormSnapshot = _currentFormSnapshot();
    }
  }

  String? _initialFormSnapshot;

  String _currentFormSnapshot() {
    final d = _selectedDate;
    final dateStr = d == null ? '' : '${d.year}-${d.month}-${d.day}';
    final sStr = _startTime == null ? '' : '${_startTime!.hour}:${_startTime!.minute}';
    final eStr = _endTime == null ? '' : '${_endTime!.hour}:${_endTime!.minute}';
    return [
      _nameController.text.trim(),
      _locationController.text.trim(),
      _meetingUrlController.text.trim(),
      _descController.text.trim(),
      dateStr,
      sStr,
      eStr,
      _repeatWeekly.toString(),
      _isAlertEnabled.toString(),
      _isTeamMeeting.toString(),
      _teamController.text.trim(),
    ].join('|');
  }

  static TimeOfDay _parseTimeOfDay(String str) {
    try {
      final clean = str.trim();
      final parts = clean.contains(':') ? clean.split(':') : clean.split('.');
      if (parts.length >= 2) {
        return TimeOfDay(
          hour: int.parse(parts[0].trim()),
          minute: int.parse(parts[1].trim()),
        );
      }
    } catch (_) {}
    return const TimeOfDay(hour: 9, minute: 0);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _teamController.dispose();
    _locationController.dispose();
    _meetingUrlController.dispose();
    _descController.dispose();
    super.dispose();
  }

  List<ScheduleModel> get _currentConflicts {
    if (_selectedDate == null || _startTime == null || _endTime == null) {
      return const [];
    }
    final startStr = _formatTime(_startTime!).replaceAll(' WIB', '');
    final endStr = _formatTime(_endTime!).replaceAll(' WIB', '');
    return ScheduleRepository().findConflicts(
      date: _selectedDate!,
      timeStart: startStr,
      timeEnd: endStr,
      excludeId: widget.existingSchedule?.id,
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m WIB';
  }

  Future<void> _pickDate() async {
    final picked = await showImpalDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      title: 'Select Meeting Date',
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickStartTime() async {
    final picked = await showImpalTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
      title: 'Select Start Time',
    );
    if (picked != null && mounted) {
      setState(() {
        final prevStart = _startTime;
        final prevEnd = _endTime;
        _startTime = picked;
        if (prevStart != null && prevEnd != null) {
          final durationHours = (prevEnd.hour - prevStart.hour) % 24;
          final durationMinutes = prevEnd.minute - prevStart.minute;
          if (durationHours <= 0 && durationMinutes <= 0) {
            _endTime = TimeOfDay(
              hour: (picked.hour + 1) % 24,
              minute: picked.minute,
            );
          }
        }
      });
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showImpalTimePicker(
      context: context,
      initialTime: _endTime ?? (_startTime ?? const TimeOfDay(hour: 10, minute: 0)),
      title: 'Select End Time (Estimated)',
    );
    if (picked != null && mounted) {
      setState(() => _endTime = picked);
    }
  }

  Future<void> _handleSave() async {
    if (_isSubmitting) return;
    if (isEdit &&
        _initialFormSnapshot != null &&
        _currentFormSnapshot() == _initialFormSnapshot) {
      Navigator.of(context).pop();
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Incomplete Form',
        message: 'Please enter a meeting name.',
      );
      return;
    }

    final location = _locationController.text.trim().isNotEmpty
        ? _locationController.text.trim()
        : 'Online / Google Meet';

    final teamNameValue =
        _isTeamMeeting && _teamController.text.trim().isNotEmpty
            ? _teamController.text.trim()
            : ((widget.teamName?.trim().isNotEmpty ?? false)
                ? widget.teamName!.trim()
                : null);

    if (_selectedDate == null || _startTime == null || _endTime == null) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Incomplete Date & Time',
        message: 'Please select a meeting date, start time, and end time.',
      );
      return;
    }

    final scheduleDate = _selectedDate!;
    final startTime = _startTime!;
    final endTime = _endTime!;
    final rawMeetingUrl = _meetingUrlController.text.trim();
    if (!ScheduleModel.isValidMeetingUrl(rawMeetingUrl)) {
      setState(() => _showAdditionalDetails = true);
      PopUpPemberitahuan.warning(
        context,
        title: 'Invalid Meeting Link',
        message:
            'Please enter a valid meeting link starting with http:// or https://, or leave it empty.',
      );
      return;
    }
    final meetingUrlVal = ScheduleModel.normalizeMeetingUrl(rawMeetingUrl);

    setState(() => _isSubmitting = true);

    final conflicts = _currentConflicts;
    if (conflicts.isNotEmpty) {
      final proceed = await PopUpScheduleConflictDialog.show(
        context,
        conflicts: conflicts,
      );
      if (proceed != true || !mounted) {
        if (mounted) setState(() => _isSubmitting = false);
        return;
      }
    }

    if (isEdit) {
      final updated = widget.existingSchedule!.copyWith(
        title: name,
        type: 'Meeting',
        location: location,
        meetingUrl: meetingUrlVal,
        clearMeetingUrl: meetingUrlVal == null,
        notes: _descController.text.trim(),
        date: scheduleDate,
        timeStart: _formatTime(startTime).replaceAll(' WIB', ''),
        timeEnd: _formatTime(endTime).replaceAll(' WIB', ''),
        repeat: _repeatWeekly,
        teamName: teamNameValue,
        isAlertEnabled: _isAlertEnabled,
      );

      if (teamNameValue != null && teamNameValue.isNotEmpty) {
        await TeamTaskRepository().updateMeeting(teamNameValue, updated);
      } else {
        await ScheduleRepository().updateSchedule(updated);
      }

      if (!mounted) return;
      widget.onUpdated?.call(updated);
      PopUpPemberitahuan.meetingUpdated(context);
      Navigator.of(context).pop(updated);
    } else {
      final newSchedule = ScheduleModel(
        id: 'meeting_${DateTime.now().millisecondsSinceEpoch}',
        title: name,
        type: 'Meeting',
        status: ScheduleModel.calculateStatus(
          date: scheduleDate,
          timeStart: _formatTime(startTime).replaceAll(' WIB', ''),
          timeEnd: _formatTime(endTime).replaceAll(' WIB', ''),
        ),
        location: location,
        meetingUrl: meetingUrlVal,
        notes: _descController.text.trim(),
        date: scheduleDate,
        timeStart: _formatTime(startTime).replaceAll(' WIB', ''),
        timeEnd: _formatTime(endTime).replaceAll(' WIB', ''),
        repeat: _repeatWeekly,
        teamName: teamNameValue,
        isAlertEnabled: _isAlertEnabled,
      );

      if (teamNameValue != null && teamNameValue.isNotEmpty) {
        await TeamTaskRepository().addMeeting(teamNameValue, newSchedule);
      } else {
        await ScheduleRepository().addSchedule(newSchedule);
      }

      if (!mounted) return;
      widget.onCreated?.call(newSchedule);
      PopUpPemberitahuan.meetingCreated(context);
      Navigator.of(context).pop(newSchedule);
    }
  }

  Future<void> _handleDelete() async {
    final existing = widget.existingSchedule;
    if (existing == null) return;

    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: 'Delete Meeting?',
      message: 'Are you sure you want to delete "${existing.title}"?',
    );

    if (confirmed == true && mounted) {
      if (existing.teamName != null && existing.teamName!.isNotEmpty) {
        await TeamTaskRepository().deleteMeeting(existing.teamName!, existing.id);
      } else {
        await ScheduleRepository().deleteSchedule(existing.id);
      }
      if (mounted) {
        PopUpPemberitahuan.meetingDeleted(context);
        Navigator.of(context).pop(existing);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                context.rSpacing(20),
                context.rSpacing(20),
                context.rSpacing(20),
                context.rSpacing(16),
              ),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Scrollable Top Header (Back Button + Centered Title)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (!DesktopMobileFormPopupScope.isPopupContext(
                          context)) ...[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF323846),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF3B4150),
                              width: 1.0,
                            ),
                          ),
                          child: IconButton(
                            key: const ValueKey('close_create_meeting_button'),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          isEdit ? 'Edit Meeting' : 'Create Meeting',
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
                      if (DesktopMobileFormPopupScope.isPopupContext(
                          context)) ...[
                        const SizedBox(width: 8),
                        const DesktopPopupCloseButton(),
                      ],
                    ],
                  ),
                  SizedBox(height: context.rSpacing(24)),
                  // Header Row with Title & Alert Bell Toggle Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          isEdit ? 'Edit Meeting Details' : 'Meeting Details',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textWhite,
                            fontSize: 18,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildAlertToggle(),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 1. Meeting Title
                  const Text(
                    'Meeting Title',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    key: const ValueKey('create_meeting_name_input'),
                    controller: _nameController,
                    hint: 'Enter meeting title...',
                  ),

                  // 2. Team Meeting Checkbox & Autocomplete (hidden from Dashboard Team)
                  if (widget.showTeamMeetingOption)
                    TeamMeetingAutocomplete(
                      isTeamMeeting: _isTeamMeeting,
                      teamController: _teamController,
                      onToggleTeamMeeting: (val) {
                        setState(() {
                          _isTeamMeeting = val;
                          if (!_isTeamMeeting) {
                            _teamController.clear();
                          }
                        });
                      },
                      onTeamChanged: () => setState(() {}),
                    ),

                  const SizedBox(height: 16),

                  // 3. Location / Room
                  const Text(
                    'Location / Room',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    key: const ValueKey('create_meeting_location_input'),
                    controller: _locationController,
                    hint: 'Enter location or room...',
                  ),
                  const SizedBox(height: 16),

                  // 4. Date
                  const Text(
                    'Date',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    key: const ValueKey('create_meeting_date_picker_button'),
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded, color: AppColors.textMuted, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                _selectedDate != null
                                    ? _formatDate(_selectedDate!)
                                    : 'Select date...',
                                style: TextStyle(
                                  color: _selectedDate != null
                                      ? Colors.white
                                      : AppColors.textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Icon(Icons.edit_calendar_rounded, color: AppColors.primary, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5. Time Duration
                  const Text(
                    'Time Duration',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('create_meeting_time_picker_button'),
                          onTap: _pickStartTime,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.access_time_rounded, color: AppColors.textMuted, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _startTime != null
                                        ? _formatTime(_startTime!)
                                        : 'Start time...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _startTime != null
                                          ? Colors.white
                                          : AppColors.textMuted,
                                      fontSize: 14,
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
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('-', style: TextStyle(color: AppColors.textMuted, fontSize: 18)),
                      ),
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('create_meeting_end_time_picker_button'),
                          onTap: _pickEndTime,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.access_time_rounded, color: AppColors.textMuted, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _endTime != null
                                        ? _formatTime(_endTime!)
                                        : 'End time...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _endTime != null
                                          ? Colors.white
                                          : AppColors.textMuted,
                                      fontSize: 14,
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
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 5. Repeat Weekly Switch
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.repeat_rounded, color: AppColors.textMuted, size: 18),
                            SizedBox(width: 10),
                            Text(
                              'Repeat Weekly',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        ImpalLiquidToggle(
                          key: const ValueKey('create_meeting_repeat_weekly_switch'),
                          value: _repeatWeekly,
                          activeColor: AppColors.primary,
                          onChanged: (val) => setState(() => _repeatWeekly = val),
                        ),
                      ],
                    ),
                  ),
                  if (_currentConflicts.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildConflictWarningBanner(_currentConflicts),
                  ],
                  const SizedBox(height: 16),

                  // Collapsible Additional Details (Meeting Link / URL & Notes)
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
                        const SizedBox(height: 12),
                        // Meeting URL (Optional)
                        const Text(
                          'Meeting Link / URL (Optional)',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildTextField(
                          key: const ValueKey('create_meeting_url_input'),
                          controller: _meetingUrlController,
                          hint: 'Enter meeting link...',
                        ),
                        const SizedBox(height: 16),

                        // 6. Notes (Optional)
                        const Text(
                          'Notes (Optional)',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildTextField(
                          key: const ValueKey('create_meeting_desc_input'),
                          controller: _descController,
                          hint: 'Add notes or reminders...',
                          maxLines: 3,
                        ),
                      ],
                    ),
                    secondChild: const SizedBox(
                      width: double.infinity,
                      height: 0,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 7. Submit Button
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: const BoxDecoration(
            color: AppColors.bgPrimary,
            border: Border(
              top: BorderSide(color: AppColors.borderSubtle, width: 0.8),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Row(
                children: [
                  if (isEdit && widget.canDelete) ...[
                    _buildDeleteButton(),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        key: const ValueKey('create_meeting_submit_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _handleSave,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isSubmitting) ...[
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              isEdit ? 'Save Changes' : 'Create Meeting',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdditionalDetailsToggle(BuildContext context) {
    final disableMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final hasUrl = _meetingUrlController.text.trim().isNotEmpty;
    final hasNotes = _descController.text.trim().isNotEmpty;
    final summaryParts = <String>[
      if (hasUrl) 'Meeting Link',
      if (hasNotes) 'Notes',
    ];
    final subtitle =
        summaryParts.isEmpty ? 'Optional' : summaryParts.join(' • ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('create_meeting_additional_details_toggle'),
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
                      const Text(
                        'Additional Details',
                        style: TextStyle(
                          color: AppColors.textWhite,
                          fontSize: 13,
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
                            fontSize: 11,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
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

  Widget _buildAlertToggle() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() => _isAlertEnabled = !_isAlertEnabled);
          final categoryConfig =
              UserProfileRepository().profile.teamMeetingAlerts;
          PopUpPemberitahuan.show(
            context,
            title: _isAlertEnabled ? 'Meeting Alert Active' : 'Meeting Alert Muted',
            message: _isAlertEnabled
                ? 'Meeting alerts enabled (Following Profile: ${categoryConfig.summary}).'
                : 'Alerts muted for this meeting.',
            icon: _isAlertEnabled
                ? Icons.notifications_active_rounded
                : Icons.notifications_off_outlined,
            iconBgColor: _isAlertEnabled
                ? PopUpPemberitahuan.positiveColor
                : PopUpPemberitahuan.neutralColor,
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
                  fontSize: 12,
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

  Widget _buildDeleteButton() {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: _handleDelete,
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

  Widget _buildTextField({
    Key? key,
    required TextEditingController controller,
    required String hint,
    IconData? prefixIcon,
    int maxLines = 1,
  }) {
    final isMultilineWithIcon = maxLines > 1 && prefixIcon != null;

    final field = TextField(
      key: key,
      controller: controller,
      maxLines: maxLines,
      textAlignVertical:
          maxLines > 1 ? TextAlignVertical.top : TextAlignVertical.center,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        prefixIcon: (!isMultilineWithIcon && prefixIcon != null)
            ? Icon(prefixIcon, color: AppColors.textMuted, size: 20)
            : null,
        filled: true,
        fillColor: AppColors.bgCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
        contentPadding: isMultilineWithIcon
            ? const EdgeInsets.fromLTRB(44, 12, 14, 12)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );

    if (!isMultilineWithIcon) return field;

    return Stack(
      children: [
        field,
        Positioned(
          top: 12,
          left: 12,
          child: IgnorePointer(
            child: Icon(
              prefixIcon,
              color: AppColors.textMuted,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConflictWarningBanner(List<ScheduleModel> conflicts) {
    final conflict = conflicts.first;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF282D37),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF3B4150),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFFBBF24),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Schedule Conflict Detected',
                  style: TextStyle(
                    color: Color(0xFFFBBF24),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Overlaps with "${conflict.title}" (${conflict.formattedTime})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
