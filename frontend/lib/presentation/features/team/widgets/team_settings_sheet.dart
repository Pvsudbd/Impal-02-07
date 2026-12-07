import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/desktop_mobile_form_popup.dart';
import '../../../common_widgets/form_additional_details_section.dart';
import '../../../common_widgets/impal_dropdown_field.dart';
import '../../../common_widgets/impal_motion_bottom_sheet.dart';
import '../../../common_widgets/pop_up_pemberitahuan.dart';
import '../../schedule/pop_up_konfirmasi_delete.dart';
import '../../smart_system/models/course_rubric_model.dart';
import '../../smart_system/models/course_rubric_repository.dart';
import '../models/team_repository.dart';

/// Drop-bottom sheet displaying group settings & configuration when tapping the
/// team name in the Dashboard Team header.
///
/// Follows `bottom_sheet_rules.md` (`showImpalModalBottomSheet` with Point Snap,
/// Rubber-Band overscroll, Drag-to-Close) and `form_design_rules.md`.
class TeamSettingsBottomSheet extends StatefulWidget {
  final String teamLookupKey;
  final String teamName;
  final String inviteCode;
  final String initialDescription;
  final bool isLeader;
  final int memberCount;
  final ScrollController? scrollController;
  final GlobalKey? primarySectionKey;
  final GlobalKey? additionalSectionKey;
  final GlobalKey? stickyFooterKey;
  final ValueNotifier<int?>? snapToSectionNotifier;
  final ValueChanged<({String name, String description})>? onGroupUpdated;
  final VoidCallback? onOpenMembers;
  final VoidCallback? onGroupExited;

  const TeamSettingsBottomSheet({
    super.key,
    required this.teamLookupKey,
    required this.teamName,
    required this.inviteCode,
    this.initialDescription = '',
    required this.isLeader,
    this.memberCount = 1,
    this.scrollController,
    this.primarySectionKey,
    this.additionalSectionKey,
    this.stickyFooterKey,
    this.snapToSectionNotifier,
    this.onGroupUpdated,
    this.onOpenMembers,
    this.onGroupExited,
  });

  static Future<void> show(
    BuildContext context, {
    required String teamLookupKey,
    required String teamName,
    required String inviteCode,
    String initialDescription = '',
    required bool isLeader,
    int memberCount = 1,
    ValueChanged<({String name, String description})>? onGroupUpdated,
    VoidCallback? onOpenMembers,
    VoidCallback? onGroupExited,
  }) {
    if (context.isDesktop) {
      return showDesktopMobileFormPopup<void>(
        context,
        width: 560.0,
        height: 620.0,
        maxHeightFactor: 0.90,
        child: Material(
          type: MaterialType.transparency,
          child: TeamSettingsBottomSheet(
            teamLookupKey: teamLookupKey,
            teamName: teamName,
            inviteCode: inviteCode,
            initialDescription: initialDescription,
            isLeader: isLeader,
            memberCount: memberCount,
            onGroupUpdated: onGroupUpdated,
            onOpenMembers: onOpenMembers,
            onGroupExited: onGroupExited,
          ),
        ),
      );
    }

    final primarySectionKey = GlobalKey();
    final additionalSectionKey = GlobalKey();
    final stickyFooterKey = GlobalKey();
    final snapNotifier = ValueNotifier<int?>(null);

    return showImpalModalBottomSheet<void>(
      context: context,
      sheetKey: const ValueKey('mobile_team_settings_sheet'),
      initialChildSize: 0.60,
      maxChildSize: 0.90,
      snapSizes: const [0.48, 0.68, 0.90],
      snapSectionKeys: [primarySectionKey, additionalSectionKey],
      initialSnapSectionIndex: 0,
      stickyFooterKey: stickyFooterKey,
      snapToSectionNotifier: snapNotifier,
      builder: (ctx, scrollController) => TeamSettingsBottomSheet(
        teamLookupKey: teamLookupKey,
        teamName: teamName,
        inviteCode: inviteCode,
        initialDescription: initialDescription,
        isLeader: isLeader,
        memberCount: memberCount,
        scrollController: scrollController,
        primarySectionKey: primarySectionKey,
        additionalSectionKey: additionalSectionKey,
        stickyFooterKey: stickyFooterKey,
        snapToSectionNotifier: snapNotifier,
        onGroupUpdated: onGroupUpdated,
        onOpenMembers: onOpenMembers,
        onGroupExited: onGroupExited,
      ),
    ).whenComplete(snapNotifier.dispose);
  }

