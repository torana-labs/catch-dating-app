import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a contract gives the same limits in plain numbers', () {
    final limits = CatchContractConstraints
        .createPrivateEventSetupCallablePayloadBasicsName
        .limits;
    expect(limits.required, isTrue);
    expect(limits.maxLength, 120);
    expect(
      CatchContractConstraints
          .updateEventCallablePayloadFieldsCapacityLimit
          .limits
          .max,
      1000,
    );
  });
}
