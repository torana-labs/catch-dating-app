import {FieldPath} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerMessageChargeDocument as Charge} from
  "../../../platform/generated/organizerMessageChargeDocument";
import type {OrganizerBillDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerMessageChargeDocument} from
  "../../../platform/generated/validators/organizerMessageChargeDocument";

/**
 * Settled message charges added up: for a bill's line, for the owner's
 * "Message charges" and for Finance. Every total goes by when the charge
 * was settled on the platform's clock, so nothing falls between two bills
 * and a past cycle always adds up to what its bill says.
 */
const collection = "organizerMessageCharges";
const microsPerMinor = 10_000;
const istOffsetMillis = (5 * 60 + 30) * 60 * 1000;
const pageSize = 1000;

/** The most charges one bill or one answer adds up. */
export const messageChargeReadLimit = 50_000;

export type SettledCharge = Pick<Charge, "eventId" | "outcome" |
  "amountMicros"> & {category: NonNullable<Charge["category"]>;
    chargedAtMillis: number};
export type BillMessages = NonNullable<OrganizerBillDocument["messages"]>;

const categoryOrder = ["marketing", "utility", "service", "other"] as const;

/** The India-time day an instant falls in, as YYYY-MM-DD. */
export function istDay(millis: number): string {
  return new Date(millis + istOffsetMillis).toISOString().slice(0, 10);
}

/**
 * Charges added up and rounded down once to whole paise, so a host never
 * pays more than WhatsApp charged.
 * @param {number} amountMicros Millionths of a rupee.
 * @return {number} Paise.
 */
export function chargesMinor(amountMicros: number): number {
  return Math.floor(amountMicros / microsPerMinor);
}

export interface CategoryTotal {
  category: SettledCharge["category"];
  count: number;
  chargedCount: number;
  amountMicros: number;
}

/**
 * Totals by WhatsApp's category, in a fixed order, empty ones left out.
 * @param {SettledCharge[]} charges Settled charges.
 * @return {CategoryTotal[]} Totals.
 */
export function totalsByCategory(charges: readonly SettledCharge[]):
  CategoryTotal[] {
  return categoryOrder.flatMap((category) => {
    const rows = charges.filter((charge) => charge.category === category);
    return rows.length === 0 ? [] : [{category, count: rows.length,
      chargedCount: rows.filter((row) => row.outcome === "priced").length,
      amountMicros: rows.reduce((sum, row) => sum + row.amountMicros, 0)}];
  });
}

/** The charges settled from one instant up to another. */
export function chargesWithin(charges: readonly SettledCharge[],
  fromMillis: number, toMillis: number): SettledCharge[] {
  return charges.filter((charge) => charge.chargedAtMillis >= fromMillis &&
    charge.chargedAtMillis < toMillis);
}

/** A window's message charges before tax, or null when it has none. */
export type MessageWindow = Omit<BillMessages, "gstMinor" | "totalMinor">;

/**
 * What a bill's message line holds for one window.
 * @param {SettledCharge[]} charges The organizer's settled charges.
 * @param {number} fromMillis The window's start.
 * @param {number} toMillis Its end, exclusive.
 * @return {MessageWindow|null} The line before tax.
 */
export function messageWindow(charges: readonly SettledCharge[],
  fromMillis: number, toMillis: number): MessageWindow | null {
  const rows = chargesWithin(charges, fromMillis, toMillis);
  if (rows.length === 0) return null;
  const byCategory = totalsByCategory(rows);
  return {fromMillis, toMillis, count: rows.length,
    amountMinor: chargesMinor(byCategory.reduce((sum, row) =>
      sum + row.amountMicros, 0)), byCategory};
}

/**
 * One organizer's charges settled in a window, oldest first. More than the
 * limit stops the read: a total that leaves charges out is worse than none.
 */
export async function readSettledCharges(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; fromMillis: number; toMillis: number},
  limits = {read: messageChargeReadLimit, pageSize}):
  Promise<SettledCharge[]> {
  /* firestore-index: organizerMessageCharges (
    organizerId:ASCENDING, chargedAtMillis:ASCENDING) */
  const query = db.collection(collection)
    .where("organizerId", "==", input.organizerId)
    .where("chargedAtMillis", ">=", input.fromMillis)
    .where("chargedAtMillis", "<", input.toMillis)
    .orderBy("chargedAtMillis", "asc").orderBy(FieldPath.documentId(), "asc");
  const charges: SettledCharge[] = [];
  let last: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    const size = Math.min(limits.pageSize, limits.read + 1 - charges.length);
    const {docs}: FirebaseFirestore.QuerySnapshot = await (last ?
      query.startAfter(last) : query).limit(size).get();
    for (const doc of docs) {
      const {eventId, outcome, amountMicros, category, chargedAtMillis} =
        readRecord(doc, validateOrganizerMessageChargeDocument);
      if (category === null || chargedAtMillis === null) {
        throw new HttpsError("data-loss", "A message charge has no result.");
      }
      charges.push({eventId, outcome, amountMicros, category,
        chargedAtMillis});
    }
    if (charges.length > limits.read) {
      throw new HttpsError("resource-exhausted", "There are more than " +
        `${limits.read.toLocaleString("en-US")} messages in these dates. ` +
        "Choose a shorter range.");
    }
    if (docs.length < size) return charges;
    last = docs[docs.length - 1];
  }
}
