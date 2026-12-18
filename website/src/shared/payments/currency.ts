/**
 * An ISO 4217 code, as `paymentCurrency` in the contracts. The market
 * catalog, not the website, decides which currency a payment may use.
 */
export const paymentCurrencyCode = (value: unknown): value is string =>
  typeof value === "string" && /^[A-Z]{3}$/u.test(value);
