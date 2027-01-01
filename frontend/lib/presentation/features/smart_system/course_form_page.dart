import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_context.dart';
import '../../common_widgets/desktop_mobile_form_popup.dart';
import '../../common_widgets/form_additional_details_section.dart';
import '../../common_widgets/pop_up_pemberitahuan.dart';
import 'models/course_rubric_model.dart';
import 'models/course_rubric_repository.dart';

class _ComponentDraftRow {
  final String? existingId;
  final TextEditingController nameController;
  final TextEditingController weightController;

  _ComponentDraftRow({
    this.existingId,
    String name = '',
    int? weightPercent,
  })  : nameController = TextEditingController(text: name),
        weightController = TextEditingController(
          text: weightPercent != null ? weightPercent.toString() : '',
        );

  void dispose() {
    nameController.dispose();
    weightController.dispose();
  }
}

/// Full-page Create / Edit Course & Grading Rubric form following
/// `.agents/rules/form_design_rules.md`.
///
/// Allows creating or editing a course AND all of its grading rubric
/// components (e.g. UTS, UAS, Quiz, Task) inline in one place.
class CourseFormPage extends StatefulWidget {
  final CourseRubricModel? existingCourse;

  const CourseFormPage({
    super.key,
    this.existingCourse,
  });

  bool get isEdit => existingCourse != null;

  @override
  State<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends State<CourseFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final CourseRubricRepository _repo = CourseRubricRepository();

  late final TextEditingController _nameController;
  late final TextEditingController _creditsController;
  late final List<_ComponentDraftRow> _componentRows;

  bool _showAdditionalDetails = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCourse;
    _nameController = TextEditingController(text: existing?.courseName ?? '');
    _creditsController = TextEditingController(
      text: existing != null ? existing.credits.toString() : '',
    );
    _showAdditionalDetails = existing != null && existing.credits != 3;

