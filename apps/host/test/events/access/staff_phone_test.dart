import 'package:catch_host_app/events/access/staff_phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a team member’s number is whole, with its country code once', () {
    for (final (dialCode, typed, whole) in [
      ('+91', '0000000000', '+910000000000'),
      ('+91', '910000000000', '+910000000000'),
      ('+1', '2125550100', '+12125550100'),
      ('+1', '12125550100', '+12125550100'),
      ('+91', '447700900123', null),
      ('+91', '', null),
    ]) {
      expect(
        staffPhoneNumber((dialCode: dialCode, number: typed)),
        whole,
        reason: '$dialCode $typed',
      );
    }
  });
}