  @override
  State<TeamSettingsBottomSheet> createState() =>
      _TeamSettingsBottomSheetState();
}

class _TeamSettingsBottomSheetState extends State<TeamSettingsBottomSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  String? _initialCourseId;
  String? _selectedCourseId;
  bool _showAdditionalDetails = false;
  bool _isSavingInfo = false;
  bool _isDangerSubmitting = false;

  @override
  void initState() {
    super.initState();
    CourseRubricRepository().init();
    _nameController = TextEditingController(text: widget.teamName);
    _descController = TextEditingController(text: widget.initialDescription);
    final linked = CourseRubricRepository().getLinkedRubricForTeam(
      teamId: widget.teamLookupKey,
      teamName: widget.teamName,
    );
    _initialCourseId = linked?.course.id;
    _selectedCourseId = _initialCourseId;
    if (linked == null) {
      TeamRepository().fetchGroupMembers(widget.teamLookupKey).then((_) {
        if (!mounted) return;
        final refreshed = CourseRubricRepository().getLinkedRubricForTeam(
          teamId: widget.teamLookupKey,
          teamName: widget.teamName,
        );
        if (refreshed != null && _selectedCourseId == null) {
          setState(() {
            _initialCourseId = refreshed.course.id;
            _selectedCourseId = refreshed.course.id;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _saveGroupInfo() async {
    if (_isSavingInfo) return;
    FocusScope.of(context).unfocus();
    final newName = _nameController.text.trim();
    final newDesc = _descController.text.trim();
    if (newName.isEmpty) {
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Team Name Required',
        message: 'Please enter a valid team name.',
      );
      return;
    }

    final hasChanged = newName != widget.teamName.trim() ||
        newDesc != widget.initialDescription.trim() ||
        _selectedCourseId != _initialCourseId;
    if (!hasChanged) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _isSavingInfo = true);
    final res = await TeamRepository().updateGroupInfoApi(
      teamCodeOrId: widget.teamLookupKey,
      groupName: newName,
      description: newDesc,
    );

    if (!mounted) return;
    if (res['status'] != 'success') {
      setState(() => _isSavingInfo = false);
      PopUpPemberitahuan.teamWarning(
        context,
        title: 'Update Failed',
        message: res['message']?.toString() ?? 'Could not update team info.',
      );
      return;
    }

    if (_selectedCourseId != _initialCourseId) {
      final rubricRepo = CourseRubricRepository();
      if (_selectedCourseId == null) {
        await rubricRepo.clearTeamAssignment(
          teamId: widget.teamLookupKey,
          teamName: newName,
        );
      } else {
        final course = rubricRepo.getCourseById(_selectedCourseId) ??
            rubricRepo
                .getLinkedRubricForTeam(
                  teamId: widget.teamLookupKey,
                  teamName: newName,
                )
                ?.course;
        if (course != null) {
          final compId = course.components.isNotEmpty
              ? course.components.first.id
              : CourseRubricModel.defaultPresetComponents(course.id).first.id;
          await rubricRepo.assignComponentToTeam(
            courseId: course.id,
            componentId: compId,
            teamId: widget.teamLookupKey,
            teamName: newName,
          );
        }
      }
    }

    if (!mounted) return;
    setState(() => _isSavingInfo = false);
    widget.onGroupUpdated?.call((name: newName, description: newDesc));
    Navigator.of(context).pop();
    PopUpPemberitahuan.show(
      context,
      title: 'Team Settings Updated',
      message: 'Team settings have been saved.',
      icon: Icons.check_circle_rounded,
      iconBgColor: PopUpPemberitahuan.positiveColor,
    );
  }

  Future<void> _copyInviteCode() async {
    final code = widget.inviteCode.trim();
    if (code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    PopUpPemberitahuan.show(
      context,
      title: 'Invite Code Copied',
      message: 'Code "$code" copied to clipboard.',
      icon: Icons.copy_rounded,
      iconBgColor: PopUpPemberitahuan.positiveColor,
    );
  }

  Future<void> _handleDangerAction() async {
    if (_isDangerSubmitting) return;
    FocusScope.of(context).unfocus();
    final isDisband = widget.isLeader;
    final confirmed = await PopUpKonfirmasiDelete.show(
      context,
      title: isDisband ? 'Disband Team?' : 'Leave Team?',
      message: isDisband
          ? 'This will permanently delete "${_nameController.text.trim()}" along with its tasks, milestones, and meetings.'
          : 'You will no longer have access to "${_nameController.text.trim()}" unless invited again.',
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isDangerSubmitting = true);

    final res = isDisband
        ? await TeamRepository().disbandGroupApi(widget.teamLookupKey)
        : await TeamRepository().leaveGroupApi(widget.teamLookupKey);

    if (!mounted) return;
    setState(() => _isDangerSubmitting = false);

    if (res['status'] == 'success') {
      Navigator.of(context).pop();
      PopUpPemberitahuan.show(
        context,
        title: isDisband ? 'Team Disbanded' : 'Left Team',
        message: isDisband
            ? 'The team has been permanently deleted.'
            : 'You have left the team.',
        icon: Icons.check_circle_rounded,
        iconBgColor: PopUpPemberitahuan.positiveColor,
      );
      widget.onGroupExited?.call();
    } else {
      PopUpPemberitahuan.teamWarning(
        context,
        title: isDisband ? 'Disband Failed' : 'Leave Failed',
        message: res['message']?.toString() ?? 'Action failed.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktopPopup = DesktopMobileFormPopupScope.isPopupContext(context);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        mainAxisSize: isDesktopPopup ? MainAxisSize.max : MainAxisSize.min,
        children: [
          // Header (Title only)
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.rSpacing(20),
              isDesktopPopup ? context.rSpacing(20) : 0,
              context.rSpacing(isDesktopPopup ? 20 : 12),
              context.rSpacing(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Team Settings',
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
                if (isDesktopPopup)
                  const DesktopPopupCloseButton(
                    key: ValueKey('group_settings_close_btn'),
                  )
                else
                  IconButton(
                    key: const ValueKey('group_settings_close_btn'),
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),

          // Scrollable Form Body (Canonical Form Order)
          Flexible(
            fit: isDesktopPopup ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              controller: widget.scrollController,
              padding: EdgeInsets.fromLTRB(
                context.rSpacing(20),
                context.rSpacing(12),
                context.rSpacing(20),
                context.rSpacing(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: widget.primarySectionKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 1. Team Name
                        _buildSectionLabel(context, 'Team Name'),
                        SizedBox(height: context.rSpacing(6)),
                        TextField(
                          key: const ValueKey('group_settings_name_input'),
                          controller: _nameController,
                          enabled: !_isSavingInfo,
                          maxLength: 100,
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontSize: context.rFont(13.5, min: 12, max: 15),
                            fontFamily: 'Inter',
                          ),
                          decoration:
                              _inputDecoration(hint: 'Enter team name...'),
                        ),
                        SizedBox(height: context.rSpacing(14)),

                        // 2. Team Invite Code (exact same height & padding as Team Name)
                        if (widget.inviteCode.trim().isNotEmpty) ...[
                          _buildSectionLabel(context, 'Team Invite Code'),
                          SizedBox(height: context.rSpacing(6)),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.bgPrimary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.inviteCode.trim(),
                                    style: TextStyle(
                                      color: AppColors.textWhite,
                                      fontSize:
                                          context.rFont(13.5, min: 12, max: 15),
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.2,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                InkWell(
                                  key: const ValueKey(
                                      'group_settings_copy_code_btn'),
                                  onTap: _copyInviteCode,
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.copy_rounded,
                                          size: context.rIcon(15),
                                          color: AppColors.primaryAccent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Copy',
                                          style: TextStyle(
                                            color: AppColors.primaryAccent,
                                            fontSize: context.rFont(12.5,
                                                min: 11, max: 14),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: context.rSpacing(14)),
                        ],
                      ],
                    ),
                  ),

                  // 3. Optional Fields inside FormAdditionalDetailsSection (collapsed by default)
                  Container(
                    key: widget.additionalSectionKey,
                    child: ListenableBuilder(
                      listenable: CourseRubricRepository(),
                      builder: (context, _) {
                        final linked =
                            CourseRubricRepository().getLinkedRubricForTeam(
                          teamId: widget.teamLookupKey,
                          teamName: _nameController.text.trim(),
                        );
                        final baseCourses = CourseRubricRepository().courses;
                        final courses = (linked != null &&
                                !baseCourses
                                    .any((c) => c.id == linked.course.id))
                            ? [linked.course, ...baseCourses]
                            : baseCourses;
                        final effectiveSelectedId =
                            _selectedCourseId ?? linked?.course.id;
                        final validSelectedId = courses
                                .any((c) => c.id == effectiveSelectedId)
                            ? effectiveSelectedId
                            : null;
                        final summaryParts = <String>[
                          if (validSelectedId != null) 'Rubric',
                          if (_descController.text.trim().isNotEmpty)
                            'Description',
                        ];

                        return FormAdditionalDetailsSection(
                          toggleKey: const ValueKey(
                              'group_settings_additional_details_toggle'),
                          isExpanded: _showAdditionalDetails,
                          onToggle: () {
                            final next = !_showAdditionalDetails;
                            setState(() => _showAdditionalDetails = next);
                            if (next) {
                              widget.snapToSectionNotifier?.value = 1;
                            } else {
                              widget.snapToSectionNotifier?.value = 0;
                            }
                          },
                          summaryParts: summaryParts,
                          titleFontSize:
                              context.rFont(13, min: 11.5, max: 14.5),
                          subtitleFontSize: context.rFont(11, min: 10, max: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 12),
                              _buildSectionLabel(
                                context,
                                'Course Grading Rubric (Optional)',
                              ),
                              SizedBox(height: context.rSpacing(6)),
                              ImpalDropdownField<String?>(
                                key: const ValueKey(
                                    'group_settings_rubric_dropdown'),
                                value: validSelectedId,
                                headerColor: AppColors.bgPrimary,
                                hintText: 'No Linked Course Rubric',
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('No Linked Course Rubric'),
                                  ),
                                  ...courses.map(
                                    (c) => DropdownMenuItem<String?>(
                                      value: c.id,
                                      child: Text(
                                        c.displayLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedCourseId = val);
                                },
                              ),
                              SizedBox(height: context.rSpacing(14)),

                              // Description ALWAYS last inside Additional Details
                              _buildSectionLabel(
                                context,
                                'Description (Optional)',
                              ),
                              SizedBox(height: context.rSpacing(6)),
                              TextField(
                                key: const ValueKey('group_settings_desc_input'),
                                controller: _descController,
                                enabled: !_isSavingInfo,
                                maxLines: 2,
                                maxLength: 240,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  color: AppColors.textWhite,
                                  fontSize:
                                      context.rFont(13.5, min: 12, max: 15),
                                  fontFamily: 'Inter',
                                ),
                                decoration: _inputDecoration(
                                  hint: 'Add team description...',
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sticky Footer Actions (Disband/Leave on left, Save Changes on right)
          Container(
            key: widget.stickyFooterKey,
            padding: EdgeInsets.fromLTRB(
              context.rSpacing(20),
              context.rSpacing(12),
              context.rSpacing(20),
              context.rSpacing(20) + MediaQuery.viewPaddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF282D37),
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle, width: 1),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    key: const ValueKey('group_settings_danger_btn'),
                    onPressed:
                        _isDangerSubmitting ? null : _handleDangerAction,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text(
                      widget.isLeader ? 'Disband' : 'Leave',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      key: const ValueKey('group_settings_save_info_btn'),
                      onPressed: _isSavingInfo ? null : _saveGroupInfo,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isSavingInfo) ...[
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
                          const Text(
                            'Save Changes',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(BuildContext context, String label) {
    return Text(
      label,
      style: TextStyle(
        color: AppColors.textMuted,
        fontSize: context.rFont(13, min: 11, max: 15),
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.textMuted,
        fontSize: context.rFont(13.5, min: 12, max: 15),
        fontFamily: 'Inter',
      ),
      counterText: '',
      filled: true,
      fillColor: AppColors.bgPrimary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primaryAccent),
      ),
    );
  }
}
