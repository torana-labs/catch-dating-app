import {canonicalMarketRecords, marketCatalogCurrencies,
  marketCatalogCurrencyLocales, marketCatalogDefaultCurrencyCode} from
  "../generated/marketCatalog";

export type LaunchMarketStatus = "launched" | "planned" | "paused" |
  "retired";

/** Launch lifecycle from contracts/catalogs/markets.json. */
export type MarketLifecycle = "hidden" | "waitlist" | "launching" | "live" |
  "paused";

export interface CanonicalMarket {
  marketId: string;
  cityId: string;
  slug: string;
  label: string;
  cityLabel: string;
  regionCode: string;
  regionName: string;
  countryIsoCode: string;
  countryName: string;
  currencyCode: string;
  dialCode: string;
  timeZone: string;
  latitude: number;
  longitude: number;
  aliases: string[];
  launchStatus: LaunchMarketStatus;
  profileSelectable: boolean;
  hostCreatable: boolean;
  eventCreatable: boolean;
  exploreVisible: boolean;
  lifecycle: MarketLifecycle;
  websiteListed: boolean;
  launchDate?: string;
}

// Generated from contracts/catalogs/markets.json. Edit the catalog, then run
// node tool/contracts/generate_market_catalog.mjs.
const marketEntries: CanonicalMarket[] = canonicalMarketRecords.map(
  (entry) => ({...entry, aliases: [...entry.aliases]})
);

export const canonicalMarkets = Object.freeze(marketEntries);

/**
 * Whether a market's organizers and events have public pages: every live
 * city, and any city open to hosts before it opens to guests. Without this a
 * host could sign up and publish in a waitlist city and have no link to share.
 */
export function marketPublishesPages(market: Pick<CanonicalMarket,
  "hostCreatable" | "launchStatus">): boolean {
  return market.hostCreatable || market.launchStatus === "launched";
}

const marketById = new Map(
  marketEntries.map((entry) => [entry.marketId, entry])
);
const marketIdByAlias = new Map<string, string>();
for (const entry of marketEntries) {
  for (const alias of [
    entry.marketId,
    entry.cityId,
    entry.slug,
    ...entry.aliases,
  ]) {
    marketIdByAlias.set(slugifyLocationKey(alias), entry.marketId);
  }
}

export function normalizeMarketId(value: string | null | undefined):
  string | null {
  const normalized = slugifyLocationKey(value ?? "");
  if (normalized.length === 0) return null;
  return marketIdByAlias.get(normalized) ?? normalized;
}

export function marketForIdOrAlias(value: string | null | undefined):
  CanonicalMarket | null {
  const marketId = normalizeMarketId(value);
  return marketId == null ? null : marketById.get(marketId) ?? null;
}

/**
 * The home country's currency from the market catalog. Catch keeps its own
 * books, bills and ad spend in it, and it is the last fallback for a record
 * that names neither a currency nor a market.
 */
export const HOME_CURRENCY: string = marketCatalogDefaultCurrencyCode;

/**
 * A currency's ISO 4217 decimal places from the market catalog: amounts hold
 * 10^exponent minor units per major unit. Null for a currency the catalog
 * does not list, which no payment or price may use.
 */
export function currencyMinorUnitExponent(code: string): number | null {
  return marketCatalogCurrencies.find((currency) => currency.code === code)
    ?.minorUnitExponent ?? null;
}

/** The currency of a market's country, or null for an unknown market. */
export function currencyForMarket(value: string | null | undefined):
  string | null {
  return marketForIdOrAlias(value)?.currencyCode ?? null;
}

/** The currency of a country with at least one market, or null. */
export function currencyForCountry(countryIsoCode: string): string | null {
  return canonicalMarkets.find((market) =>
    market.countryIsoCode === countryIsoCode)?.currencyCode ?? null;
}

/**
 * The currency a record is priced in: its own, else its market's, else the
 * home currency. Records written before currencies were stored carry none.
 */
export function currencyFor(record: {currency?: string | null;
  marketId?: string | null}): string {
  return record.currency || currencyForMarket(record.marketId) ||
    HOME_CURRENCY;
}

function slugifyLocationKey(value: string): string {
  return value
    .trim()
    .toLowerCase()
    .replace(/&/g, " and ")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

/**
 * An amount in a currency's minor units as a guest reads it: the market
 * catalog's symbol and decimal places, with no decimals for a whole amount
 * ("₹1,500", "$12.50", "¥900"). Digits group the way the currency's own
 * country writes them ("₹1,50,000"), as in the apps and on the website. A
 * currency the catalog does not list (no payment may use one) shows its code
 * after the amount, as if it had two decimal places.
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
  const locale = marketCatalogCurrencyLocales[currency] ?? "en-US";
  const number = (minor / scale).toLocaleString(locale, {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  });
  return entry ? `${entry.symbol}${number}` : `${number} ${currency}`;
}
