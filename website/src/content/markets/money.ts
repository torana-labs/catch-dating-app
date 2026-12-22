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
