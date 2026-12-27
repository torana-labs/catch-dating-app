import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a dial code starts on its own country, not on India', () {
    expect(countryIsoForDialCode('+91'), 'IN');
    expect(countryIsoForDialCode('+971'), 'AE');
    // Shared codes start on the most populous country.
    expect(countryIsoForDialCode('+44'), 'GB');
    expect(countryIsoForDialCode('+1'), 'US');
    expect(countryIsoForDialCode('+999'), isNull);
  });

  test('a saved number splits into its code and the rest', () {
    expect(splitPhoneNumber('+919800000003'), (
      dialCode: '+91',
      number: '9800000003',
    ));
    expect(splitPhoneNumber('+447400000003'), (
      dialCode: '+44',
      number: '7400000003',
    ));
    expect(splitPhoneNumber('+16845550100'), (
      dialCode: '+1684',
      number: '5550100',
    ));
  });

  test('a number with no country code is not split', () {
    expect(splitPhoneNumber('9800000003'), isNull);
    expect(splitPhoneNumber('+91 98000 00003'), isNull);
    expect(splitPhoneNumber(''), isNull);
  });
}
