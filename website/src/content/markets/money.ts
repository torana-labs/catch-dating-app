import {generatedCurrencies, generatedWebsiteCountries} from "./generated/catalog.ts";

/**
 * An amount in a currency's minor units as guests read it, from the market
 * catalog: its symbol, its decimal places, and the digit grouping of the
 * market that uses it. Whole amounts drop the decimals: "₹1,20,000",
 * "Rs 499.50", "¥500". Mirrors `formatMinorCurrency` in the app.
 */
export function formatMinorAmount(amountMinor: number, currency: string): string {
  const known = generatedCurrencies.find((entry) => entry.code === currency);
  const exponent = known?.minorUnitExponent ?? 2;
  const symbol = known?.symbol ?? `${currency} `;
  const market = generatedWebsiteCountries.find((entry) => entry.currencyCode === currency);
  const factor = 10 ** exponent;
  const fraction = Math.abs(amountMinor) % factor === 0 ? 0 : exponent;
  const value = new Intl.NumberFormat(market ? `en-${market.isoCode}` : "en", {
    minimumFractionDigits: fraction,
    maximumFractionDigits: fraction,
  }).format(Math.abs(amountMinor) / factor);
  return `${amountMinor < 0 ? "-" : ""}${symbol}${value}`;
}

const factorOf = (currency: string) => 10 ** (generatedCurrencies.find((entry) => entry.code === currency)?.minorUnitExponent ?? 2);

/** A typed amount in minor units, such as "499.50" as 49950; null when it isn't an amount in this currency. */
export function parseMajorAmount(text: string, currency: string): number | null {
  const typed = text.replace(/[,\s]/gu, "");
  if (!/^\d+(?:\.\d+)?$/u.test(typed)) return null;
  const amount = Number(typed) * factorOf(currency);
  return Math.abs(amount - Math.round(amount)) < 1e-6 ? Math.round(amount) : null;
}

/** An amount as someone would type it: 49950 as "499.5". */
export const majorAmount = (amountMinor: number, currency: string): string => String(amountMinor / factorOf(currency));
