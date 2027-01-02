import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:flutter/foundation.dart';

/// What a typed value may be, in plain numbers. The caller works them out once,
/// from wherever its rules live, and gives them to a form's `CatchFormScope`.
@immutable
class CatchFieldLimits {
  const CatchFieldLimits({
    this.required = false,
    this.minLength,
    this.maxLength,
    this.pattern,
    this.min,
    this.max,
    this.step,
  });

  /// Whether a form with this field empty cannot be sent.
  final bool required;

  /// How many characters a text takes. Typing stops at [maxLength].
  final int? minLength;
  final int? maxLength;

  /// A regular expression the whole text answers to.
  final String? pattern;

  /// The bounds of a number, and what it is a multiple of.
  final num? min;
  final num? max;
  final num? step;

  /// The same limits for a field that is left out when it is empty. A contract
  /// only says what a value must be once it is sent.
  CatchFieldLimits get whenGiven => CatchFieldLimits(
    minLength: minLength,
    maxLength: maxLength,
    pattern: pattern,
    min: min,
    max: max,
    step: step,
  );

  /// The same limits for a field the page can't go on without, though a saved
  /// draft may hold it empty.
  CatchFieldLimits get needed => CatchFieldLimits(
    required: true,
    minLength: minLength,
    maxLength: maxLength,
    pattern: pattern,
    min: min,
    max: max,
    step: step,
  );

  /// The same limits as the field underneath reads them.
  CatchContractFieldConstraints get constraints =>
      CatchContractFieldConstraints(
        path: '',
        required: required,
        minLength: minLength,
        maxLength: maxLength,
        pattern: pattern,
        minimum: min,
        maximum: max,
        multipleOf: step,
      );

  @override
  bool operator ==(Object other) =>
      other is CatchFieldLimits &&
      other.required == required &&
      other.minLength == minLength &&
      other.maxLength == maxLength &&
      other.pattern == pattern &&
      other.min == min &&
      other.max == max &&
      other.step == step;

  @override
  int get hashCode =>
      Object.hash(required, minLength, maxLength, pattern, min, max, step);
}
