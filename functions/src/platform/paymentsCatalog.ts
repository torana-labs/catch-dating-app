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
