import 'package:catch_ui/catch_ui.dart';

/// Turns a field's data contract into the plain limits a form gives its fields.
/// A form does this once per field, in the map it hands `CatchFormScope`.
extension CatchContractLimits on CatchContractFieldConstraints {
  CatchFieldLimits get limits => CatchFieldLimits(
    required: required,
    minLength: minLength,
    maxLength: maxLength,
    pattern: pattern,
    min: minimum,
    max: maximum,
    step: multipleOf,
  );
}
