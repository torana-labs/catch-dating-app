import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/components/catch_stepper.dart';
import 'package:flutter/widgets.dart';

/// One number to set in a list, as a row that ends in a stepper: a team's
/// score, how long a round takes, how many seats.
///
/// A number on its own in a form is a `CatchStepperField`.
class CatchCountRow extends StatelessWidget implements CatchSettingsEntry {
  const CatchCountRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    required this.decreaseSemanticLabel,
    required this.increaseSemanticLabel,
    this.support,
    this.min,
    this.max,
    this.step = 1,
    this.valueLabelBuilder,
  });

  final String title;
  final num value;

  /// Null locks the stepper.
  final ValueChanged<num>? onChanged;

  /// What a screen reader calls the two buttons: "Take a point from Team 2".
  final String decreaseSemanticLabel;
  final String increaseSemanticLabel;

  /// What the number means. It wraps and is never cut.
  final String? support;
  final num? min;
  final num? max;
  final num step;

  /// The number as it reads in the row, such as "15 min".
  final String Function(num value)? valueLabelBuilder;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 12,
    meta: support,
    onTap: null,
    end: CatchRowEnd.control(
      CatchStepper(
        value: value,
        min: min,
        max: max,
        step: step,
        valueLabelBuilder: valueLabelBuilder,
        decreaseSemanticLabel: decreaseSemanticLabel,
        increaseSemanticLabel: increaseSemanticLabel,
        onChanged: onChanged,
      ),
    ),
  );
}
