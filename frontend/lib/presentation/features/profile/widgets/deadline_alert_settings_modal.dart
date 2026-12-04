import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/desktop_mobile_form_popup.dart';
import '../../../common_widgets/impal_liquid_toggle.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../models/user_profile_model.dart';

/// Interactive modal bottom sheet for customizing:
/// 1. Category alert timings (Days, Hours, Minutes, or Custom)
/// 2. Segmented sub-tabs for Schedule (Lecture vs External) & Team (Tasks vs Meetings)
/// 3. Harmonized color palette matching ProfilePage background (#282D37) and cards (#323846)
class DeadlineAlertSettingsModal extends StatefulWidget {
  final UserProfileModel profile;
  final AlertCategoryType category;
  final void Function({
    required bool enabled,
    required List<String> timings,
    required AlertSoundVibrationMode mode,
  })? onSave;
  final ScrollController? scrollController;

  const DeadlineAlertSettingsModal({
    super.key,
    required this.profile,
    this.category = AlertCategoryType.taskDeadline,
    this.onSave,
    this.scrollController,
  });

  static Future<void> show(
    BuildContext context, {
    required UserProfileModel profile,
    AlertCategoryType category = AlertCategoryType.taskDeadline,
    void Function({
      required bool enabled,
      required List<String> timings,
      required AlertSoundVibrationMode mode,
    })? onSave,
  }) async {
    if (MediaQuery.sizeOf(context).width >= 1024) {
      await showDesktopMobileFormPopup<void>(
        context,
        child: DeadlineAlertSettingsModal(
          profile: profile,
          category: category,
          onSave: onSave,
        ),
      );
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DeadlineAlertSettingsModal(
          profile: profile,
          category: category,
          onSave: onSave,
        ),
      ),
    );
  }

  @override
  State<DeadlineAlertSettingsModal> createState() =>
      _DeadlineAlertSettingsModalState();
}

class _SubAlertState {
  bool enabled;
  List<String> availablePresets;
  Set<String> selectedTimings;
  AlertSoundVibrationMode selectedMode;

  _SubAlertState({
    required this.enabled,
    required List<String> presets,
    required List<String> selected,
    required this.selectedMode,
  })  : availablePresets = List.from(presets),
        selectedTimings = Set.from(selected);

  CategoryAlertConfig toConfig() => CategoryAlertConfig(
        enabled: enabled,
        timings: selectedTimings.toList(),
        soundMode: selectedMode,
      );
}

