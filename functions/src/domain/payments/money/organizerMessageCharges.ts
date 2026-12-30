import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {isOrganizerOwner} from "../../../platform/access/organizerHosts";
import {callableWithLimits} from "../../../platform/callables/callable";
import {organizerOwner} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {GetOrganizerMessageChargesCallablePayload as Payload} from
  "../../../platform/generated/getOrganizerMessageChargesCallablePayload";
import type {GetOrganizerMessageChargesCallableResponse as Result} from
  "../../../platform/generated/getOrganizerMessageChargesCallableResponse";
import {validateGetOrganizerMessageChargesCallablePayload} from
  "../../../platform/generated/validators/getOrganizerMessageChargesInput";
import {validateGetOrganizerMessageChargesCallableResponse} from
  "../../../platform/generated/validators/getOrganizerMessageChargesOutput";
import {dayMillis} from "./hostTrial";
import {
  chargesMinor,
  istDay,
  readSettledCharges,
  totalsByCategory,
  type SettledCharge,
} from "./messageChargeTotals";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerBillDocument} from
  "../../../platform/generated/validators/organizerBillDocument";
import {validateOrganizerBillingCycleDocument} from
  "../../../platform/generated/validators/organizerBillingCycleDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";

type Db = FirebaseFirestore.Firestore;

/** The longest range of the owner's own dates: a leap year. */
export const maxChargeRangeMillis = 366 * dayMillis;
const eventRows = 50;
const dayRows = 366;

