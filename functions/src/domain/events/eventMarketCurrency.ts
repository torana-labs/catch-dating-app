import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";
import {HOME_CURRENCY, currencyForMarket, currencyMinorUnitExponent} from
  "../../platform/locations/marketConfig";
import {hasEventCommitment} from "./progressiveSetup/commitments";

/**
 * The market fields an event stores. The event's own market wins, then its
 * discovery market, as publicRegistration/configure.ts reads them.
 */
export interface EventMarketFields {
  eventMarketId?: string | null;
  discoveryMarketId?: string | null;
}

/** Structured warning sink; tests pass their own. */
export type CurrencyWarning = (message: string,
  fields: Record<string, string | null>) => void;

const warnWithLogger: CurrencyWarning = (message, fields) =>
  logger.warn(message, fields);

/** The currency of the event's market, or null for an unknown market. */
export function eventMarketCurrency(event: EventMarketFields): string | null {
  return currencyForMarket(event.eventMarketId ?? event.discoveryMarketId);
}

/**
 * The currency a new price is stored in. An event is priced in its market's
 * currency, whatever the client sent: installed Host builds send INR for
 * every event. When the client's currency has the market currency's decimal
 * places, the typed amount keeps its meaning and the market currency is
 * stored, with a warning. When the decimal places differ, the amount would
 * mean something else, so the price is refused. An unknown market keeps the
 * client's currency, else the home currency.
 * @param {object} params The event id, its market fields and the client's
 *   currency.
 * @return {string} The currency to store.
 */
export function marketPricedCurrency(params: {
  eventId: string;
  event: EventMarketFields;
  clientCurrency: string | null | undefined;
  minorUnitExponent?: (code: string) => number | null;
  warn?: CurrencyWarning;
}): string {
  const market = eventMarketCurrency(params.event);
  const client = params.clientCurrency || null;
  if (!market) return client ?? HOME_CURRENCY;
  if (!client || client === market) return market;
  const exponent = params.minorUnitExponent ?? currencyMinorUnitExponent;
  if (exponent(client) !== exponent(market)) {
    throw new HttpsError("invalid-argument",
      "This price needs the currency of the event's city. Update the app " +
      "and try again.");
  }
  (params.warn ?? warnWithLogger)(
    "Event priced in its market's currency, not the client's", {
      eventId: params.eventId, clientCurrency: client,
      marketCurrency: market});
  return market;
}

/**
 * The currency an existing event's new terms are stored in. Payments, holds,
 * bookings, offers and refunds are amounts in the event's current currency,
 * so an event with any of them keeps that currency, logged and never
 * refused, so installed clients are not blocked. Otherwise the market rule
 * of {@link marketPricedCurrency} applies. The money records are read only
 * when the currency would change.
 * @param {object} params The event, the client's currency and a reader of
 *   whether the event has money records.
 * @return {Promise<string>} The currency to store.
 */
export async function settledEventCurrency(params: {
  eventId: string;
  event: EventMarketFields & {currency?: string | null};
  clientCurrency: string | null | undefined;
  hasMoneyRecords: () => Promise<boolean>;
  minorUnitExponent?: (code: string) => number | null;
  warn?: CurrencyWarning;
}): Promise<string> {
  const market = eventMarketCurrency(params.event);
  const client = params.clientCurrency || null;
  // What readers price the event in today (currencyFor's order).
  const existing = params.event.currency || market || HOME_CURRENCY;
  const proposed = market ?? client ?? HOME_CURRENCY;
  if (proposed !== existing && await params.hasMoneyRecords()) {
    (params.warn ?? warnWithLogger)(
      "Event keeps its currency because it has money records", {
        eventId: params.eventId, clientCurrency: client,
        existingCurrency: existing, marketCurrency: market});
    return existing;
  }
  return marketPricedCurrency(params);
}

/** Event counters that only move once a guest holds or has a place. */
const moneyCounters = ["bookedCount", "checkedInCount",
  "crossPathsPairHeldCount", "crossPathsPairConfirmedCount"] as const;

/**
 * Whether an event has money records: a guest place or pair hold on its
 * counters, else any row of the six commitment collections (attendees,
 * imports, bookings, waitlist offers, organizer offers and guest payments,
 * which carry their refunds). Each query is an equality on eventId that
 * reads at most one document, the basics guard's witnesses; no composite
 * index. Reads through the caller's transaction, before any write.
 */
export async function eventHasMoneyRecords(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  eventId: string;
  event: Record<string, unknown>;
}): Promise<boolean> {
  const {tx, db, eventId, event} = params;
  if (moneyCounters.some((key) => typeof event[key] === "number" &&
      (event[key] as number) > 0)) {
    return true;
  }
  return hasEventCommitment(tx, db, eventId);
}
