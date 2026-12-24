import {generatedCurrencies, generatedDefaultCountryIsoCode, generatedMarketCountries} from "./generated/marketCatalog";

/**
 * The currency the platform bills organizers in and keeps its books in: the
 * catalog's default country's. Organizer bills carry no currency of their
 * own, so they read in this one.
 */
export const homeCurrency: string = generatedMarketCountries
  .find((country) => country.isoCode === generatedDefaultCountryIsoCode)!.currencyCode;

/** A currency's symbol as the catalog writes it ("₹", "Rs "), or its code and a space. */
export function currencySymbol(currency: string): string {
  return generatedCurrencies.find((entry) => entry.code === currency)?.symbol ?? `${currency} `;
}

/** A currency's decimal places from the catalog; 2 for one it does not list. */
export function currencyExponent(currency: string): number {
  return generatedCurrencies.find((entry) => entry.code === currency)?.minorUnitExponent ?? 2;
}

function locale(currency: string): string {
  const market = generatedMarketCountries.find((country) => country.currencyCode === currency);
  return market ? market.locale : "en";
}

/**
 * An amount in a currency's minor units, with the catalog's symbol, decimal
 * places and the digit grouping of the market that uses it. Whole amounts
 * drop the decimals: "₹1,60,000", "Rs 499.50", and a real minus, "−₹38,500".
 * Mirrors the website's `formatMinorAmount` and the app's `formatMinorCurrency`.
 * @param amountMinor The amount in minor units (paise, cents).
 * @param currency The ISO 4217 code the amount is in.
 * @param options `whole` rounds to the major unit.
 */
export function formatMinorAmount(amountMinor: number, currency: string,
  options: {whole?: boolean} = {}): string {
  const factor = 10 ** currencyExponent(currency);
  const major = Math.abs(amountMinor) / factor;
  const fraction = options.whole || Math.abs(amountMinor) % factor === 0 ? 0 : currencyExponent(currency);
  const value = (options.whole ? Math.round(major) : major).toLocaleString(locale(currency), {
    minimumFractionDigits: fraction, maximumFractionDigits: fraction,
  });
  return `${amountMinor < 0 ? "−" : ""}${currencySymbol(currency)}${value}`;
}

/** A large home amount in the home market's own short words: "₹1.5L", "₹2Cr". */
export function formatCompactHomeAmount(amountMinor: number): string {
  const major = Math.abs(amountMinor) / 10 ** currencyExponent(homeCurrency);
  return `${amountMinor < 0 ? "−" : ""}${currencySymbol(homeCurrency)}` +
    new Intl.NumberFormat(locale(homeCurrency), {notation: "compact", maximumFractionDigits: 1}).format(major);
}

/** An amount in the home currency, as organizer bills and the platform's books read. */
export function formatHomeAmount(amountMinor: number, options: {whole?: boolean} = {}): string {
  return formatMinorAmount(amountMinor, homeCurrency, options);
}