    if (existing != null && existing.components.isNotEmpty) {
      _componentRows = existing.components
          .map(
            (c) => _ComponentDraftRow(
              existingId: c.id,
              name: c.name,
              weightPercent: c.weightPercent,
            ),
          )
          .toList();
    } else {
      _componentRows = [_ComponentDraftRow()];
    }
    if (widget.existingCourse != null) {
      _initialFormSnapshot = _currentFormSnapshot();
    }
  }

  String? _initialFormSnapshot;

  String _currentFormSnapshot() {
    final rowsStr = _componentRows
        .map((r) =>
            '${r.existingId ?? ''}:${r.nameController.text.trim()}:${r.weightController.text.trim()}')
        .join(';');
    return [
      _nameController.text.trim(),
      _creditsController.text.trim(),
      rowsStr,
    ].join('|');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _creditsController.dispose();
    for (final row in _componentRows) {
      row.dispose();
    }
    super.dispose();
  }

  int get _totalWeight {
    int sum = 0;
    for (final row in _componentRows) {
      final w = int.tryParse(row.weightController.text.trim()) ?? 0;
      sum += w;
    }
    return sum;
  }

  void _addComponentRow({String presetName = ''}) {
    setState(() {
      _componentRows.add(_ComponentDraftRow(name: presetName));
    });
  }

  void _removeComponentRow(int index) {
    if (_componentRows.length <= 1) {
      _componentRows[0].nameController.clear();
      _componentRows[0].weightController.clear();
      setState(() {});
      return;
    }
    setState(() {
      final removed = _componentRows.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _submitForm() async {
    if (_isSubmitting) return;
    if (widget.existingCourse != null &&
        _initialFormSnapshot != null &&
        _currentFormSnapshot() == _initialFormSnapshot) {
      Navigator.of(context).pop();
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final total = _totalWeight;
    if (total > 100) {
      PopUpPemberitahuan.warning(
        context,
        title: 'Weight Exceeds 100%',
        message: 'Total grading component weight ($total%) cannot exceed 100%.',
      );
      return;
    }

    final validRows = <({String? existingId, String name, int weight})>[];
    for (final row in _componentRows) {
      final name = row.nameController.text.trim();
      final weightStr = row.weightController.text.trim();
      if (name.isEmpty && weightStr.isEmpty) continue;
      if (name.isEmpty || weightStr.isEmpty) {
        PopUpPemberitahuan.warning(
          context,
          title: 'Incomplete Component',
          message:
              'Please enter both component name and percentage for each row.',
        );
        return;
      }
      final weight = int.tryParse(weightStr) ?? 0;
      if (weight <= 0 || weight > 100) {
        PopUpPemberitahuan.warning(
          context,
          title: 'Invalid Percentage',
          message: 'Weight for "$name" must be between 1% and 100%.',
        );
        return;
      }
      validRows.add((
        existingId: row.existingId,
        name: name,
        weight: weight,
      ));
    }

    setState(() => _isSubmitting = true);

    final courseName = _nameController.text.trim();
    final courseCode = widget.existingCourse?.courseCode ?? '';
    final credits = (int.tryParse(_creditsController.text.trim()) ?? 3)
        .clamp(1, 8);

    try {
      String targetCourseId;
      if (widget.isEdit) {
        targetCourseId = widget.existingCourse!.id;
        final res = await _repo.updateCourse(
          courseId: targetCourseId,
          courseCode: courseCode,
          courseName: courseName,
          credits: credits,
        );
        if (!res.success) {
          if (mounted) {
            setState(() => _isSubmitting = false);
            PopUpPemberitahuan.error(
              context,
              title: 'Failed to Update Course',
              message: res.errorMessage ?? 'Could not update course.',
            );
          }
          return;
        }

        final existingIds =
            widget.existingCourse!.components.map((c) => c.id).toSet();
        final keptIds = validRows
            .where((r) => r.existingId != null)
            .map((r) => r.existingId!)
            .toSet();

        for (final removedId in existingIds.difference(keptIds)) {
          await _repo.deleteComponent(
            courseId: targetCourseId,
            componentId: removedId,
          );
        }

        for (final row in validRows) {
          if (row.existingId != null && existingIds.contains(row.existingId)) {
            await _repo.updateComponent(
              courseId: targetCourseId,
              componentId: row.existingId!,
              name: row.name,
              weightPercent: row.weight,
            );
          } else {
            await _repo.addComponent(
              courseId: targetCourseId,
              name: row.name,
              weightPercent: row.weight,
            );
          }
        }
      } else {
        final res = await _repo.addCourse(
          courseCode: courseCode,
          courseName: courseName,
          credits: credits,
          applyStandardPreset: false,
        );
        if (!res.success) {
          if (mounted) {
            setState(() => _isSubmitting = false);
            PopUpPemberitahuan.error(
              context,
              title: 'Failed to Create Course',
              message: res.errorMessage ?? 'Could not create course.',
            );
          }
          return;
        }
        targetCourseId = _repo.courses.first.id;
        for (final row in validRows) {
          await _repo.addComponent(
            courseId: targetCourseId,
            name: row.name,
            weightPercent: row.weight,
          );
        }
      }

      if (!mounted) return;
      PopUpPemberitahuan.show(
        context,
        title: widget.isEdit ? 'Course Updated' : 'Course Added',
        message: widget.isEdit
            ? '"$courseName" and its grading rubric have been updated.'
            : '"$courseName" has been added to Course Rubrics.',
        icon: Icons.school_rounded,
        iconBgColor: PopUpPemberitahuan.positiveColor,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        PopUpPemberitahuan.error(
          context,
          title: 'Save Failed',
          message: 'An unexpected error occurred while saving the course.',
        );
      }
    }
  }

  InputDecoration _fieldDecoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.bgCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFA6144)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFA6144), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _totalWeight;
    final totalColor = total == 100
        ? const Color(0xFF10B981)
        : ((total < 50 || total > 100)
            ? const Color(0xFFFA6144)
            : const Color(0xFFFBBF24));

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.rSpacing(20),
                  context.rSpacing(20),
                  context.rSpacing(20),
                  context.rSpacing(12),
                ),
                child: Row(
                  children: [
                    if (!DesktopMobileFormPopupScope.isPopupContext(
                        context)) ...[
                      Material(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        widget.isEdit ? 'Edit Course' : 'Create Course',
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
              ),

              // Scrollable Form Body
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    context.rSpacing(20),
                    context.rSpacing(12),
                    context.rSpacing(20),
                    context.rSpacing(24),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Course Name (Required)
                        const Text(
                          'Course Name',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey('course_form_name_input'),
                          controller: _nameController,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          decoration: _fieldDecoration('Enter course name...'),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter course name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // 2. Grading Components (Inline UTS, UAS, Quiz, etc.)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Grading Components',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: totalColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: totalColor.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                'Total: $total%',
                                style: TextStyle(
                                  color: totalColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        for (int i = 0; i < _componentRows.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.bgCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.borderSubtle),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey('course_component_name_$i'),
                                    controller:
                                        _componentRows[i].nameController,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Enter component name...',
                                      hintStyle: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 13.5,
                                      ),
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 13,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: AppColors.borderSubtle,
                                ),
                                SizedBox(
                                  width: 84,
                                  child: TextFormField(
                                    key: ValueKey('course_component_weight_$i'),
                                    controller:
                                        _componentRows[i].weightController,
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.right,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(3),
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Enter %...',
                                      hintStyle: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 12.5,
                                      ),
                                      suffixText: ' %',
                                      suffixStyle: TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 13,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: AppColors.borderSubtle,
                                ),
                                InkWell(
                                  key: ValueKey('course_component_remove_$i'),
                                  onTap: () => _removeComponentRow(i),
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(12),
                                  ),
                                  child: const SizedBox(
                                    width: 40,
                                    height: 46,
                                    child: Icon(
                                      Icons.close_rounded,
                                      color: AppColors.textMuted,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),

                        // Quick Add Component Button
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const ValueKey('course_add_component_btn'),
                            onTap: _addComponentRow,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.bgCard,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.borderSubtle,
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    color: AppColors.primary,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Add Component',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 13,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 3. Collapsible Additional Details (Credits)
                        FormAdditionalDetailsSection(
                          toggleKey:
                              const ValueKey('course_additional_details_toggle'),
                          isExpanded: _showAdditionalDetails,
                          onToggle: () => setState(
                            () => _showAdditionalDetails = !_showAdditionalDetails,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Credits (SKS)',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                key: const ValueKey(
                                  'course_form_credits_input',
                                ),
                                controller: _creditsController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(1),
                                ],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                decoration: _fieldDecoration('Enter credits...'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Sticky Submit Button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    key: const ValueKey('course_form_submit_btn'),
                    onPressed: _isSubmitting ? null : _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor:
                          AppColors.primary.withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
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
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Text(
                          widget.isEdit ? 'Save Changes' : 'Create Course',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w700,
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
    );
  }
}