class _DeadlineAlertSettingsModalState
    extends State<DeadlineAlertSettingsModal> {
  int _activeTabIndex = 0;

  final TextEditingController _customNumberController =
      TextEditingController(text: '2');
  String _customUnit = 'Hours';

  // Sub-category states
  late _SubAlertState _taskDeadlineState;
  late _SubAlertState _lectureScheduleState;
  late _SubAlertState _externalScheduleState;
  late _SubAlertState _teamTaskState;
  late _SubAlertState _teamMeetingState;

  static const List<String> _taskPresets = [
    'H-3 (3 Days)',
    'H-1 (24 Hours)',
    '6 Hours',
    '3 Hours',
    '1 Hour',
    '30 Minutes',
    '15 Minutes',
  ];

  static const List<String> _lecturePresets = [
    '1 Hour',
    '45 Minutes',
    '30 Minutes',
    '15 Minutes',
    '10 Minutes',
    '5 Minutes',
  ];

  static const List<String> _externalPresets = [
    'H-1 (24 Hours)',
    '6 Hours',
    '3 Hours',
    '1 Hour',
    '30 Minutes',
    '15 Minutes',
  ];

  static const List<String> _teamTaskPresets = [
    'H-3 (3 Days)',
    'H-1 (24 Hours)',
    '6 Hours',
    '3 Hours',
    '1 Hour',
    '30 Minutes',
  ];

  static const List<String> _teamMeetingPresets = [
    '1 Day',
    '3 Hours',
    '1 Hour',
    '30 Minutes',
    '15 Minutes',
    '5 Minutes',
  ];

  @override
  void initState() {
    super.initState();

    final p = widget.profile;

    _taskDeadlineState = _SubAlertState(
      enabled: p.taskDeadlineAlerts.enabled,
      presets: _taskPresets,
      selected: p.taskDeadlineAlerts.timings,
      selectedMode: p.taskDeadlineAlerts.soundMode,
    );

    _lectureScheduleState = _SubAlertState(
      enabled: p.lectureScheduleAlerts.enabled,
      presets: _lecturePresets,
      selected: p.lectureScheduleAlerts.timings,
      selectedMode: p.lectureScheduleAlerts.soundMode,
    );

    _externalScheduleState = _SubAlertState(
      enabled: p.externalScheduleAlerts.enabled,
      presets: _externalPresets,
      selected: p.externalScheduleAlerts.timings,
      selectedMode: p.externalScheduleAlerts.soundMode,
    );

    _teamTaskState = _SubAlertState(
      enabled: p.teamTaskAlerts.enabled,
      presets: _teamTaskPresets,
      selected: p.teamTaskAlerts.timings,
      selectedMode: p.teamTaskAlerts.soundMode,
    );

    _teamMeetingState = _SubAlertState(
      enabled: p.teamMeetingAlerts.enabled,
      presets: _teamMeetingPresets,
      selected: p.teamMeetingAlerts.timings,
      selectedMode: p.teamMeetingAlerts.soundMode,
    );
  }

  @override
  void dispose() {
    _customNumberController.dispose();
    super.dispose();
  }

  bool get _hasSubTabs =>
      widget.category == AlertCategoryType.schedule ||
      widget.category == AlertCategoryType.team;

  _SubAlertState get _currentState {
    if (widget.category == AlertCategoryType.schedule) {
      return _activeTabIndex == 0
          ? _lectureScheduleState
          : _externalScheduleState;
    } else if (widget.category == AlertCategoryType.team) {
      return _activeTabIndex == 0 ? _teamTaskState : _teamMeetingState;
    }
    return _taskDeadlineState;
  }

  List<String> get _currentDefaultPresets {
    if (widget.category == AlertCategoryType.schedule) {
      return _activeTabIndex == 0 ? _lecturePresets : _externalPresets;
    } else if (widget.category == AlertCategoryType.team) {
      return _activeTabIndex == 0 ? _teamTaskPresets : _teamMeetingPresets;
    }
    return _taskPresets;
  }

  String get _currentSubLabel {
    if (widget.category == AlertCategoryType.schedule) {
      return _activeTabIndex == 0 ? 'Lecture Schedule' : 'External Schedule';
    } else if (widget.category == AlertCategoryType.team) {
      return _activeTabIndex == 0 ? 'Team Tasks' : 'Team Meetings';
    }
    return 'Task Deadlines';
  }

  void _addCustomTiming() {
    final rawNumber = _customNumberController.text.trim();
    final number = int.tryParse(rawNumber);
    if (number == null || number <= 0) return;

    final unitLabel = _customUnit;
    final timingString = number == 1
        ? '1 ${unitLabel.substring(0, unitLabel.length - 1)}'
        : '$number $unitLabel';

    setState(() {
      final state = _currentState;
      if (!state.availablePresets.contains(timingString)) {
        state.availablePresets.add(timingString);
      }
      state.selectedTimings.add(timingString);
    });
  }

  bool _sameConfig(_SubAlertState state, CategoryAlertConfig initial) {
    return state.enabled == initial.enabled &&
        state.selectedMode == initial.soundMode &&
        setEquals(state.selectedTimings, initial.timings.toSet());
  }

  void _save() {
    final p = widget.profile;
    final unchanged = widget.category == AlertCategoryType.schedule
        ? _sameConfig(_lectureScheduleState, p.lectureScheduleAlerts) &&
            _sameConfig(_externalScheduleState, p.externalScheduleAlerts)
        : (widget.category == AlertCategoryType.team
            ? _sameConfig(_teamTaskState, p.teamTaskAlerts) &&
                _sameConfig(_teamMeetingState, p.teamMeetingAlerts)
            : _sameConfig(_taskDeadlineState, p.taskDeadlineAlerts));

    if (unchanged) {
      Navigator.of(context).pop();
      return;
    }

    final repo = UserProfileRepository();

    if (widget.category == AlertCategoryType.schedule) {
      repo.updateScheduleAlertSettings(
        lectureConfig: _lectureScheduleState.toConfig(),
        externalConfig: _externalScheduleState.toConfig(),
      );
    } else if (widget.category == AlertCategoryType.team) {
      repo.updateTeamAlertSettings(
        teamTaskConfig: _teamTaskState.toConfig(),
        teamMeetingConfig: _teamMeetingState.toConfig(),
      );
    } else {
      repo.updateCategoryAlertSettings(
        category: AlertCategoryType.taskDeadline,
        enabled: _taskDeadlineState.enabled,
        timings: _taskDeadlineState.selectedTimings.toList(),
        mode: _taskDeadlineState.selectedMode,
      );
    }

    if (widget.onSave != null) {
      final cur = _currentState;
      widget.onSave!(
        enabled: cur.enabled,
        timings: cur.selectedTimings.toList(),
        mode: cur.selectedMode,
      );
    }

    Navigator.of(context).pop();

    PopUpPemberitahuan.show(
      context,
      title: 'Alert Preferences Saved',
      message:
          'Notification settings for ${widget.category.label} have been updated successfully.',
      iconBgColor: const Color(0xFF10B981),
      icon: Icons.check_circle_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentState;

    final stickyFooter = SafeArea(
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
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: Text(
              'Save Alert Preferences',
              style: TextStyle(
                color: Colors.white,
                fontSize: context.rFont(14, min: 13, max: 16),
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
                letterSpacing: 0.15,
              ),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      bottomNavigationBar: stickyFooter,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          controller: widget.scrollController,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            context.rSpacing(20),
            context.rSpacing(14),
            context.rSpacing(20),
            context.rSpacing(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Scrollable Page Header (38x38 back button + left-aligned title)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (!DesktopMobileFormPopupScope.isPopupContext(context)) ...[
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.of(context).maybePop(),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.bgCard,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      '${widget.category.label} Settings',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.rFont(22, min: 18, max: 26),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (DesktopMobileFormPopupScope.isPopupContext(context)) ...[
                    const SizedBox(width: 8),
                    const DesktopPopupCloseButton(),
                  ],
                ],
              ),
              SizedBox(height: context.rSpacing(16)),

              // Segmented Pill Tab Switcher (For Schedule & Team)
              if (_hasSubTabs) ...[
                Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF434A59).withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildSubTab(
                        index: 0,
                        title: widget.category == AlertCategoryType.schedule
                            ? 'Lecture Schedule'
                            : 'Team Tasks',
                        icon: widget.category == AlertCategoryType.schedule
                            ? Icons.school_outlined
                            : Icons.assignment_turned_in_outlined,
                      ),
                      const SizedBox(width: 4),
                      _buildSubTab(
                        index: 1,
                        title: widget.category == AlertCategoryType.schedule
                            ? 'External Schedule'
                            : 'Team Meetings',
                        icon: widget.category == AlertCategoryType.schedule
                            ? Icons.event_note_outlined
                            : Icons.groups_outlined,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.rSpacing(16)),
              ],

              // Master Switch Card
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.rSpacing(14),
                  vertical: context.rSpacing(10),
                ),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF434A59).withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: current.enabled
                            ? widget.category.accentColor
                                .withValues(alpha: 0.18)
                            : const Color(0xFF475569).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        current.enabled
                            ? widget.category.icon
                            : Icons.notifications_off_outlined,
                        size: 20,
                        color: current.enabled
                            ? widget.category.accentColor
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                    SizedBox(width: context.rSpacing(12)),
                    Expanded(
                      child: Text(
                        'Enable $_currentSubLabel Alerts',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.rFont(14, min: 12.5, max: 16),
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ImpalLiquidToggle(
                      value: current.enabled,
                      activeColor: const Color(0xFF10B981),
                      onChanged: (val) => setState(() => current.enabled = val),
                    ),
                  ],
                ),
              ),

              SizedBox(height: context.rSpacing(20)),

              // Section: Remind Me Before (Timings)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Remind Me Before',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textWhite,
                        fontSize: context.rFont(13, min: 11, max: 15),
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final isModified = current.availablePresets.length !=
                              _currentDefaultPresets.length ||
                          !current.availablePresets
                              .every(_currentDefaultPresets.contains);
                      if (!isModified) return const SizedBox.shrink();

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            current.availablePresets
                              ..clear()
                              ..addAll(_currentDefaultPresets);
                            if (current.selectedTimings.isEmpty &&
                                current.availablePresets.isNotEmpty) {
                              current.selectedTimings
                                  .add(current.availablePresets.first);
                            }
                          });
                        },
                        child: Text(
                          'Reset Defaults',
                          style: TextStyle(
                            color: const Color(0xFF5B93FF),
                            fontSize: context.rFont(12, min: 10.5, max: 13.5),
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              SizedBox(height: context.rSpacing(10)),

              // Horizontal Scrollable Multi-Select Preset Chips (Home Page filter style)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (int i = 0; i < current.availablePresets.length; i++) ...[
                      _buildTimingChip(current.availablePresets[i], current),
                      if (i < current.availablePresets.length - 1)
                        const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),

              SizedBox(height: context.rSpacing(14)),

              // Custom Timing Input Row (Matched to AppColors.bgCard)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF434A59).withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 58,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF434A59).withValues(alpha: 0.6),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: TextField(
                        controller: _customNumberController,
                        keyboardType: TextInputType.number,
                        enabled: current.enabled,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    SizedBox(width: context.rSpacing(8)),
                    Expanded(
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.bgPrimary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                const Color(0xFF434A59).withValues(alpha: 0.6),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _customUnit,
                            dropdownColor: AppColors.bgCard,
                            isExpanded: true,
                            isDense: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppColors.textMuted,
                              size: 20,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.w600,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'Minutes',
                                child: Text('Minutes before'),
                              ),
                              DropdownMenuItem(
                                value: 'Hours',
                                child: Text('Hours before'),
                              ),
                              DropdownMenuItem(
                                value: 'Days',
                                child: Text('Days before'),
                              ),
                            ],
                            onChanged: current.enabled
                                ? (val) {
                                    if (val != null) {
                                      setState(() => _customUnit = val);
                                    }
                                  }
                                : null,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: context.rSpacing(8)),
                    SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        key: const ValueKey('add_custom_timing_button'),
                        onPressed: current.enabled ? _addCustomTiming : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF434A59),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          minimumSize: const Size(0, 44),
                          maximumSize: const Size(double.infinity, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          '+ Add',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: context.rSpacing(24)),

              // Section: Sound & Vibration Mode
              Text(
                'Sound & Vibration Mode',
                style: TextStyle(
                  color: AppColors.textWhite,
                  fontSize: context.rFont(13, min: 11, max: 15),
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: context.rSpacing(10)),

              _buildModeCard(
                mode: AlertSoundVibrationMode.soundAndVibrate,
                state: current,
              ),
              SizedBox(height: context.rSpacing(8)),
              _buildModeCard(
                mode: AlertSoundVibrationMode.soundOnly,
                state: current,
              ),
              SizedBox(height: context.rSpacing(8)),
              _buildModeCard(
                mode: AlertSoundVibrationMode.vibrationOnly,
                state: current,
              ),
              SizedBox(height: context.rSpacing(8)),
              _buildModeCard(
                mode: AlertSoundVibrationMode.silent,
                state: current,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubTab({
    required int index,
    required String title,
    required IconData icon,
  }) {
    final isSelected = _activeTabIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTabIndex = index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.bgPrimary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: isSelected
                ? Border.all(
                    color: const Color(0xFFFA6144).withValues(alpha: 0.7),
                    width: 1,
                  )
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? const Color(0xFFFF7D65)
                    : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                    fontSize: 12,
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

  Widget _buildTimingChip(String timing, _SubAlertState state) {
    final isSelected = state.selectedTimings.contains(timing);

    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Left selection tap area
            InkWell(
              onTap: state.enabled
                  ? () {
                      setState(() {
                        if (isSelected) {
                          if (state.selectedTimings.length > 1) {
                            state.selectedTimings.remove(timing);
                          }
                        } else {
                          state.selectedTimings.add(timing);
                        }
                      });
                    }
                  : null,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.only(
                  left: 12,
                  right: 4,
                  top: 7,
                  bottom: 7,
                ),
                child: Text(
                  timing,
                  style: TextStyle(
                    color: isSelected
                        ? const Color(0xFFFF7D65)
                        : (state.enabled
                            ? Colors.white70
                            : const Color(0xFF64748B)),
                    fontSize: context.rFont(12, min: 10.5, max: 13.5),
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            // Right dedicated delete tap area with clear hit target
            InkWell(
              key: ValueKey('delete_timing_$timing'),
              onTap: state.enabled
                  ? () {
                      setState(() {
                        state.availablePresets.remove(timing);
                        state.selectedTimings.remove(timing);
                        if (state.selectedTimings.isEmpty &&
                            state.availablePresets.isNotEmpty) {
                          state.selectedTimings
                              .add(state.availablePresets.first);
                        }
                      });
                    }
                  : null,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.only(
                  left: 4,
                  right: 8,
                  top: 6,
                  bottom: 6,
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFA6144).withValues(alpha: 0.35)
                        : const Color(0xFF64748B).withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.close_rounded,
                    size: 12,
                    color: isSelected
                        ? const Color(0xFFFF7D65)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeCard({
    required AlertSoundVibrationMode mode,
    required _SubAlertState state,
  }) {
    final isSelected = state.selectedMode == mode;
    const orangeColor = Color(0xFFFF7D65);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap:
            state.enabled ? () => setState(() => state.selectedMode = mode) : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.rSpacing(14),
            vertical: context.rSpacing(12),
          ),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF3B4353) : AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF525C70)
                  : const Color(0xFF434A59).withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isSelected
                      ? orangeColor.withValues(alpha: 0.2)
                      : const Color(0xFF334155).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  mode.icon,
                  size: 20,
                  color: isSelected ? orangeColor : const Color(0xFF94A3B8),
                ),
              ),
              SizedBox(width: context.rSpacing(12)),
              Expanded(
                child: Text(
                  mode.label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.rFont(13.5, min: 12, max: 15),
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? orangeColor : const Color(0xFF64748B),
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: isSelected
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: orangeColor,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
