import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_stepper_repeat_button.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:material_ui/material_ui.dart';

/// Bounded numeric adjustment with accelerated hold-to-repeat controls.
///
/// Numeric changes are clamped to the supplied limits.
class CatchStepper extends StatelessWidget implements CatchRowControl {
  const CatchStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.decreaseSemanticLabel,
    required this.increaseSemanticLabel,
    this.min,
    this.max,
    this.step = 1,
    this.unit,
    this.valueLabelBuilder,
    this.enabled = true,
  }) : assert(step > 0, 'CatchStepper requires a positive step.'),
       assert(min == null || max == null || min <= max);

  final num value;
  final ValueChanged<num>? onChanged;
  final num? min;
  final num? max;
  final num step;
  final String? unit;
  final String Function(num value)? valueLabelBuilder;
  final String decreaseSemanticLabel;
  final String increaseSemanticLabel;
  final bool enabled;

  void _step(num delta) {
    final next = _nextValue(delta);
    if (next != value) catchSelectionHaptic();
    onChanged!(next);
  }

  VoidCallback? get _decrease {
    if (!enabled) return null;
    if (onChanged == null || (min != null && value <= min!)) return null;
    return () => _step(-step);
  }

  VoidCallback? get _increase {
    if (!enabled) return null;
    if (onChanged == null || (max != null && value >= max!)) return null;
    return () => _step(step);
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final decrease = _decrease;
    final increase = _increase;
    final number = valueLabelBuilder?.call(value) ?? _formatNumber(value);
    final formatted = unit == null ? number : '$number $unit';
    // The circles end on the stepper's own edges, in line with what is above
    // and below it; the rest of each target runs inward.
    final gap =
        CatchFieldTokens.stepperGap -
        (CatchStepperRepeatButton.hitExtent -
            CatchFieldTokens.stepperVisualExtent);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Row(
        key: const ValueKey('catch-field-stepper'),
        mainAxisSize: MainAxisSize.min,
        children: [
          CatchStepperRepeatButton(
            icon: CatchIcons.remove,
            semanticLabel: decreaseSemanticLabel,
            enabled: decrease != null,
            onStep: () => decrease?.call(),
            visualAlignment: AlignmentDirectional.centerStart,
          ),
          SizedBox(width: math.max(0, gap)),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: CatchFieldTokens.stepperValueMinWidth,
            ),
            child: Text(
              formatted,
              key: const ValueKey('catch-field-stepper-value'),
              maxLines: 1,
              textAlign: TextAlign.center,
              style: CatchTextStyles.bodyInput(context, color: t.ink),
            ),
          ),
          SizedBox(width: math.max(0, gap)),
          CatchStepperRepeatButton(
            icon: CatchIcons.add,
            semanticLabel: increaseSemanticLabel,
            enabled: increase != null,
            onStep: () => increase?.call(),
            visualAlignment: AlignmentDirectional.centerEnd,
          ),
        ],
      ),
    );
  }

  String _formatNumber(num number) => number == number.roundToDouble()
      ? number.toInt().toString()
      : number.toString();

  num _nextValue(num delta) {
    num next = value + delta;
    if (next is double) {
      // Remove arithmetic noise at the precision supplied by the caller.
      // A fixed two-place rounding would silently change sub-cent steps.
      final valuePlaces = _decimalPlaces(value);
      final deltaPlaces = _decimalPlaces(delta);
      final places = valuePlaces > deltaPlaces ? valuePlaces : deltaPlaces;
      if (places <= 20) next = num.parse(next.toStringAsFixed(places));
    }
    if (min != null && next < min!) next = min!;
    if (max != null && next > max!) next = max!;
    return next;
  }

  int _decimalPlaces(num number) {
    final parts = number.toString().toLowerCase().split('e');
    final decimalPoint = parts.first.indexOf('.');
    final fraction = decimalPoint < 0
        ? 0
        : parts.first.length - decimalPoint - 1;
    final exponent = parts.length == 1 ? 0 : int.parse(parts.last);
    final places = fraction - exponent;
    return places < 0 ? 0 : places;
  }
}
