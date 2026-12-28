import 'dart:convert';

import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

// The answers functions/src/platform/payments/paymentMarkets.test.ts holds the server
// to, so Dart and the server agree for every market and for Great Britain,
// which has no market.

const razorpay = CatalogPaymentProvider.razorpay;
const stripe = CatalogPaymentProvider.stripe;
const khalti = CatalogPaymentProvider.khalti;
const esewa = CatalogPaymentProvider.esewa;

void main() {
  test('the Dart providers are the payments catalog providers', () {
    final catalog =
        jsonDecode(
              repoFile('contracts/catalogs/payments.json').readAsStringSync(),
            )
            as Map<String, Object?>;
    final providers = catalog['providers']! as Map<String, Object?>;
    expect(
      CatalogPaymentProvider.values.map((provider) => provider.name),
      providers.keys,
    );
    for (final provider in CatalogPaymentProvider.values) {
      final entry = providers[provider.name]! as Map<String, Object?>;
      final abilities = entry['abilities']! as Map<String, Object?>;
      expect(provider.label, entry['label'], reason: provider.name);
      expect(provider.countries, entry['countries'], reason: provider.name);
      expect(provider.abilities.split, abilities['split']);
      expect(
        provider.abilities.minimumAmountMinor,
        abilities['minimumAmountMinor'],
      );
    }
  });

  test('one provider connects by sign-in', () {
    expect(signInPaymentProvider, razorpay);
  });

  test("each market's providers come from the payments catalog", () {
    Map<String, Object?> byCurrency(String currency) {
      return {
        'providers': providersForCurrency(currency),
        'split': splitProviderForCurrency(currency),
        'legacyStripe': usesLegacyCatchStripe(currency),
      };
    }

    expect(byCurrency('INR'), {
      'providers': [razorpay],
      'split': razorpay,
      'legacyStripe': false,
    });
    expect(byCurrency('NPR'), {
      'providers': [khalti, esewa],
      'split': null,
      'legacyStripe': true,
    });
    expect(byCurrency('USD'), {
      'providers': [stripe],
      'split': stripe,
      'legacyStripe': true,
    });
    expect(byCurrency('AUD'), {
      'providers': [stripe],
      'split': stripe,
      'legacyStripe': true,
    });
    // Great Britain has no market, so no provider serves its currency.
    expect(byCurrency('GBP'), {
      'providers': <CatalogPaymentProvider>[],
      'split': null,
      'legacyStripe': true,
    });
    expect(legacyCatchCollectedProvider, stripe);
  });

  test('the market gates answer as the hard-coded checks did', () {
    for (final currency in [
      ...{for (final market in defaultCityOptions) market.currencyCode},
      'GBP',
      'inr',
      'usd',
    ]) {
      final upper = currency.toUpperCase();
      expect(!usesLegacyCatchStripe(upper), upper == 'INR', reason: currency);
      expect(
        catchCollectedProviderForCurrency(currency),
        upper == 'INR' ? razorpay : stripe,
        reason: currency,
      );
    }
  });

  test('a currency maps to the countries whose markets use it', () {
    expect(countriesForCurrency('inr'), ['IN']);
    expect(countriesForCurrency('NPR'), ['NP']);
    expect(countriesForCurrency('GBP'), isEmpty);
    for (final market in defaultCityOptions) {
      expect(
        countriesForCurrency(market.currencyCode),
        contains(market.countryIsoCode),
        reason: market.marketId,
      );
    }
  });

  test("an organizer collects through its market's providers", () {
    expect(organizerProvidersForCurrency('INR'), [razorpay]);
    expect(organizerProvidersForCurrency('npr'), [khalti, esewa]);
    expect(organizerProvidersForCurrency('USD'), [stripe]);
    expect(organizerProvidersForCurrency('AUD'), [stripe]);
    // A currency no market uses falls to legacy Catch Stripe, as before.
    expect(organizerProvidersForCurrency('GBP'), [
      legacyCatchCollectedProvider,
    ]);
    for (final market in defaultCityOptions) {
      expect(
        organizerProvidersForCurrency(market.currencyCode),
        isNotEmpty,
        reason: market.marketId,
      );
    }
  });

  test("organizer checkout opens only where the currency's market has a "
      'provider', () {
    expect(organizerCheckoutProvidersForCurrency('INR'), [razorpay]);
    expect(organizerCheckoutProvidersForCurrency('npr'), [khalti, esewa]);
    expect(organizerCheckoutProvidersForCurrency('USD'), [stripe]);
    expect(organizerCheckoutProvidersForCurrency('AUD'), [stripe]);
    // No legacy Catch Stripe fallback for a currency no market uses.
    expect(organizerCheckoutProvidersForCurrency('GBP'), isEmpty);
    const opens = {
      'INR': true,
      'NPR': true,
      'AUD': true,
      'USD': true,
      'GBP': false,
      'XYZ': false,
    };
    for (final MapEntry(key: currency, value: open) in opens.entries) {
      expect(opensOrganizerCheckout(currency), open, reason: currency);
    }
    for (final market in defaultCityOptions) {
      expect(
        opensOrganizerCheckout(market.currencyCode),
        isTrue,
        reason: market.marketId,
      );
    }
  });

  test('a country offers the providers that serve it', () {
    expect(providersForCountry('IN'), [razorpay]);
    expect(providersForCountry('NP'), [khalti, esewa]);
    expect(providersForCountry('US'), [stripe]);
    expect(providersForCountry('AU'), [stripe]);
    expect(providersForCountry('GB'), isEmpty);
  });

  test('the provider that suits what an organizer charges for comes first', () {
    final cases =
        (contractSchemaAt('parity/provider_ranking_cases.json')['cases']!
                as List)
            .cast<Map<String, Object?>>();
    expect(cases, isNotEmpty);
    for (final item in cases) {
      expect(
        rankProviders([
          for (final name in item['offered']! as List)
            CatalogPaymentProvider.values.byName(name as String),
        ], item['organizerType']! as String).map((provider) => provider.name),
        item['ranked'],
        reason: item['why']! as String,
      );
    }
    // A type the catalog does not know keeps the catalog's order.
    expect(organizerProvidersForCurrency('NPR', organizerType: 'other'), [
      khalti,
      esewa,
    ]);
  });
}
