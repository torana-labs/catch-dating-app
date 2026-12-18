import {marketCatalogCurrencies} from "../../shared/generated/marketCatalog";

/**
 * An amount in a currency's minor units as a guest reads it: the market
 * catalog's symbol and decimal places, with no decimals for a whole amount
 * ("₹1,500", "$12.50", "¥900"). A currency the catalog does not list (no
 * payment may use one) shows its code after the amount, as if it had two
 * decimal places.
 * @param {number} minor Amount in minor units.
 * @param {string} currency ISO 4217 code.
 * @return {string} The amount.
 */
export function formatMinorAmount(minor: number, currency: string): string {
  if (!Number.isSafeInteger(minor) || minor < 0) {
    throw new Error("Invalid amount");
  }
  const entry = marketCatalogCurrencies.find((c) => c.code === currency);
  const exponent = entry?.minorUnitExponent ?? 2;
  const scale = 10 ** exponent;
  const whole = minor % scale === 0;
  const digits = whole ? 0 : exponent;
  const number = (minor / scale).toLocaleString("en-US", {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
  return entry ? `${entry.symbol}${number}` : `${number} ${currency}`;
}
