import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive_context.dart';
import '../../../common_widgets/impal_date_picker_dialog.dart';
import '../../../common_widgets/impal_time_picker_dialog.dart';

/// Interactive dual-picker widget for selecting task submission date and time.
///
/// Features side-by-side recessed containers with tabular number rendering,
/// complying with AGENTS.md Section 1 & Section 3 requirements.
class SubmissionDeadlinePicker extends StatelessWidget {
  static final DateFormat _dateFormat = DateFormat('EEE dd MMM yyyy');
  final DateTime? selectedDate;
  final TimeOfDay? selectedTime;
  final ValueChanged<DateTime> onDateChanged;
  final ValueChanged<TimeOfDay> onTimeChanged;

  const SubmissionDeadlinePicker({
    super.key,
    required this.selectedDate,
    required this.selectedTime,
    required this.onDateChanged,
    required this.onTimeChanged,
  });

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showImpalDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      title: 'Select Submission Date',
    );
    if (picked != null) {
      onDateChanged(picked);
    }
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showImpalTimePicker(
      context: context,
      initialTime: selectedTime ?? const TimeOfDay(hour: 23, minute: 59),
      title: 'Select Submission Time',
    );
    if (picked != null) {
      onTimeChanged(picked);
    }
  }

  String _formatDate(DateTime date) {
    // Format: Sat 18 Oct 2026
    return _dateFormat.format(date);
  }

  String _formatTime(TimeOfDay time) {
    // Format: 23:59 WIB
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute WIB';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Submission Deadline',
          style: TextStyle(
            color: AppColors.textWhite,
            fontSize: context.rFont(13, min: 11, max: 15),
            fontFamily: 'Inter',
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: context.rSpacing(6)),
        Row(
          children: [
            // Date Picker Tile (full half-width, slim 38dp box)
            Expanded(
              child: _PickerTile(
                key: const ValueKey('deadline_date_picker_tile'),
                icon: Icons.calendar_today_outlined,
                text: selectedDate != null
                    ? _formatDate(selectedDate!)
                    : 'Select date...',
                isPlaceholder: selectedDate == null,
                onTap: () => _pickDate(context),
              ),
            ),
            SizedBox(width: context.rSpacing(8)),
            // Time Picker Tile (full half-width, slim 38dp box)
            Expanded(
              child: _PickerTile(
                key: const ValueKey('deadline_time_picker_tile'),
                icon: Icons.access_time_rounded,
                text: selectedTime != null
                    ? _formatTime(selectedTime!)
                    : 'Select time...',
                isPlaceholder: selectedTime == null,
                onTap: () => _pickTime(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isPlaceholder;
  final VoidCallback onTap;

  const _PickerTile({
    super.key,
    required this.icon,
    required this.text,
    this.isPlaceholder = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Container(
            height: 38,
            padding: EdgeInsets.symmetric(horizontal: context.rSpacing(10)),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: AppColors.borderSubtle,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: AppColors.textMuted,
                  size: context.rIcon(13.5),
                ),
                SizedBox(width: context.rSpacing(6)),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isPlaceholder
                          ? AppColors.textMuted
                          : AppColors.textWhite,
                      fontSize: context.rFont(11.5, min: 10.5, max: 13),
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
