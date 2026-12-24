import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';

/// The transfer methods guests use where [currency] is the money, in catalog
/// order. Empty for a currency no market uses, or a country with no named
/// method.
List<CatalogTransferRail> transferRailsForCurrency(String currency) {
  final countries = countriesForCurrency(currency);
  return [
    for (final rail in CatalogTransferRail.values)
      if (rail.countries.any(countries.contains)) rail,
  ];
}

/// The one transfer method guests use where [currency] is the money, or null
/// when there is none or a choice of several. The server picks the same way
/// when a payment names no method.
CatalogTransferRail? onlyTransferRailForCurrency(String currency) {
  final rails = transferRailsForCurrency(currency);
  return rails.length == 1 ? rails.single : null;
}
