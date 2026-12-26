import {generatedWebsiteCountries} from "../../../content/markets/generated/catalog";
import {generatedPaymentProviders} from "../../../shared/payments/generated/paymentsCatalog";

/** A payment provider id from the payments catalog. */
export type PaymentProvider = keyof typeof generatedPaymentProviders;

const providerIds = Object.keys(generatedPaymentProviders) as PaymentProvider[];

/** The market countries that price in a currency (any case). */
export function countriesForCurrency(currency: string): string[] {
  const code = currency.trim().toUpperCase();
  return [...new Set(generatedWebsiteCountries
    .filter((country) => country.currencyCode === code)
    .map((country) => country.isoCode))];
}

/** The providers serving a currency's countries, in catalog order. */
export function providersForCurrency(currency: string): PaymentProvider[] {
  const countries = new Set(countriesForCurrency(currency));
  return providerIds.filter((id) =>
    (generatedPaymentProviders[id].countries as readonly string[])
      .some((country) => countries.has(country)));
}

/**
 * The providers an organizer pricing in a currency can take guest payment
 * through on Catch's own checkout: the providers of the currency's market,
 * with no legacy Catch Stripe fallback. Empty for a currency no market uses,
 * or a market no provider serves. Every catalog provider supports tickets,
 * and the server still opens paid registration only on a ready route.
 * Mirrors the Host's `organizerCheckoutProvidersForCurrency`
 * (packages/catch_payments/lib/domain/payment_markets.dart).
 */
export function organizerCheckoutProvidersForCurrency(currency: string):
  PaymentProvider[] {
  return providersForCurrency(currency);
}

/** Whether paid registration in a currency can open on Catch's checkout. */
export function opensOrganizerCheckout(currency: string): boolean {
  return organizerCheckoutProvidersForCurrency(currency).length > 0;
}
