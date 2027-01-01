import 'package:catch_ui/src/components/catch_choice_field.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_selection_menu_item.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:material_ui/material_ui.dart';

/// A length of time people pick from [steps] that make sense for it.
///
/// It says each length in the largest unit that fits it whole: "1 day", never
/// "1440 min", and "90 min", never "1.5 hours". So the [label] names the thing,
/// such as "How long", and never a unit. [minutes] saved before that are not one
/// of the steps keep their place among them.
class CatchDurationField extends StatelessWidget with CatchOutlinedField {
  const CatchDurationField({
    super.key,
    required this.label,
    required this.minutes,
    required this.steps,
    required this.onChanged,
    this.help,
    this.error,
    this.optional = false,
  });

  final String label;
  final int? minutes;

  /// The lengths to pick from, in minutes.
  final List<int> steps;

  /// Null locks the field. It hears null only when an [optional] length is
  /// taken out.
  final ValueChanged<int?>? onChanged;
  final String? help;
  final String? error;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final say = CatchCopyScope.of(context).duration;
    final lengths = {...steps, ?minutes}.toList()..sort();
    return CatchChoiceField<int>(
      label: label,
      value: minutes,
      options: [
        for (final length in lengths)
          CatchSelectionMenuItem(
            value: length,
            label: say(Duration(minutes: length)),
          ),
      ],
      onChanged: onChanged,
      help: help,
      error: error,
      optional: optional,
    );
  }
}
