import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/phone_countries.dart';
import 'package:test/test.dart';

void main() {
  test('every country with a dial code has a name, and only those', () {
    for (final language in countryNameLanguages) {
      final names = countryNamesIn(language);
      expect(names.keys.toSet(), countryDialCodes.keys.toSet());
      expect(names.values.toSet(), hasLength(names.length));
    }
    expect(
      countryDialCodes.values,
      everyElement(matches(RegExp(r'^\+[1-9]\d{0,3}$'))),
    );
  });

  test('the countries Outmore serves keep their dial codes', () {
    for (final market in supportedCountryMarkets) {
      expect(countryDialCodes[market.isoCode], market.dialCode);
      expect(countryNamesIn('en')[market.isoCode], market.label);
    }
  });

  test('a language without names yet reads in English', () {
    expect(countryNamesIn('hi')['IN'], 'India');
  });
}
