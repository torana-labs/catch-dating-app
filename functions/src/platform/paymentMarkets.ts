import {canonicalMarkets, currencyForCountry} from
  "../locations/marketConfig";
import {paymentsCatalog} from "../shared/generated/paymentsCatalog";
import {providersForCountry, type PaymentProvider} from "./paymentsCatalog";

/**
 * Market gates from the catalogs. A check about where a provider works asks
 * here, never compares a country or currency to a fixed one: the providers
 * come from contracts/catalogs/payments.json (each provider's countries and
 * abilities) and the currencies from contracts/catalogs/markets.json.
 */

/** A country a provider charges in, with that country's currency. */
export interface ProviderMarket {currency: string; merchantCountry: string}

/**
 * The countries with a market that price in a currency, in market catalog
 * order. Empty for a currency no market uses.
 * @param {string} currency ISO 4217 code, any case.
 * @return {string[]} ISO 3166 country codes.
 */
export function countriesForCurrency(currency: string): string[] {
  const code = currency.toUpperCase();
  return [...new Set(canonicalMarkets
    .filter((market) => market.currencyCode === code)
    .map((market) => market.countryIsoCode))];
}

/**
 * The providers that serve merchants pricing in a currency, in catalog
 * order: those serving any of the currency's countries.
 * @param {string} currency ISO 4217 code, any case.
 * @return {PaymentProvider[]} The providers.
 */
export function providersForCurrency(currency: string): PaymentProvider[] {
  const providers = new Set(countriesForCurrency(currency)
    .flatMap((country) => providersForCountry(country)));
  return (Object.keys(paymentsCatalog.providers) as PaymentProvider[])
    .filter((id) => providers.has(id));
}

/**
 * The provider that carries Catch-collected money in a currency: the first
 * provider, in catalog order, that serves the currency's market and can
 * split a charge between Catch and the organizer. Null when none can, as
 * for a market served only by wallets that cannot split, or a currency no
 * market uses.
 * @param {string} currency ISO 4217 code, any case.
 * @return {PaymentProvider | null} The provider.
 */
export function splitProviderForCurrency(currency: string):
  PaymentProvider | null {
  return providersForCurrency(currency).find((id) =>
    paymentsCatalog.providers[id].abilities.split) ?? null;
}

/**
 * Catch's own Stripe account: the legacy Catch-collected checkout, which
 * takes every currency that has no split provider of its own.
 */
export const LEGACY_CATCH_COLLECTED_PROVIDER: PaymentProvider = "stripe";

/**
 * The provider Catch-collected money in a currency runs through, and so the
 * organizer's payout account for it: the currency's split provider, else
 * legacy Catch Stripe.
 * @param {string} currency ISO 4217 code, any case.
 * @return {PaymentProvider} The provider.
 */
export function catchCollectedProviderForCurrency(currency: string):
  PaymentProvider {
  return splitProviderForCurrency(currency) ??
    LEGACY_CATCH_COLLECTED_PROVIDER;
}

/**
 * Whether a currency's Catch-collected checkout is legacy Catch Stripe,
 * rather than a split provider of the currency's own market.
 * @param {string} currency ISO 4217 code, any case.
 * @return {boolean} True when legacy Catch Stripe takes the currency.
 */
export function usesLegacyCatchStripe(currency: string): boolean {
  return catchCollectedProviderForCurrency(currency) ===
    LEGACY_CATCH_COLLECTED_PROVIDER;
}

/**
 * The providers an organizer pricing in a currency collects through, in
 * catalog order: the providers of the currency's market, or legacy Catch
 * Stripe for a currency no market uses. Any one of them, set up, lets the
 * organizer take payment; the first is the one to suggest.
 * @param {string} currency ISO 4217 code, any case.
 * @return {PaymentProvider[]} At least one provider.
 */
export function organizerProvidersForCurrency(currency: string):
  PaymentProvider[] {
  const providers = providersForCurrency(currency);
  return providers.length > 0 ? providers :
    [LEGACY_CATCH_COLLECTED_PROVIDER];
}

/**
 * The markets a provider charges in: each country it serves that has a
 * market, with that country's currency, in catalog order.
 * @param {PaymentProvider} provider The provider.
 * @return {ProviderMarket[]} The markets.
 */
export function providerMarkets(provider: PaymentProvider): ProviderMarket[] {
  return (paymentsCatalog.providers[provider].countries as readonly string[])
    .flatMap((merchantCountry) => {
      const currency = currencyForCountry(merchantCountry);
      return currency ? [{currency, merchantCountry}] : [];
    });
}

/**
 * The one market of a provider that serves a single country, or null for a
 * provider serving several (or none with a market).
 * @param {PaymentProvider} provider The provider.
 * @return {ProviderMarket | null} The market.
 */
export function providerDomesticMarket(provider: PaymentProvider):
  ProviderMarket | null {
  const markets = providerMarkets(provider);
  return markets.length === 1 ? markets[0] : null;
}
