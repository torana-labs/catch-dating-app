import {isDeepStrictEqual} from "node:util";
import type {ValidateFunction} from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import type {
  HostSaleViewDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {GUEST_PAYMENTS} from "../../../domain/payments/guestPayments";
import {monthOf} from "../../../domain/payments/money/billComputation";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateOrganizerContactDocument} from
  "../../../platform/generated/validators/organizerContactDocument";
import {validatePublicEventPaymentDocument} from
  "../../../platform/generated/validators/publicEventPaymentDocument";
import {validateOrganizerEventOfferPaymentDocument} from
  "../../../platform/generated/validators/organizerEventOfferPaymentDocument";
import {validateOrganizerFormPaymentDocument} from
  "../../../platform/generated/validators/organizerFormPaymentDocument";

export const hostSaleViewsCollection = "hostSaleViews";

/** Checkouts paid into the organizer's own provider account. */
const paymentValidators: Record<SalePurpose, ValidateFunction<object>> = {
  publicEvent: validatePublicEventPaymentDocument,
  offer: validateOrganizerEventOfferPaymentDocument,
  form: validateOrganizerFormPaymentDocument,
};

export const salePurposes: ReadonlySet<unknown> =
  new Set(Object.keys(paymentValidators));

const isSalePurpose = (value: unknown): value is SalePurpose =>
  salePurposes.has(value);

type Raw = Record<string, unknown>;
type SalePurpose = HostSaleViewDocument["purpose"];

const nameMaxLength = 160;
const maxMinor = 100_000_000;

const nonEmpty = (value: unknown): value is string =>
  typeof value === "string" && value.length > 0;

/**
 * A shown name: trimmed, clipped to 160 characters, null when empty.
 * @param {unknown} value The source value.
 * @return {string|null} The name.
 */
function shownName(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  if (!trimmed) return null;
  return Array.from(trimmed).slice(0, nameMaxLength).join("").trim() || null;
}

/**
 * A money field in minor units, or an error when it is not one.
 * @param {unknown} value The source value.
 * @param {string} field Its name, for the error.
 * @return {number} The amount.
 */
function minor(value: unknown, field: string): number {
  if (typeof value !== "number" || !Number.isInteger(value) || value < 0 ||
      value > maxMinor) {
    throw new Error(`Sale payment ${field} is not an amount in minor units.`);
  }
  return value;
}

/**
 * Places a website ticket bought: a missing count is one place.
 * @param {unknown} value The payment's placeCount.
 * @return {number} The places.
 */
function placesOf(value: unknown): number {
  if (value === undefined || value === null) return 1;
  if (typeof value !== "number" || !Number.isInteger(value) || value < 1 ||
      value > 20) {
    throw new Error("Sale payment placeCount is not 1 to 20.");
  }
  return value;
}

/**
 * The name an organizer's own contact shows, or null when the contact is
 * missing, deleted or another organizer's.
 * @param {Raw|undefined} contact The organizerContacts document.
 * @param {string} organizerId The payment's organizer.
 * @return {string|null} The name.
 */
function contactName(contact: Raw | undefined, organizerId: string):
  string | null {
  if (!contact || contact.organizerId !== organizerId ||
      (contact.deletedAt !== undefined && contact.deletedAt !== null)) {
    return null;
  }
  return shownName(contact.displayNameOverride) ??
    shownName(contact.displayName);
}

/**
 * Reads one guest payment's sale view inside a transaction, without writing,
 * or null when the document is absent, is not a checkout into the
 * organizer's own account (native bookings are collected by Catch), has no
 * organizer or was never captured. An offer also reads its event, for the
 * name, and the organizer's contact, for the guest's name. Phone, email,
 * answers, routing, provider order and refund ids, the connection, the
 * account and Catch's commission never appear.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {FirebaseFirestore.Transaction} tx The read transaction.
 * @param {string} paymentId The guestPayments id.
 * @return {Promise<HostSaleViewDocument|null>} The view.
 */
