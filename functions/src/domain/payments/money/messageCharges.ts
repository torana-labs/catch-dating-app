import {createHash} from "node:crypto";
import type {OrganizerMessageChargeDocument as Charge} from
  "../../../platform/generated/organizerMessageChargeDocument";
import {validateOrganizerMessageChargeDocument} from
  "../../../platform/generated/validators/organizerMessageChargeDocument";
import {
  whatsappMessageRateVersions,
  type WhatsappChargeCategory,
  type WhatsappMessageRateVersion,
} from "../../../platform/generated/whatsappMessageRates";
import {istDay} from "./messageChargeTotals";
import {readRecord} from
  "../../../platform/records/checkedReads";

/**
 * What an organizer's WhatsApp messages from the platform's own number cost
 * (owner, 27 Dec 2026): what WhatsApp charges and nothing added, whatever
 * plan or trial the organizer is on. The messaging context calls this when a
 * send is accepted and when WhatsApp reports on it; payments owns the
 * record because bills are made from it and may not import messaging.
 */
export const organizerMessageChargesCollection = "organizerMessageCharges";
export type {Charge};
export type ChargePricing = NonNullable<Charge["pricing"]>;

type Db = FirebaseFirestore.Firestore;

export type MessagePrice =
  | {kind: "priced"; amountMicros: number; rateVersion: string}
  | {kind: "free"}
  | {kind: "unpriced"; reason: "category" | "market" | "date"};

const ratedCategories: ReadonlySet<string> =
  new Set<WhatsappChargeCategory>(["marketing", "utility", "service"]);
// Countries WhatsApp prices together under one region.
const regionOf: Readonly<Record<string, string>> = {US: "NAM", CA: "NAM",
  AU: "APAC", NZ: "APAC"};

function ratedCategory(category: string): WhatsappChargeCategory | null {
  return ratedCategories.has(category) ?
    category as WhatsappChargeCategory : null;
}

/**
 * What WhatsApp charges for one delivered message. WhatsApp's own billable
 * flag decides whether it costs anything; a message whose price is not in
 * the catalog is counted and never charged on a guess.
 * @param {object} input WhatsApp's answer, country, delivery time and rates.
 * @return {MessagePrice} The price, free, or why there is none.
 */
export function priceMessage(input: {
  pricing: Pick<ChargePricing, "billable" | "category">;
  country: string | null; deliveredAtMillis: number;
  versions?: readonly WhatsappMessageRateVersion[];
}): MessagePrice {
  if (!input.pricing.billable) return {kind: "free"};
  const category = ratedCategory(input.pricing.category);
  if (!category) return {kind: "unpriced", reason: "category"};
  const day = istDay(input.deliveredAtMillis);
  const version = [...input.versions ?? whatsappMessageRateVersions]
    .sort((a, b) => b.effectiveFrom.localeCompare(a.effectiveFrom))
    .find((item) => item.effectiveFrom <= day);
  if (!version) return {kind: "unpriced", reason: "date"};
  const country = input.country ?? "";
  const market = version.markets[country] ??
    version.markets[regionOf[country] ?? ""];
  if (!market) return {kind: "unpriced", reason: "market"};
  return {kind: "priced", amountMicros: market[category],
    rateVersion: version.version};
}

/**
 * The charge record of one message. WhatsApp's message id encodes the
 * recipient's number, so only its hash is kept.
 * @param {string} phoneNumberId The sending number's id.
 * @param {string} providerMessageId WhatsApp's id for the message.
 * @return {string} The record's id.
 */
export function messageChargeId(phoneNumberId: string,
  providerMessageId: string): string {
  return createHash("sha256").update(JSON.stringify(
    ["whatsapp", phoneNumberId, providerMessageId])).digest("hex");
}

function checked(charge: Charge): Charge {
  if (!validateOrganizerMessageChargeDocument(charge)) {
    throw new Error("Invalid message charge.");
  }
  return charge;
}

/** One accepted send, as the messaging bridge knows it. */
export type AcceptedMessage = Pick<Charge, "chargeId" | "organizerId" |
  "eventId" | "messageType" | "deliveryMessageId" | "acceptedAtMillis">;

/**
 * Notes who pays for an accepted send, once: a repeat changes nothing. The
 * charge waits for WhatsApp's delivery report.
 * @param {Db} db Firestore.
 * @param {AcceptedMessage} message The send.
 * @param {number} nowMillis Now.
 * @return {Promise<"noted"|"exists">} Whether this call made the record.
 */
