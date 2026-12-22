import {generatedWebsiteCountries} from "../../content/markets/generated/catalog";
import {generatedPaymentProviders} from "../../shared/payments/generated/paymentsCatalog";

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

/** The first provider for a currency that can split a payment, if any. */
export function splitProviderForCurrency(currency: string):
  PaymentProvider | null {
  return providersForCurrency(currency).find((id) =>
    generatedPaymentProviders[id].abilities.split) ?? null;
}

/**
 * Whether Catch-collected payments in a currency still go through legacy
 * Catch Stripe, because no split provider serves its market. Mirrors the
 * server's `usesLegacyCatchStripe` (functions/src/platform/paymentMarkets.ts).
 */
export function usesLegacyCatchStripe(currency: string): boolean {
  return (splitProviderForCurrency(currency) ?? "stripe") === "stripe";
}
