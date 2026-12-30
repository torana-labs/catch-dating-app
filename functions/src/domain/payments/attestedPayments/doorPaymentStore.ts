import type {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {
  currencyForCountry, currencyMinorUnitExponent,
} from "../../../platform/locations/marketConfig";
import {organizerCountry, parseCollectionMethods} from
  "../../formats/eventSetupDefaults/collectionMethods";
import {referenceLooksRight, type TransferRail} from
  "../../../platform/payments/paymentsCatalog";
import type {OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {
  type AttestedPayment, attestedSubjectPaymentId, type DoorPaymentInput,
  receivedDoorPayment,
} from "./attestedPayment";
import {readAttestedPaymentIn, writeAttestedPaymentIn} from
  "./attestedPaymentStore";
import {offerTransferRail} from "./offerAttestedPayment";

/**
 * Records money staff took at a door (#2986 step 4) for both door systems.
 * Each door's callable checks who may record and that the guest is on that
 * door's list, then calls prepareDoorPaymentIn after its own reads and
 * apply() among its writes.
 */

/** What staff entered, as both door callables receive it. */
export interface DoorPaymentEntry {
  method: "localTransfer" | "cash";
  rail: string | null;
  reference: string | null;
  amountMinor: number;
  currency: string;
  note: string | null;
}

/** The door callables' shared answer. */
export interface DoorPaymentResult {
  paymentId: string;
  alreadyRecorded: boolean;
  referenceLooksRight: boolean;
}

export interface PreparedDoorPayment {
  result: DoorPaymentResult;
  payment: AttestedPayment;
  /** Stages the record; does nothing when it was already recorded. */
  apply: () => void;
}

/**
 * Whether a resend describes the payment already stored. A rail or a note
 * the resend leaves out is not a difference.
 * @param {AttestedPayment} stored The stored record.
 * @param {DoorPaymentEntry} entry What staff sent.
 * @return {boolean} Whether they agree.
 */
function sameEntry(stored: AttestedPayment, entry: DoorPaymentEntry):
  boolean {
  return stored.method === entry.method &&
    stored.amountMinor === entry.amountMinor &&
    stored.currency === entry.currency &&
    (entry.rail === null || stored.rail === entry.rail) &&
    (entry.method === "cash" ||
      stored.reference.value === entry.reference?.trim());
}

/**
 * Reads what a door payment needs and prepares its record. An entry already
 * recorded returns the stored record; the same operation id with different
 * details is refused, so a changed amount is never silently dropped.
 * @param {object} params The transaction, the door entry and who took it.
 * @return {Promise<PreparedDoorPayment>} The result and its staged write.
 */
export async function prepareDoorPaymentIn(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  subject: DoorPaymentInput["subject"];
  organizerId: string;
  organizer: OrganizerDocument;
  eventId: string | null;
  /** The event's own currency; null uses the organizer's country's. */
  priceCurrency: string | null;
  entry: DoorPaymentEntry;
  actorUid: string;
  now: Timestamp;
}): Promise<PreparedDoorPayment> {
  const {db, tx, subject, organizerId, entry, now} = params;
  const paymentId = attestedSubjectPaymentId(subject);
  const [stored, defaultsSnap] = await Promise.all([
    readAttestedPaymentIn(db, tx, paymentId),
    tx.get(db.collection("organizerEventSetupDefaults").doc(organizerId)),
  ]);
  if (stored !== null) {
    if (stored.organizerId !== organizerId || !sameEntry(stored, entry)) {
      throw new HttpsError("failed-precondition",
        "This payment was already recorded with different details.",
        {reason: "recordedDifferently"});
    }
    return {payment: stored, apply: () => undefined, result: {paymentId,
      alreadyRecorded: true, referenceLooksRight: stored.rail === null ||
        referenceLooksRight(stored.rail as TransferRail,
          stored.reference.value) !== false}};
  }
  const countryIsoCode = organizerCountry(params.organizer);
  const expected = params.priceCurrency ?? (countryIsoCode === null ? null :
    currencyForCountry(countryIsoCode));
  if (expected !== null ? entry.currency !== expected :
    currencyMinorUnitExponent(entry.currency) === null) {
    throw new HttpsError("invalid-argument", expected === null ?
      "Choose a currency we know." : `Record the amount in ${expected}.`);
  }
  const defaults = defaultsSnap.data();
  const methods = defaults?.organizerId === organizerId ?
    parseCollectionMethods(defaults.eventSetup?.collectionMethods) : null;
  const rail = entry.rail ?? (entry.method === "cash" ? null :
    offerTransferRail(countryIsoCode, methods?.localTransfer.rail ?? null));
  const {payment, looksRight} = receivedDoorPayment({subject, organizerId,
    eventId: params.eventId, countryIsoCode, method: entry.method, rail,
    reference: entry.reference, amountMinor: entry.amountMinor,
    currency: entry.currency, recordedByUid: params.actorUid,
    note: entry.note}, now);
  return {payment, result: {paymentId, alreadyRecorded: false,
    referenceLooksRight: looksRight},
  apply: () => writeAttestedPaymentIn(db, tx, paymentId, payment, false)};
}
