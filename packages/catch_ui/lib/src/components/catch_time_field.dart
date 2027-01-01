import 'package:catch_ui/src/components/catch_adaptive_picker.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_picker_field.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// A time of day people pick: it shows the time and
/// opens the phone's own time picker, on [value] or else on [opensOn].
class CatchTimeField extends StatelessWidget with CatchOutlinedField {
  const CatchTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.opensOn = const TimeOfDay(hour: 19, minute: 0),
    this.help,
    this.error,
    this.optional = false,
  });

  final String label;
  final TimeOfDay? value;

  /// Null locks the field. It hears null only when an [optional] time is
  /// taken out.
  final ValueChanged<TimeOfDay?>? onChanged;

  /// The time an empty field's picker opens on.
  final TimeOfDay opensOn;
  final String? help;
  final String? error;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final onChanged = this.onChanged;
    return CatchPickerField(
      label: label,
      // The picker asks in these twelve hours too.
      text: value == null
          ? null
          : MaterialLocalizations.of(context).formatTimeOfDay(value),
      placeholder: CatchCopyScope.of(context).chooseTime,
      icon: CatchIcons.time,
      help: help,
      error: error,
      optional: optional,
      onClear: optional && onChanged != null ? () => onChanged(null) : null,
      onOpen: onChanged == null
          ? null
          : () async {
              final picked = await showCatchTimePicker(
                context: context,
                title: label,
                initialTime: value ?? opensOn,
              );
              if (picked == null || !context.mounted) return;
              if (picked != value) catchSelectionHaptic();
              onChanged(picked);
            },
    );
  }
}