export async function readHostSaleView(
  db: FirebaseFirestore.Firestore, tx: FirebaseFirestore.Transaction,
  paymentId: string): Promise<HostSaleViewDocument | null> {
  const snapshot = await tx.get(db.collection(GUEST_PAYMENTS).doc(paymentId));
  const stored = snapshot.data()?.purpose;
  if (!isSalePurpose(stored)) return null;
  const payment = readRecordIfAny(snapshot,
    paymentValidators[stored]) as Raw | undefined;
  if (!payment ||
      !nonEmpty(payment.organizerId) ||
      !(payment.capturedAt instanceof Timestamp)) {
    return null;
  }
  const purpose = stored;
  const organizerId = payment.organizerId;
  const currency = payment.currency;
  if (typeof currency !== "string" || !/^[A-Z]{3}$/u.test(currency)) {
    throw new Error("Sale payment currency is not a currency code.");
  }
  const amountMinor = minor(payment.amountPaise, "amountPaise");
  const refundedMinor = Math.min(
    minor(payment.refundedAmountPaise ?? 0, "refundedAmountPaise"),
    amountMinor);
  const fees = payment.providerFees as Raw | undefined | null;
  const providerFeeMinor = minor(fees?.feePaise ?? 0, "providerFees.feePaise");
  const capturedAtMillis = payment.capturedAt.toMillis();
  const eventId = purpose !== "form" && nonEmpty(payment.eventId) ?
    payment.eventId : null;

  let itemName: string | null;
  let guestName: string | null;
  if (purpose === "publicEvent") {
    itemName = shownName(payment.eventName);
    guestName = shownName(payment.displayName);
  } else if (purpose === "offer") {
    const contactId = payment.contactId;
    const [event, contact] = await Promise.all([
      eventId ? tx.get(db.collection("events").doc(eventId)) : null,
      nonEmpty(contactId) ?
        tx.get(db.collection("organizerContacts").doc(contactId)) : null,
    ]);
    itemName = shownName(readRecordIfAny(event,
      validateEventDocument)?.name);
    guestName = contactName(readRecordIfAny(contact,
      validateOrganizerContactDocument), organizerId);
  } else {
    itemName = shownName(payment.description);
    const identity = payment.identity as Raw | undefined | null;
    guestName = identity?.origin === "anonymous" ? null :
      shownName(identity?.displayName);
  }

  return {organizerId, paymentId, purpose,
    month: monthOf(capturedAtMillis), capturedAtMillis, currency,
    amountMinor, refundedMinor, providerFeeMinor,
    netMinor: amountMinor - refundedMinor - providerFeeMinor,
    placeCount: purpose === "publicEvent" ? placesOf(payment.placeCount) : 1,
    status: refundedMinor === 0 ? "paid" :
      refundedMinor >= amountMinor ? "refunded" : "partRefunded",
    eventId, itemName, guestName,
    providerPaymentId: nonEmpty(payment.providerPaymentId) ?
      payment.providerPaymentId : null,
    version: 1};
}

/**
 * Rewrites one guest payment's sale view from its sources, writing only on
 * change, and removes it when the payment is gone or is not a captured sale.
 * A payment that fails its contract is logged and keeps its previous view
 * rather than blocking a trigger retry loop; the nightly data validation
 * reports the document.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} paymentId The guestPayments id.
 * @return {Promise<void>} Resolves once the view matches its sources.
 */
export async function reconcileSaleView(
  db: FirebaseFirestore.Firestore, paymentId: string): Promise<void> {
  await db.runTransaction(async (tx) => {
    const ref = db.collection(hostSaleViewsCollection).doc(paymentId);
    const old = await tx.get(ref);
    let next: HostSaleViewDocument | null;
    try {
      next = await readHostSaleView(db, tx, paymentId);
    } catch (error) {
      logger.warn("Sale view kept a payment that fails its contract.",
        {paymentId,
          reason: error instanceof Error ? error.message : String(error)});
      return;
    }
    if (isDeepStrictEqual(old.data() ?? null, next)) return;
    if (next) tx.set(ref, next);
    else if (old.exists) tx.delete(ref);
  });
}