export async function noteMessageCharge(db: Db, message: AcceptedMessage,
  nowMillis: number): Promise<"noted" | "exists"> {
  const ref = db.collection(organizerMessageChargesCollection)
    .doc(message.chargeId);
  return db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return "exists";
    tx.create(ref, checked({schemaVersion: 1, ...message, country: null,
      pricing: null, deliveredAtMillis: null, outcome: "waiting",
      unpricedReason: null, category: null, amountMicros: 0,
      rateVersion: null, chargedAtMillis: null, updatedAtMillis: nowMillis}));
    return "noted";
  });
}

/** What one delivery report says that a charge needs. */
export interface ChargeReport {
  /** When the guest's phone had the message; null when it only was sent. */
  deliveredAtMillis: number | null;
  /** The recipient's country, or null when their number has none. */
  country: string | null;
  pricing: ChargePricing | null;
}

/**
 * The charge after some delivery reports, in any order: priced once the
 * message is known to be delivered and WhatsApp has said what it charged,
 * and never changed after that.
 * @param {Charge} charge The charge.
 * @param {ChargeReport[]} reports Reports, in any order, repeats included.
 * @param {number} nowMillis Now, on the platform's clock.
 * @return {Charge} The same object when nothing changed.
 */
export function chargeWithReports(charge: Charge,
  reports: readonly ChargeReport[], nowMillis: number): Charge {
  if (charge.chargedAtMillis !== null) return charge;
  let {country, pricing, deliveredAtMillis} = charge;
  for (const report of reports) {
    country = country ?? report.country;
    // What WhatsApp says at delivery is newer than what it said on sending.
    pricing = report.deliveredAtMillis !== null ? report.pricing ?? pricing :
      pricing ?? report.pricing;
    deliveredAtMillis = report.deliveredAtMillis === null ?
      deliveredAtMillis : Math.min(report.deliveredAtMillis,
        deliveredAtMillis ?? Infinity);
  }
  if (pricing === null || deliveredAtMillis === null) {
    return country === charge.country && pricing === charge.pricing &&
      deliveredAtMillis === charge.deliveredAtMillis ? charge :
      checked({...charge, country, pricing, deliveredAtMillis,
        updatedAtMillis: nowMillis});
  }
  const price = priceMessage({pricing, country, deliveredAtMillis});
  return checked({...charge, country, pricing, deliveredAtMillis,
    outcome: price.kind,
    unpricedReason: price.kind === "unpriced" ? price.reason : null,
    category: ratedCategory(pricing.category) ?? "other",
    amountMicros: price.kind === "priced" ? price.amountMicros : 0,
    rateVersion: price.kind === "priced" ? price.rateVersion : null,
    chargedAtMillis: nowMillis, updatedAtMillis: nowMillis});
}

/**
 * Applies delivery reports to a noted charge. A report for a message no
 * organizer pays for, such as a Support reply, matches no charge.
 * @param {Db} db Firestore.
 * @param {string} chargeId The charge.
 * @param {ChargeReport[]} reports The reports.
 * @param {number} nowMillis Now.
 * @return {Promise<Charge["outcome"]|"unmatched">} Where the charge stands.
 */
export async function applyMessageChargeReports(db: Db, chargeId: string,
  reports: readonly ChargeReport[], nowMillis: number):
  Promise<{outcome: Charge["outcome"] | "unmatched"; changed: boolean;
    unpricedReason: Charge["unpricedReason"]}> {
  const ref = db.collection(organizerMessageChargesCollection).doc(chargeId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      return {outcome: "unmatched" as const, changed: false,
        unpricedReason: null};
    }
    const charge = checked(readRecord(snap,
      validateOrganizerMessageChargeDocument));
    const next = chargeWithReports(charge, reports, nowMillis);
    if (next !== charge) tx.set(ref, next);
    return {outcome: next.outcome, changed: next !== charge,
      unpricedReason: next.unpricedReason};
  });
}

/** How long a charge waits for a delivery report: as long as they are kept. */
export const chargeWaitMillis = 30 * 24 * 60 * 60 * 1000;

/**
 * Charges still waiting for WhatsApp, newest first, for the daily repair.
 * @param {Db} db Firestore.
 * @param {number} nowMillis Now.
 * @param {number} limit The most to return.
 * @return {Promise<Charge[]>} Waiting charges.
 */
export async function waitingMessageCharges(db: Db, nowMillis: number,
  limit: number): Promise<Charge[]> {
  /* firestore-index: organizerMessageCharges (
    chargedAtMillis:ASCENDING, acceptedAtMillis:DESCENDING) */
  const snap = await db.collection(organizerMessageChargesCollection)
    .where("chargedAtMillis", "==", null)
    .where("acceptedAtMillis", ">", nowMillis - chargeWaitMillis)
    .orderBy("acceptedAtMillis", "desc").limit(limit).get();
  return snap.docs.map((doc) => checked(readRecord(doc,
    validateOrganizerMessageChargeDocument)));
}
