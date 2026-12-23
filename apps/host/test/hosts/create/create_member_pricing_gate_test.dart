import 'package:catch_host_app/create/create_step_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('member pricing shows wherever guests can pay on Catch checkout', () {
    for (final currency in ['INR', 'NPR', 'USD', 'AUD']) {
      expect(createShowsMemberPricing(currency), isTrue, reason: currency);
    }
  });

  test('member pricing stays hidden where no provider takes payment', () {
    expect(createShowsMemberPricing('EUR'), isFalse);
  });
}
