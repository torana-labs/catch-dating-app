import {currencyMinorUnitExponent} from "../locations/marketConfig";
import {paymentsCatalog} from "../shared/generated/paymentsCatalog";

/**
 * What follows from contracts/catalogs/payments.json. The catalog states
 * each fact once: a provider's countries and abilities, a format's needs,
 * an organizer type's usual formats. Everything here is derived from those,
 * so a new provider, format or organizer type is one catalog entry.
 */

export type PaymentProvider = keyof typeof paymentsCatalog.providers;
export type PaymentFormat = keyof typeof paymentsCatalog.formats;
export type CatalogOrganizerType = keyof typeof paymentsCatalog.organizerTypes;

type Abilities = typeof paymentsCatalog.providers[PaymentProvider]["abilities"];
type NeededAbility = keyof Abilities;

const providerIds = Object.keys(paymentsCatalog.providers) as
  PaymentProvider[];

/** The providers that serve merchants in a country, in catalog order. */
export function providersForCountry(countryIsoCode: string):
  PaymentProvider[] {
  return providerIds.filter((id) => (paymentsCatalog.providers[id]
    .countries as readonly string[]).includes(countryIsoCode));
}

/**
 * How well a provider supports a format. full: every need is met with its
 * best value. limited: it works with a fallback (a membership whose members
 * pay each period, a ticket the organizer refunds by hand), listed in
 * `limits`. unsupported: some need has no acceptable value.
 */
export interface FormatSupport {
  level: "full" | "limited" | "unsupported";
  limits: Array<{ability: NeededAbility; value: string}>;
}

export function formatSupport(format: PaymentFormat,
  provider: PaymentProvider): FormatSupport {
  const abilities: Record<string, unknown> =
    paymentsCatalog.providers[provider].abilities;
  const needs: Record<string, readonly string[]> =
    paymentsCatalog.formats[format].needs;
  let level: FormatSupport["level"] = "full";
  const limits: FormatSupport["limits"] = [];
  for (const [ability, values] of Object.entries(needs)) {
    const value = String(abilities[ability]);
    const rank = values.indexOf(value);
    if (rank === 0) continue;
    limits.push({ability: ability as NeededAbility, value});
    if (rank < 0) level = "unsupported";
    else if (level === "full") level = "limited";
  }
  return {level, limits};
}

/** One provider's fit for the formats an organizer type usually wants. */
export interface ProviderFit {
  provider: PaymentProvider;
  full: PaymentFormat[];
  limited: PaymentFormat[];
  unsupported: PaymentFormat[];
}

/**
 * The country's providers, best fit first for the organizer type: most
 * formats fully supported, then most supported at all, then catalog order.
 * A recommendation to show at sign-up, never a restriction.
 */
export function recommendProviders(countryIsoCode: string,
  organizerType: CatalogOrganizerType): ProviderFit[] {
  const formats = paymentsCatalog.organizerTypes[organizerType] as
    readonly PaymentFormat[];
  return providersForCountry(countryIsoCode)
    .map((provider): ProviderFit => {
      const fit: ProviderFit = {provider, full: [], limited: [],
        unsupported: []};
      for (const format of formats) {
        fit[formatSupport(format, provider).level].push(format);
      }
      return fit;
    })
    .map((fit, order) => ({fit, order}))
    .sort((a, b) => b.fit.full.length - a.fit.full.length ||
      a.fit.unsupported.length - b.fit.unsupported.length ||
      a.order - b.order)
    .map(({fit}) => fit);
}

export type TransferRail = keyof typeof paymentsCatalog.transferRails;

/**
 * How money reaches an organizer. providerCheckout is confirmed by the
 * provider through Catch; the others are confirmed by the organizer
 * (host-attested).
 */
export type CollectionMethod =
  "providerCheckout" | "paymentLink" | "localTransfer" | "cash";

const railIds = Object.keys(paymentsCatalog.transferRails) as TransferRail[];

/** The local bank-transfer rails a country has, in catalog order. */
export function transferRailsForCountry(countryIsoCode: string):
  TransferRail[] {
  return railIds.filter((id) => (paymentsCatalog.transferRails[id]
    .countries as readonly string[]).includes(countryIsoCode));
}

/**
 * Every way an organizer in a country can collect, with what each needs.
 * Payment links and cash work everywhere. This is what a country allows;
 * the organizer's settings and each event narrow it further.
 */
export interface CountryCollectionMethods {
  providerCheckout: PaymentProvider[];
  paymentLink: true;
  localTransfer: TransferRail[];
  cash: true;
}

export function collectionMethodsForCountry(countryIsoCode: string):
  CountryCollectionMethods {
  return {providerCheckout: providersForCountry(countryIsoCode),
    paymentLink: true,
    localTransfer: transferRailsForCountry(countryIsoCode), cash: true};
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
 * The text to encode in a payment QR for a rail whose QR Catch builds, or
 * null when the rail's QR is uploaded or absent, the payee does not fit, or
 * the currency is not in the market catalog.
 */
export function transferQrPayload(rail: TransferRail, input: {
  payee: string; payeeName: string; amountMinor: number; currency: string;
  note: string}): string | null {
  const qr = paymentsCatalog.transferRails[rail].qr as
    {kind: string; uriTemplate?: string};
  const exponent = currencyMinorUnitExponent(input.currency);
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
