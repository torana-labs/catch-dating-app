import 'package:catch_ui/src/components/catch_adaptive_picker.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_picker_field.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// A day people pick: it shows the date as they say it and opens the phone's
/// own date picker.
///
/// Only the year, month and day of the dates count. The picker opens on
/// [value], else on [opensOn], else on the first day it allows.
class CatchDateField extends StatelessWidget with CatchOutlinedField {
  const CatchDateField({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
    this.opensOn,
    this.weekday = true,
    this.note,
    this.help,
    this.error,
    this.optional = false,
  });

  final String label;
  final DateTime? value;

  /// The earliest and the latest day that can be picked.
  final DateTime first;
  final DateTime last;

  /// Null locks the field. It hears null only when an [optional] date is
  /// taken out.
  final ValueChanged<DateTime?>? onChanged;

  /// The day an empty field's picker opens on.
  final DateTime? opensOn;

  /// Whether the box names the day of the week. A birthday leaves it out.
  final bool weekday;

  /// Follows the date in the box, such as how old someone is.
  final String? note;
  final String? help;
  final String? error;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final onChanged = this.onChanged;
    final copy = CatchCopyScope.of(context);
    return CatchPickerField(
      label: label,
      text: value == null
          ? null
          : [copy.date(value, weekday: weekday), ?note].join(' · '),
      placeholder: copy.chooseDate,
      icon: CatchIcons.date,
      help: help,
      error: error,
      optional: optional,
      onClear: optional && onChanged != null ? () => onChanged(null) : null,
      onOpen: onChanged == null
          ? null
          : () async {
              final start = value ?? opensOn ?? first;
              final picked = await showCatchDatePicker(
                context: context,
                title: label,
                // The phone's picker refuses a day outside its range.
                initialDate: start.isBefore(first)
                    ? first
                    : start.isAfter(last)
                    ? last
                    : start,
                firstDate: first,
                lastDate: last,
              );
              if (picked == null || !context.mounted) return;
              if (picked != value) catchSelectionHaptic();
              onChanged(picked);
            },
    );
  }
}
