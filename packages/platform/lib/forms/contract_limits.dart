import 'package:catch_platform/schema_contracts/contract_field_constraints.dart';
import 'package:catch_ui/catch_ui.dart';

/// Turns a field's data contract into the plain limits a form gives its fields.
/// A form does this once per field, in the map it hands `CatchFormScope`.
extension ContractLimits on CatchContractFieldConstraints {
  CatchFieldLimits get limits => CatchFieldLimits(
    required: required,
    minLength: minLength,
    maxLength: maxLength,
    pattern: pattern,
    min: minimum,
    max: maximum,
    step: multipleOf,
  );

  /// The limits of a range from this field up to [end], a field of its own.
  CatchFieldLimits upTo(CatchContractFieldConstraints end) => CatchFieldLimits(
    min: minimum,
    max: end.maximum,
    step: multipleOf ?? end.multipleOf,
  );
}
