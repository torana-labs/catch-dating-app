import 'dart:convert';
import 'dart:io';

import 'package:catch_payments/domain/razorpay_market.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Razorpay serves the countries the payments catalog names', () {
    final catalog =
        jsonDecode(File('contracts/catalogs/payments.json').readAsStringSync())
            as Map<String, Object?>;
    final providers = catalog['providers']! as Map<String, Object?>;
    final razorpay = providers['razorpay']! as Map<String, Object?>;
    expect(
      razorpayCountries,
      (razorpay['countries']! as List<Object?>).cast<String>().toSet(),
    );
    expect(offersRazorpay('IN'), isTrue);
    expect(offersRazorpay('NP'), isFalse);
  });
}
