import 'package:catch_kernel/country_markets.dart';
import 'package:test/test.dart';

void main() {
  test('rupees group the Indian way', () {
    expect(formatMinorCurrency(95000), '₹950');
    expect(formatMinorCurrency(740000), '₹7,400');
    expect(formatMinorCurrency(16000000), '₹1,60,000');
    expect(formatMinorCurrency(-1234567800), '-₹1,23,45,678');
    expect(formatMinorCurrency(1234550), '₹12,345.50');
  });

  test('other currencies group in threes', () {
    expect(formatMinorCurrency(16000000, currencyCode: 'USD'), r'$160,000');
  });

  group('moneyFormatLocale', () {
    test('English readers of rupees group the Indian way', () {
      expect(moneyFormatLocale('en', 'INR'), 'en_IN');
      expect(moneyFormatLocale('en-GB', 'INR'), 'en_IN');
      expect(moneyFormatLocale('en_US', 'inr'), 'en_IN');
    });

    test('every other pairing keeps the reader locale', () {
      expect(moneyFormatLocale('en', 'NPR'), 'en');
      expect(moneyFormatLocale('en-AU', 'AUD'), 'en-AU');
      expect(moneyFormatLocale('hi', 'INR'), 'hi');
      expect(moneyFormatLocale('en', null), 'en');
    });
  });

  test('major units follow the currency minor unit', () {
    expect(currencyMajorUnits(14800000, 'INR'), 148000);
    expect(currencyMajorUnits(7075, 'NPR'), 70.75);
    expect(currencyMajorUnits(7075, 'USD'), 70.75);
  });
}