export interface MessageChargesDeps {
  db: () => Db;
  now: () => number;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: MessageChargesDeps = {
  db: () => admin.firestore(),
  now: Date.now,
  checkRateLimit,
};

const microsOf = (charges: readonly SettledCharge[]) =>
  charges.reduce((sum, charge) => sum + charge.amountMicros, 0);

function groupBy<K>(charges: readonly SettledCharge[],
  key: (charge: SettledCharge) => K): Map<K, SettledCharge[]> {
  const groups = new Map<K, SettledCharge[]>();
  for (const charge of charges) {
    const group = groups.get(key(charge));
    if (group) group.push(charge);
    else groups.set(key(charge), [charge]);
  }
  return groups;
}

/**
 * Charges by kind, by event and by day. Each amount is rounded down on its
 * own, so rows can add up to a paisa or so less than the total.
 * @param {SettledCharge[]} charges Settled charges, oldest first.
 * @return {object} The totals, with events still unnamed.
 */
export function summarizeCharges(charges: readonly SettledCharge[]):
  Pick<Result, "count" | "freeCount" | "unpricedCount" | "amountMinor" |
    "byKind" | "byDay" | "otherEvents"> &
  {byEvent: Omit<Result["byEvent"][number], "name">[]} {
  const countOf = (outcome: SettledCharge["outcome"]) =>
    charges.filter((charge) => charge.outcome === outcome).length;
  const events = [...groupBy(charges, (charge) => charge.eventId)]
    .map(([eventId, group]) => ({eventId, count: group.length,
      micros: microsOf(group)}))
    .sort((a, b) => b.micros - a.micros || b.count - a.count ||
      String(a.eventId).localeCompare(String(b.eventId)));
  const rest = events.slice(eventRows);
  return {
    count: charges.length,
    freeCount: countOf("free"),
    unpricedCount: countOf("unpriced"),
    amountMinor: chargesMinor(microsOf(charges)),
    byKind: totalsByCategory(charges).map((row) => {
      const rates = new Set(charges.filter((charge) =>
        charge.category === row.category && charge.outcome === "priced")
        .map((charge) => charge.amountMicros));
      return {category: row.category, count: row.count,
        chargedCount: row.chargedCount,
        rateMicros: rates.size === 1 ? [...rates][0] : null,
        amountMinor: chargesMinor(row.amountMicros)};
    }),
    byEvent: events.slice(0, eventRows).map(({eventId, count, micros}) =>
      ({eventId, count, amountMinor: chargesMinor(micros)})),
    otherEvents: rest.length === 0 ? null : {
      count: rest.reduce((sum, event) => sum + event.count, 0),
      amountMinor: chargesMinor(rest.reduce((sum, event) =>
        sum + event.micros, 0))},
    byDay: [...groupBy(charges, (charge) => istDay(charge.chargedAtMillis))]
      .map(([day, group]) => ({day, count: group.length,
        amountMinor: chargesMinor(microsOf(group))}))
      .sort((a, b) => a.day.localeCompare(b.day)).slice(-dayRows),
  };
}

interface Range {
  /** Where to read from; the first message may be later. */
  fromMillis: number;
  toMillis: number;
  billing: Result["billing"];
}

/** The instants a period covers, or null when it covers none yet. */
async function rangeOf(db: Db, data: Payload, nowMillis: number):
  Promise<Range | null> {
  if (data.period === "dates") {
    const {fromMillis, toMillis} = data;
    if (fromMillis === undefined || toMillis === undefined ||
        toMillis <= fromMillis ||
        toMillis - fromMillis > maxChargeRangeMillis) {
      throw new HttpsError("invalid-argument",
        "Choose dates in order, no more than a year apart.");
    }
    return {fromMillis, toMillis, billing: null};
  }
  if (data.period === "current") {
    const pointer = readRecordIfAny((await db.collection("organizerBillingCycles")
      .doc(data.organizerId).get()),
    validateOrganizerBillingCycleDocument);
    return {fromMillis: pointer?.messagesBilledThroughMillis ?? 0,
      toMillis: nowMillis, billing: "next"};
  }
  const bills = (await db.collection("organizerBills")
    .where("organizerId", "==", data.organizerId).limit(240).get()).docs
    .map((doc) => readRecord(doc,
      validateOrganizerBillDocument))
    .filter((bill) => bill.periodKind === "cycle")
    .sort((a, b) => b.periodEndMillis - a.periodEndMillis);
  const last = bills[0];
  if (!last) return null;
  // A bill without them left its messages for the next one.
  return last.messages ? {fromMillis: last.messages.fromMillis,
    toMillis: last.messages.toMillis, billing: "billed"} :
    {fromMillis: last.periodStartMillis, toMillis: last.periodEndMillis,
      billing: "next"};
}

async function eventNames(db: Db, eventIds: readonly string[]):
  Promise<Map<string, string>> {
  const snaps = await Promise.all(eventIds.map((id) =>
    db.collection("events").doc(id).get()));
  return new Map(snaps.flatMap((snap) => {
    const name: unknown = snap.data()?.name;
    return typeof name === "string" && name.trim() ?
      [[snap.id, name.trim().slice(0, 200)] as const] : [];
  }));
}

/**
 * The organizer's owner reads what its WhatsApp messages from the platform's
 * number cost over a cycle or any dates.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {MessageChargesDeps} deps Dependencies.
 * @return {Promise<Result>} Counts and amounts, never who was messaged.
 */
export async function getOrganizerMessageChargesHandler(
  request: CallableRequest<unknown>, deps: MessageChargesDeps = defaultDeps):
  Promise<Result> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<Payload>(request,
    validateGetOrganizerMessageChargesCallablePayload);
  const {organizerId} = data;
  const db = deps.db();
  await deps.checkRateLimit(db, uid, "getOrganizerMessageCharges",
    {maxRequests: 20, windowMs: 60 * 1000});
  const organizer = readRecordIfAny((await db.collection("organizers").doc(organizerId).get()),
    validateOrganizerDocument);
  if (!organizer || !isOrganizerOwner(organizer, uid)) {
    throw new HttpsError("permission-denied",
      "Only the organizer's owner can see its message charges.");
  }
  const range = await rangeOf(db, data, deps.now());
  const charges = range ? await readSettledCharges(db, {organizerId,
    fromMillis: range.fromMillis, toMillis: range.toMillis}) : [];
  const {byEvent, ...totals} = summarizeCharges(charges);
  const names = await eventNames(db, byEvent.flatMap(({eventId}) =>
    eventId === null ? [] : [eventId]));
  // Before the first bill the range starts at the first message.
  const fromMillis = !range ? null : range.fromMillis > 0 ?
    range.fromMillis : charges[0]?.chargedAtMillis ?? null;
  const result: Result = {organizerId, period: data.period, fromMillis,
    toMillis: fromMillis === null ? null : range!.toMillis,
    billing: fromMillis === null ? null : range!.billing, currency: "INR",
    ...totals,
    byEvent: byEvent.map((event) => ({...event,
      name: event.eventId === null ? null :
        names.get(event.eventId) ?? null}))};
  if (!validateGetOrganizerMessageChargesCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid message charges.");
  }
  return result;
}

export const getOrganizerMessageCharges = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20, memory: "512MiB"},
  {
    name: "getOrganizerMessageCharges",
    policy: organizerOwner,
    input: validateGetOrganizerMessageChargesCallablePayload,
    handler: (request) => getOrganizerMessageChargesHandler(request),
  },
);
