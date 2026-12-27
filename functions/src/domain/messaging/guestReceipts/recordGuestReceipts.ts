import type {Firestore} from "firebase-admin/firestore";
import {defineProjections} from "../../../platform/dispatch/runtime";
import type {GuestReceiptDocument} from
  "../../../platform/generated/guestReceiptDocument";
import {validateGuestReceiptDocument} from
  "../../../platform/generated/validators/guestReceiptDocument";
import {prepareTransactionalMessages} from "../transactional/enqueue";
import {MESSAGE_LIFETIME_MS} from "../transactional/model";
import {bridgeConfig, lanesFor, type BridgeConfig} from
  "../transactional/config";
import {guestPaymentReceiptInput} from "./guestPaymentInput";
import {
  guestReceiptId,
  plannedReceipts,
  type ReceiptInput,
} from "./receiptInput";

export const GUEST_RECEIPTS = "guestReceipts";

/**
 * Records the receipts one payment write calls for and enqueues each one's
 * lanes on the messaging bridge, in one transaction: a receipt and its
 * messages exist together or not at all. Nothing is written while every lane
 * is off, or for a write older than a message may live. The payment comes in
 * as provider-neutral receipt input, so a host-attested payment record can
 * call this with its own adapter.
 * @param {Firestore} db Firestore.
 * @param {object} input The payment write and when it happened.
 * @return {Promise<string[]>} The receipt ids this write calls for.
 */
export async function recordGuestReceipts(db: Firestore, input: {
  paymentId: string;
  before: ReceiptInput | null;
  after: ReceiptInput | null;
  eventTimeMillis: number;
  now: number;
  config: BridgeConfig;
}): Promise<string[]> {
  const planned = plannedReceipts(input.before, input.after);
  const facts = input.after;
  const lanes = lanesFor(input.config, "guestPaymentReceipt");
  const occurredAt = input.eventTimeMillis;
  if (!facts || planned.length === 0 || lanes.length === 0 ||
      input.now >= occurredAt + MESSAGE_LIFETIME_MS) {
    return [];
  }
  const now = Math.max(input.now, occurredAt);
  return db.runTransaction(async (tx) => {
    const eventSnap = facts.eventId ?
      await tx.get(db.collection("events").doc(facts.eventId)) : null;
    const event = eventSnap?.data();
    const organizerId = facts.organizerId ??
      (typeof event?.organizerId === "string" ? event.organizerId : null);
    const organizerSnap = organizerId ?
      await tx.get(db.collection("organizers").doc(organizerId)) : null;
    const organizerName = typeof organizerSnap?.data()?.name === "string" ?
      String(organizerSnap.data()!.name).trim().slice(0, 160) || null : null;
    const itemName = facts.itemName ??
      (typeof event?.name === "string" && event.name.trim() ?
        event.name.trim().slice(0, 200) : null) ??
      (facts.purpose === "form" ? "your form" :
        facts.purpose === "membership" ? "your membership" : "your booking");
    const prepared = await Promise.all(planned.map(async (receipt) => {
      const receiptId = guestReceiptId(input.paymentId, receipt);
      const ref = db.collection(GUEST_RECEIPTS).doc(receiptId);
      const document: GuestReceiptDocument = {
        schemaVersion: 1,
        receiptId,
        kind: receipt.kind,
        paymentId: input.paymentId,
        purpose: facts.purpose,
        method: facts.method,
        confirmation: facts.confirmation,
        reference: facts.reference,
        organizerId,
        recipientUid: facts.recipientUid,
        organizerName,
        itemName,
        amountMinor: receipt.amountMinor,
        paymentAmountMinor: facts.amountMinor,
        refundedTotalMinor: receipt.kind === "refund" ?
          receipt.refundedTotalMinor : 0,
        currency: facts.currency,
        occurredAtMillis: occurredAt,
        createdAtMillis: now,
      };
      if (!validateGuestReceiptDocument(document)) {
        throw new Error("Invalid guest receipt");
      }
      const [existing, messages] = await Promise.all([
        tx.get(ref),
        prepareTransactionalMessages(db, tx, {
          context: {mode: "live", messageType: "guestPaymentReceipt",
            subjectId: receiptId, uid: facts.recipientUid},
          lanes, createdAt: occurredAt, now}),
      ]);
      return {receiptId, ref, document, existing, messages};
    }));
    for (const item of prepared) {
      if (!item.existing.exists) tx.create(item.ref, item.document);
      item.messages.commit();
    }
    return prepared.map((item) => item.receiptId);
  });
}

/**
 * The receipt projection on guestPayments: convergent, because receipt and
 * message ids come from the payment and the write, and existing ones are
 * left as they are.
 */
export const guestReceiptPaymentProjections = defineProjections(
  "guestPayments", [{
    id: "guestReceipts",
    kind: "projection",
    when: ({documentId, before, after}) => plannedReceipts(
      guestPaymentReceiptInput(documentId, before),
      guestPaymentReceiptInput(documentId, after)).length > 0,
    run: (change, ctx) => recordGuestReceipts(ctx.db, {
      paymentId: change.documentId,
      before: guestPaymentReceiptInput(change.documentId, change.before),
      after: guestPaymentReceiptInput(change.documentId, change.after),
      eventTimeMillis: ctx.eventTime.getTime(),
      now: Date.now(),
      config: bridgeConfig(),
    }),
  }]);
