import 'package:catch_kernel/country_markets.dart';
import 'package:catch_ui/catch_ui.dart';

/// The currency with [code] as a money field shows it, from the market
/// catalog. The box sets its own space after the sign, so the catalog's goes.
/// Rupees group the Indian way.
CatchCurrency fieldCurrency(String? code) {
  final currency = currencyDefinitionForCode(code);
  return CatchCurrency(
    code: currency.code,
    symbol: currency.symbol.trim(),
    decimals: currency.minorUnitExponent,
    lakhs: currency.code == 'INR',
  );
}
