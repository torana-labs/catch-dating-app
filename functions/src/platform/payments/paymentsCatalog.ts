import {currencyMinorUnitExponent} from "../locations/marketConfig";
import {paymentsCatalog} from "../generated/paymentsCatalog";

/**
 * What follows from contracts/catalogs/payments.json. The catalog states
 * each fact once: a provider's countries and abilities, a transfer method's
 * payee, reference and QR. Everything here is derived from those, so a new
 * provider or method is one catalog entry. Which provider to suggest first
 * is the Host app's choice, from the same catalog
 * (packages/catch_payments/lib/domain/payment_markets.dart).
 */

export type PaymentProvider = keyof typeof paymentsCatalog.providers;

const providerIds = Object.keys(paymentsCatalog.providers) as
  PaymentProvider[];

/** The providers that serve merchants in a country, in catalog order. */
export function providersForCountry(countryIsoCode: string):
  PaymentProvider[] {
  return providerIds.filter((id) => (paymentsCatalog.providers[id]
    .countries as readonly string[]).includes(countryIsoCode));
}

export type TransferRail = keyof typeof paymentsCatalog.transferRails;

const railIds = Object.keys(paymentsCatalog.transferRails) as TransferRail[];

/** The local bank-transfer rails a country has, in catalog order. */
export function transferRailsForCountry(countryIsoCode: string):
  TransferRail[] {
  return railIds.filter((id) => (paymentsCatalog.transferRails[id]
    .countries as readonly string[]).includes(countryIsoCode));
}

/**
 * Whether a payee (a UPI ID, a PayID) fits its rail. False for a rail that
 * takes no payee.
 */
export function isTransferPayee(rail: TransferRail, payee: string): boolean {
  const rule = paymentsCatalog.transferRails[rail].payee as
    {pattern: string} | null;
  return !!rule && new RegExp(rule.pattern, "u").test(payee);
}

/**
 * A soft check on a reference a guest sent: true or false when the rail has
 * a pattern, null when it has none. Screens warn on false; the payment
 * record accepts any reference it allows, since apps show different IDs.
 */
export function referenceLooksRight(rail: TransferRail,
  reference: string): boolean | null {
  const pattern = paymentsCatalog.transferRails[rail].reference.pattern as
    string | null;
  return pattern === null ? null :
    new RegExp(pattern, "u").test(reference.trim());
}

/**
 * The text to encode in a payment QR: built from the payee where the rail
 * says how, or the organizer's own QR as it is, which names no amount. Null
 * when the rail has no QR, the payee does not fit, or the currency is not
 * in the market catalog.
 */
export function transferQrPayload(rail: TransferRail, input: {
  payee: string; payeeName: string; amountMinor: number; currency: string;
  note: string}): string | null {
  const qr = paymentsCatalog.transferRails[rail].qr as
    {kind: string; uriTemplate?: string};
  const exponent = currencyMinorUnitExponent(input.currency);
  if (qr.kind === "uploaded") {
    return isTransferPayee(rail, input.payee) ? input.payee : null;
  }
  if (qr.kind !== "generated" || !qr.uriTemplate || exponent === null ||
      !Number.isSafeInteger(input.amountMinor) || input.amountMinor <= 0 ||
      !isTransferPayee(rail, input.payee)) return null;
  const values: Record<string, string> = {payee: input.payee,
    payeeName: input.payeeName.trim(),
    amount: (input.amountMinor / 10 ** exponent).toFixed(exponent),
    currency: input.currency, note: input.note.trim()};
  return qr.uriTemplate.replace(/\{([A-Za-z]+)\}/g, (_, name: string) =>
    encodeURIComponent(values[name] ?? ""));
}
