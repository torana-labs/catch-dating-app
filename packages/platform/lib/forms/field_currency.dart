import 'package:catch_kernel/country_markets.dart';
import 'package:catch_ui/catch_ui.dart';

/// The currency with [code] as a money field shows it, from the market
/// catalog. Rupees group the Indian way.
CatchCurrency fieldCurrency(String? code) {
  final currency = currencyDefinitionForCode(code);
  return CatchCurrency(
    code: currency.code,
    symbol: currency.symbol,
    decimals: currency.minorUnitExponent,
    lakhs: currency.code == 'INR',
  );
}
