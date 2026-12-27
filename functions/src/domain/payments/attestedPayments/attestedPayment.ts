import {createHash} from "node:crypto";
import type {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {
  referenceLooksRight, type TransferRail, transferRailsForCountry,
} from "../../../platform/payments/paymentsCatalog";
import type {AttestedGuestPaymentDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateAttestedGuestPaymentDocument} from
  "../../../platform/generated/validators/attestedGuestPaymentDocument";
import {
  ATTESTED_GUEST_PAYMENT_ID_PREFIX, ATTESTED_GUEST_PAYMENT_PURPOSE,
} from "../guestPayments";

/**
 * A payment the organizer collected themselves and confirms
 * (contracts/firestore/attested_guest_payments.schema.json): pure rules for
 * its id, its reference, a new pending record and its one decision. The
 * store (attestedPaymentStore.ts) owns reads and writes.
 */
export type AttestedPayment = AttestedGuestPaymentDocument;
export type AttestedMethod = AttestedPayment["method"];
/** What a payment is for: an offer generation, or one entry at a door. */
export type AttestedSubject = AttestedPayment["for"];
export type PaymentReference = AttestedPayment["reference"];
export type AttestedDecision = Exclude<AttestedPayment["status"], "pending">;

const noteMaxLength = 500;
/** The offer's own evidence limit, so any reference an offer keeps saves. */
const referenceMaxLength = 240;

function refuse(message: string): never {
  throw new HttpsError("invalid-argument", message);
}

/**
 * The one record for an offer generation: ap_ and the first 32 hex
 * characters of a SHA-256 over the offer id and generation, so a retried
 * or replayed request lands on the same document.
 * @param {string} offerId The offer.
 * @param {number} generation The offer's generation.
 * @return {string} The guestPayments id.
 */
export function attestedPaymentId(offerId: string, generation: number):
  string {
  if (typeof offerId !== "string" || offerId.length === 0 ||
      offerId.length > 180 || !Number.isSafeInteger(generation) ||
      generation < 1) {
    refuse("Invalid offer for a payment record.");
  }
  return hashedId([offerId, generation]);
}

const hashedId = (parts: readonly (string | number)[]): string =>
  ATTESTED_GUEST_PAYMENT_ID_PREFIX + createHash("sha256")
    .update(JSON.stringify(parts)).digest("hex").slice(0, 32);

/**
 * The one record for what a payment is for. An offer keeps its own id; a
 * door entry's id also covers its kind, the guest and the staff device's
 * operation id, so an offline retry lands on the same document.
 * @param {AttestedSubject} subject What the payment is for.
 * @return {string} The guestPayments id.
 */
export function attestedSubjectPaymentId(subject: AttestedSubject): string {
  switch (subject.kind) {
  case "offer":
    return attestedPaymentId(subject.offerId, subject.generation);
  case "eventDoor":
    return hashedId([subject.kind, subject.attendeeId, subject.operationId]);
  case "programDoor":
    return hashedId([subject.kind, subject.programId, subject.functionId,
      subject.guestId, subject.operationId]);
  }
}

/** A checked reference, and whether it fits its rail's pattern. */
export interface CheckedReference {
  reference: PaymentReference;
  /**
   * False only for a transfer reference that misses its rail's reference
   * pattern, so a screen can warn the host; it is still accepted, since
   * apps show different IDs (see referenceLooksRight).
   */
  looksRight: boolean;
}

/**
 * A reference that fits how the guest paid, trimmed. A local transfer
 * names a rail the catalog offers in the organizer's country and quotes a
 * transfer reference; one that misses the rail's reference pattern is
 * accepted and reported as not looking right. Where the catalog offers no
 * rail (the US, say, or an organizer with no known country) a local
 * transfer names none, so an off-checkout payment is never refused for a
 * rail nobody could pick. A payment link
 * quotes the page's reference, or the record's own id when the page gave
 * none. Cash quotes the record's own id. Only a local transfer names a
 * rail.
 * @param {string|null} countryIsoCode The organizer's country.
 * @param {AttestedMethod} method How the guest paid.
 * @param {string|null} rail The transfer rail, for localTransfer.
 * @param {PaymentReference} reference The quoted reference.
 * @return {CheckedReference} The reference, trimmed, and whether it looks
 *   right.
 */
export function validateReference(countryIsoCode: string | null,
  method: AttestedMethod, rail: string | null,
  reference: PaymentReference): CheckedReference {
  const value = typeof reference?.value === "string" ?
    reference.value.trim() : "";
  if (!value || value.length > referenceMaxLength) {
    refuse("Enter the payment reference.");
  }
  const trimmed = {kind: reference.kind, value};
  if (method !== "localTransfer") {
    if (rail !== null) refuse("Only a transfer names a transfer method.");
    const allowed: PaymentReference["kind"][] = method === "paymentLink" ?
      ["paymentLink", "paymentRecord"] : ["paymentRecord"];
    if (!allowed.includes(reference.kind)) {
      refuse("That reference does not fit how the guest paid.");
    }
    return {reference: trimmed, looksRight: true};
  }
  if (reference.kind !== "transfer") {
    refuse("A transfer needs its transfer reference.");
  }
  const rails: string[] = countryIsoCode === null ? [] :
    transferRailsForCountry(countryIsoCode);
  if (rail === null && rails.length === 0) {
    return {reference: trimmed, looksRight: true};
  }
  if (rail === null || !rails.includes(rail)) {
    refuse("That transfer method is not available in this country.");
  }
  return {reference: trimmed,
    looksRight: referenceLooksRight(rail as TransferRail, value) !== false};
}

export interface PendingAttestedPaymentInput {
  offerId: string;
  generation: number;
  organizerId: string;
  eventId: string;
  contactId: string;
  responseId: string | null;
  countryIsoCode: string | null;
  method: AttestedMethod;
  rail: string | null;
  reference: PaymentReference;
  amountMinor: number;
  currency: string;
  termsRevision: number;
  termsHash: string;
  recordedByUid: string;
  note: string | null;
}

function noteOf(value: string | null | undefined): string | null {
  const note = typeof value === "string" ? value.trim() : "";
  if (note.length > noteMaxLength) refuse("Keep the note shorter.");
  return note || null;
}

/**
 * The contract's own check, as a refusal.
 * @param {AttestedPayment} payment The record.
 * @return {AttestedPayment} The same record.
 */
function checked(payment: AttestedPayment): AttestedPayment {
  if (!validateAttestedGuestPaymentDocument(payment)) {
    refuse("Invalid payment record.");
  }
  return payment;
}

/**
 * A new record, pending until the organizer decides, with its id.
 * @param {PendingAttestedPaymentInput} input What was paid and how.
 * @param {Timestamp} now The write time.
 * @return {object} The id and the record.
 */
export function pendingAttestedPayment(input: PendingAttestedPaymentInput,
  now: Timestamp): {paymentId: string; payment: AttestedPayment} {
  const paymentId = attestedPaymentId(input.offerId, input.generation);
  const {reference} = validateReference(input.countryIsoCode, input.method,
    input.rail, input.reference);
  return {paymentId, payment: checked({
    purpose: ATTESTED_GUEST_PAYMENT_PURPOSE,
    for: {kind: "offer", offerId: input.offerId,
      generation: input.generation},
    organizerId: input.organizerId, eventId: input.eventId,
    contactId: input.contactId, responseId: input.responseId,
    method: input.method, confirmation: "hostAttested", rail: input.rail,
    reference, amountMinor: input.amountMinor, currency: input.currency,
    termsRevision: input.termsRevision, termsHash: input.termsHash,
    status: "pending", recordedByUid: input.recordedByUid,
    recordedAtMillis: now.toMillis(), attestedByUid: null,
    attestedAtMillis: null, statementChecked: false,
    note: noteOf(input.note), refundedAmountMinor: 0, refunds: [],
    createdAt: now, updatedAt: now,
  })};
}

export interface DoorPaymentInput {
  subject: Exclude<AttestedSubject, {kind: "offer"}>;
  organizerId: string;
  /** The event, or null at a program function's door. */
  eventId: string | null;
  countryIsoCode: string | null;
  method: Extract<AttestedMethod, "localTransfer" | "cash">;
  /** The transfer rail; null for cash. */
  rail: string | null;
  /** The transfer's reference; null for cash, which quotes the record. */
  reference: string | null;
  amountMinor: number;
  currency: string;
  recordedByUid: string;
  note: string | null;
}

/**
 * Money staff took at a door, with its id. Staff had the cash in hand or saw
 * the transfer, so it is received at once by the person who recorded it;
 * nobody has checked it against a statement yet.
 * @param {DoorPaymentInput} input What was taken, how and by whom.
 * @param {Timestamp} now The write time.
 * @return {object} The id, the record and whether its reference looks right.
 */
export function receivedDoorPayment(input: DoorPaymentInput, now: Timestamp):
  {paymentId: string; payment: AttestedPayment; looksRight: boolean} {
  const paymentId = attestedSubjectPaymentId(input.subject);
  if (input.method === "cash" && input.reference !== null) {
    refuse("Cash has no transfer reference.");
  }
  const {reference, looksRight} = validateReference(input.countryIsoCode,
    input.method, input.rail, input.method === "cash" ?
      {kind: "paymentRecord", value: paymentId} :
      {kind: "transfer", value: input.reference ?? ""});
  return {paymentId, looksRight, payment: checked({
    purpose: ATTESTED_GUEST_PAYMENT_PURPOSE, for: input.subject,
    organizerId: input.organizerId, eventId: input.eventId,
    contactId: null, responseId: null,
    method: input.method, confirmation: "hostAttested", rail: input.rail,
    reference, amountMinor: input.amountMinor, currency: input.currency,
    termsRevision: null, termsHash: null,
    status: "received", recordedByUid: input.recordedByUid,
    recordedAtMillis: now.toMillis(), attestedByUid: input.recordedByUid,
    attestedAtMillis: now.toMillis(), statementChecked: false,
    note: noteOf(input.note), refundedAmountMinor: 0, refunds: [],
    createdAt: now, updatedAt: now,
  })};
}

/**
 * A stored record when it is one, under its own id; null otherwise.
 * @param {unknown} raw The stored document.
 * @param {string} paymentId Its id.
 * @return {AttestedPayment|null} The record.
 */
export function parseAttestedPayment(raw: unknown, paymentId: string):
  AttestedPayment | null {
  if (!validateAttestedGuestPaymentDocument(raw)) return null;
  const payment = raw as unknown as AttestedPayment;
  if (attestedSubjectPaymentId(payment.for) !== paymentId ||
      payment.refundedAmountMinor > payment.amountMinor) return null;
  return payment;
}

export interface AttestedDecisionInput {
  status: AttestedDecision;
  byUid: string;
  statementChecked: boolean;
  /** Replaces the note when given; undefined keeps it. */
  note?: string | null;
}

/**
 * The organizer's one decision on a pending record: received (attest) or
 * rejected. A record already decided is refused, whichever way.
 * @param {AttestedPayment} payment The pending record.
 * @param {AttestedDecisionInput} decision The decision.
 * @param {Timestamp} now The write time.
 * @return {AttestedPayment} The decided record.
 */
export function decideAttestedPayment(payment: AttestedPayment,
  decision: AttestedDecisionInput, now: Timestamp): AttestedPayment {
  if (payment.status !== "pending") {
    throw new HttpsError("failed-precondition",
      `This payment is already marked ${payment.status}.`);
  }
  if (decision.status !== "received" && decision.status !== "rejected") {
    refuse("Mark the payment received or rejected.");
  }
  return checked({...payment, status: decision.status,
    attestedByUid: decision.byUid, attestedAtMillis: now.toMillis(),
    statementChecked: decision.statementChecked === true,
    note: decision.note === undefined ? payment.note : noteOf(decision.note),
    updatedAt: now});
}
