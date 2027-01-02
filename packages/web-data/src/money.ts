import {currencies, currencyLocales, defaultCurrencyCode} from "./generated/currencies.ts";

/**
 * The currency the platform bills organizers in and keeps its books in: the
 * catalog's default country's. Organizer bills carry no currency of their
 * own, so they read in this one.
 */
export const homeCurrency: string = defaultCurrencyCode;

/** A currency's symbol as the catalog writes it ("₹", "Rs "), or its code and a space. */
export function currencySymbol(currency: string): string {
  return currencies.find((entry) => entry.code === currency)?.symbol ?? `${currency} `;
}

/** A currency's decimal places from the catalog; 2 for one it does not list. */
export function currencyExponent(currency: string): number {
  return currencies.find((entry) => entry.code === currency)?.minorUnitExponent ?? 2;
}

const localeOf = (currency: string): string => currencyLocales[currency] ?? "en";
/** What a money field needs of a currency: its sign, its decimals, and whether its market groups digits as 1,48,000. */
export function fieldCurrency(currency: string): {symbol: string; decimals: number; lakhs: boolean} {
  return {symbol: currencySymbol(currency), decimals: currencyExponent(currency),
    lakhs: (1_234_567).toLocaleString(localeOf(currency)).startsWith("12,")};
}
const factorOf = (currency: string): number => 10 ** currencyExponent(currency);
/** A real minus, as the books and refunds print it. */
const signOf = (amount: number): string => (amount < 0 ? "−" : "");

/**
 * An amount in a currency's minor units (paise, cents), with the catalog's
 * symbol, decimal places and the digit grouping of the market that uses it.
 * Whole amounts drop the decimals: "₹1,60,000", "Rs 499.50", "¥500", and a
 * real minus, "−₹38,500". `whole` rounds to the major unit. Mirrors
 * `formatMinorCurrency` in the apps.
 */
export function formatMinorAmount(amountMinor: number, currency: string, options: {whole?: boolean} = {}): string {
  const factor = factorOf(currency);
  const major = Math.abs(amountMinor) / factor;
  const fraction = options.whole || Math.abs(amountMinor) % factor === 0 ? 0 : currencyExponent(currency);
  const value = (options.whole ? Math.round(major) : major).toLocaleString(localeOf(currency), {
    minimumFractionDigits: fraction, maximumFractionDigits: fraction,
  });
  return `${signOf(amountMinor)}${currencySymbol(currency)}${value}`;
}

/** An amount in the home currency, as organizer bills and the platform's books read. */
export function formatHomeAmount(amountMinor: number, options: {whole?: boolean} = {}): string {
  return formatMinorAmount(amountMinor, homeCurrency, options);
}

/** A large home amount in the home market's own short words: "₹1.5L", "₹2Cr". */
export function formatCompactHomeAmount(amountMinor: number): string {
  const major = Math.abs(amountMinor) / factorOf(homeCurrency);
  return `${signOf(amountMinor)}${currencySymbol(homeCurrency)}` +
    new Intl.NumberFormat(localeOf(homeCurrency), {notation: "compact", maximumFractionDigits: 1}).format(major);
}

/** A home price in millionths of the major unit, for rates below one paisa: 115000 is "₹0.115". */
export function formatHomeMicros(micros: number): string {
  return `${signOf(micros)}${currencySymbol(homeCurrency)}` + (Math.abs(micros) / 1_000_000).toLocaleString(
    localeOf(homeCurrency), {minimumFractionDigits: currencyExponent(homeCurrency), maximumFractionDigits: 6});
}

/** "Free", or a zero amount in the home currency: "0 INR", "₹0", "Rs. 0". The city pages' backend reads labels the same way. */
const freePriceLabel = /^\s*(?:free|(?:₹|rs\.?|inr)\s*0+(?:\.0+)?|0+(?:\.0+)?\s*(?:₹|rs\.?|inr))\s*$/iu;

/**
 * Whether a guest pays nothing: from the price itself when the record says
 * (`isFree`), else from its label, for a record built before it did.
 */
export const isFreePrice = ({isFree, priceLabel}: {isFree?: boolean; priceLabel: string}): boolean =>
  isFree ?? freePriceLabel.test(priceLabel);

/** A typed amount in minor units, such as "499.50" as 49950; null when it isn't an amount in this currency. */
export function parseMajorAmount(text: string, currency: string): number | null {
  const typed = text.replace(/[,\s]/gu, "");
  if (!/^\d+(?:\.\d+)?$/u.test(typed)) return null;
  const amount = Number(typed) * factorOf(currency);
  return Math.abs(amount - Math.round(amount)) < 1e-6 ? Math.round(amount) : null;
}

/** An amount as someone would type it: 49950 as "499.5". */
export const majorAmount = (amountMinor: number, currency: string): string => String(amountMinor / factorOf(currency));
