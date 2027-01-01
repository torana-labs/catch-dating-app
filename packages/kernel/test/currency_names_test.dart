import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/currency_names.dart';
import 'package:test/test.dart';

void main() {
  test('every supported currency has a name, and only those', () {
    for (final language in currencyNameLanguages) {
      expect(currencyNamesIn(language).keys.toSet(), {
        for (final currency in supportedCurrencyDefinitions) currency.code,
      });
    }
    expect(currencyNamesIn('hi')['INR'], 'Indian Rupee');
  });
}
