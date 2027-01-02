import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_payments/domain/payments_catalog.dart';

// Market gates from the catalogs, the Dart copy of the server's
// functions/src/platform/payments/paymentMarkets.ts. A check about where a provider
// works asks here, never compares a country or currency to a fixed one: the
// providers come from contracts/catalogs/payments.json (through the generated
// payments_catalog.dart) and the currencies from
// contracts/catalogs/markets.json (through catch_kernel's market catalog).

/// The providers that serve merchants in a country, in catalog order.
List<CatalogPaymentProvider> providersForCountry(String countryIsoCode) {
  final country = countryIsoCode.trim().toUpperCase();
  return [
    for (final provider in CatalogPaymentProvider.values)
      if (provider.countries.contains(country)) provider,
  ];
}

/// The countries with a market that price in a currency, in market catalog
/// order. Empty for a currency no market uses.
List<String> countriesForCurrency(String currency) {
  final code = currency.trim().toUpperCase();
  return {
    for (final market in defaultCityOptions)
      if (market.currencyCode == code) market.countryIsoCode,
  }.toList(growable: false);
}

/// The providers that serve merchants pricing in a currency, in catalog
/// order: those serving any of the currency's countries.
List<CatalogPaymentProvider> providersForCurrency(String currency) {
  final providers = {
    for (final country in countriesForCurrency(currency))
      ...providersForCountry(country),
  };
  return [
    for (final provider in CatalogPaymentProvider.values)
      if (providers.contains(provider)) provider,
  ];
}

/// The provider that carries Catch-collected money in a currency: the first
/// provider, in catalog order, that serves the currency's market and can
/// split a charge between Catch and the organizer. Null when none can, as
/// for a market served only by wallets that cannot split, or a currency no
/// market uses.
CatalogPaymentProvider? splitProviderForCurrency(String currency) {
  for (final provider in providersForCurrency(currency)) {
    if (provider.abilities.split) return provider;
  }
  return null;
}

/// The one catalog provider an organizer connects by signing in at the
/// provider and granting access (OAuth). Copy about that connection takes its
/// name from here. A second such provider fails this read, and its test, so
/// that copy has to start asking which one it is about.
final signInPaymentProvider = CatalogPaymentProvider.values.singleWhere(
  (provider) => provider.abilities.accountConnection == 'oauth',
);

/// Catch's own Stripe account: the legacy Catch-collected checkout, which
/// takes every currency that has no split provider of its own.
const legacyCatchCollectedProvider = CatalogPaymentProvider.stripe;

/// The provider Catch-collected money in a currency runs through, and so the
/// organizer's payout account for it: the currency's split provider, else
/// legacy Catch Stripe.
CatalogPaymentProvider catchCollectedProviderForCurrency(String currency) =>
    splitProviderForCurrency(currency) ?? legacyCatchCollectedProvider;

/// Whether a currency's Catch-collected checkout is legacy Catch Stripe,
/// rather than a split provider of the currency's own market.
bool usesLegacyCatchStripe(String currency) =>
    catchCollectedProviderForCurrency(currency) == legacyCatchCollectedProvider;

/// The providers an organizer pricing in a currency collects through: the
/// providers of the currency's market, or legacy Catch Stripe for a currency
/// no market uses. Any one of them, set up, lets the organizer take payment;
/// the first is the one to suggest. They come best fit first for
/// [organizerType], or in catalog order without one.
List<CatalogPaymentProvider> organizerProvidersForCurrency(
  String currency, {
  String? organizerType,
}) {
  final providers = providersForCurrency(currency);
  if (providers.isEmpty) return [legacyCatchCollectedProvider];
  return organizerType == null
      ? providers
      : rankProviders(providers, organizerType);
}

/// [providers], best fit first for what an [organizerType] usually charges
/// for: most formats fully supported, then fewest unsupported, then the order
/// given. A format's need is fully met by its first value, met with a
/// fallback by a later one (members who pay each period, refunds made by
/// hand), and unmet by none. A suggestion, never a restriction.
List<CatalogPaymentProvider> rankProviders(
  List<CatalogPaymentProvider> providers,
  String organizerType,
) {
  final formats = catalogFormatsByOrganizerType[organizerType] ?? const [];
  (int, int) fit(CatalogPaymentProvider provider) {
    var full = 0;
    var unsupported = 0;
    for (final format in formats) {
      final ranks = [
        for (final MapEntry(key: ability, value: values)
            in format.needs.entries)
          values.indexOf(provider.abilities.needed(ability) ?? ''),
      ];
      if (ranks.contains(-1)) {
        unsupported++;
      } else if (ranks.every((rank) => rank == 0)) {
        full++;
      }
    }
    return (full, unsupported);
  }

  final ranked = [
    for (final (order, provider) in providers.indexed)
      (provider: provider, fit: fit(provider), order: order),
  ];
  ranked.sort((a, b) {
    final full = b.fit.$1.compareTo(a.fit.$1);
    if (full != 0) return full;
    final unsupported = a.fit.$2.compareTo(b.fit.$2);
    return unsupported != 0 ? unsupported : a.order.compareTo(b.order);
  });
  return [for (final item in ranked) item.provider];
}

/// The providers an organizer pricing in a currency can take guest payment
/// through on Catch's own checkout, in catalog order: the providers of the
/// currency's market, with no legacy Catch Stripe fallback. Empty for a
/// currency no market uses, or a market no provider serves. Every catalog
/// provider supports tickets; the server still opens paid registration only
/// on a route it can prepare, so a provider listed here may have no route
/// yet (eSewa, #2716). Mirrors the website's
/// `organizerCheckoutProvidersForCurrency`
/// (website/src/features/organizers/model/paymentMarkets.ts).
List<CatalogPaymentProvider> organizerCheckoutProvidersForCurrency(
  String currency,
) => providersForCurrency(currency);

/// Whether paid registration in a currency can open on Catch's checkout:
/// some provider serves the currency's market.
bool opensOrganizerCheckout(String currency) =>
    organizerCheckoutProvidersForCurrency(currency).isNotEmpty;

/// Whether sales in [currency] carry a fee. Organizers in Nepal use the
/// product free for now, as the server's bills do
/// (functions/src/domain/payments/money/billSources.ts).
bool currencyHasSalesFee(String currency) => currency != 'NPR';
