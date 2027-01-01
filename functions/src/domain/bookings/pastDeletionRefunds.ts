import {HttpsError} from "firebase-functions/v2/https";
import type {EventBookingDocument, EventDocument, PaymentDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {eventParticipationId} from
  "../../platform/access/relationshipDocuments";
import {requireDoc} from "../../platform/callables/validation";
import {attendeeRefundInPaise, eventPolicyFromEvent} from
  "../events/eventPolicy";
import {bookingPaymentRef, bookingPayments} from "../payments/bookingPayments";
import {GUEST_PAYMENTS} from "../payments/guestPayments";
import {planLegacyCancellationRefund,
  type LegacyRazorpayRefundAuthorization} from
  "../payments/legacyRefunds/intent";
import {eventGuestCancellationQuote} from
  "./eventCheckout/eventCancellationPolicy";
import type {cancelPaidEventAdmission} from
  "./eventCheckout/eventPaymentCancellation";
import type {EventSeatPaymentState} from "./eventCheckout/eventPaymentState";

type Db = FirebaseFirestore.Firestore;
type Source = "payments" | "publicEvent" | "offer";

/** A paid booking someone still had when their account was deleted. */
export interface PastDeletionRefund {
  source: Source;
  paymentId: string;
  eventId: string;
  eventName: string | null;
  organizerId: string | null;
  providerPaymentId: string | null;
  status: string;
  currency: string;
  /** When the account was deleted: the moment its booking would have ended. */
  deletedAtMillis: number;
  /** What the event's own rules gave back at that moment. */
  refundMinor: number;
  /** Something in the records doesn't fit, so a person has to look. */
  unclear: boolean;
}

/** What is owed, or null when nothing is. */
type Assessment = Pick<PastDeletionRefund, "refundMinor" | "unclear"> | null;

const millisOf = (value: unknown): number | null =>
  (value as {toMillis?: () => number} | undefined)?.toMillis?.() ?? null;

function assessInApp(payment: PaymentDocument, paymentId: string,
  event: EventDocument | undefined, booking: EventBookingDocument | undefined,
  deletedAtMillis: number): Assessment {
  // A saved refund, whatever its size, settled this booking already.
  if (payment.status !== "completed" || payment.cancellationRefund ||
      payment.signUpFailed) return null;
  const unclear = {refundMinor: payment.amount, unclear: true};
  const startsAt = millisOf(event?.startTime);
  if (!event || startsAt === null) return unclear;
  // The host's own cancellation pays everything back, and its job finds this
  // payment by itself. Only Razorpay payments have such a job.
  if (event.status === "cancelled") {
    return payment.provider === "stripe" ? unclear : null;
  }
  if (startsAt <= deletedAtMillis) return null;
  let refundMinor: number;
  try {
    refundMinor = attendeeRefundInPaise({
      policy: eventPolicyFromEvent(event), paidAmountInPaise: payment.amount,
      startTimeMillis: startsAt, nowMillis: deletedAtMillis});
  } catch {
    // An old event without readable terms must not hide everyone else's.
    return unclear;
  }
  if (refundMinor <= 0) return null;
  if (!booking || booking.paymentId !== paymentId) return unclear;
  return booking.status !== "deleted" || booking.cancelledAt ? null :
    {refundMinor, unclear: false};
}

function assessCheckout(payment: EventSeatPaymentState,
  event: EventDocument | undefined, rows: FirebaseFirestore.DocumentData[],
  deletedAtMillis: number): Assessment {
  if (payment.status !== "admitted" || payment.cancellation) return null;
  const unclear = {refundMinor: payment.amountPaise, unclear: true};
  if (!event) return unclear;
  if (event.status === "cancelled") return null;
  const startsAt = payment.cancellationPolicy?.eventStartsAtMillis;
  if (startsAt !== undefined && startsAt <= deletedAtMillis) return null;
  const quote = eventGuestCancellationQuote(payment, deletedAtMillis);
  if (!quote) return unclear;
  if (quote.refundAmountPaise <= 0) return null;
  // Someone let in came after all; a cancelled row was settled by the host.
  if (rows.length === 1 && rows[0].status !== "registered") return null;
  // The same phone may have signed up again and taken the booking over.
  return rows.length !== 1 || rows[0].linkedUid ? unclear :
    {refundMinor: quote.refundAmountPaise, unclear: false};
}

// Oldest first: whoever is deleted from now on is refunded by the deletion.
const maxDeletions = 1000;
const perQuery = 30;

/**
 * Every refund still owed to people whose account was deleted before a
 * deletion cancelled their bookings. It only reads. A payment leaves this
 * list as soon as its refund is saved.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @return {Promise<PastDeletionRefund[]>} What is owed.
 */
export async function pastDeletionRefunds(db: Db):
  Promise<PastDeletionRefund[]> {
  const deletions = (await db.collection("deletedUsers").orderBy("deletedAt")
    .limit(maxDeletions).get()).docs
    // One still under way settles its own bookings.
    .filter((doc) => doc.data().status !== "processing");
  const groups = Array.from({length: Math.ceil(deletions.length / perQuery)},
    (_, index) => deletions.slice(index * perQuery, (index + 1) * perQuery));
  const found = await Promise.all(groups.map(async (group) => {
    const uids = group.map((doc) => doc.id);
    const deletedAt = new Map(group.map((doc) =>
      [doc.id, millisOf(doc.data().deletedAt)!]));
    const [inApp, checkouts] = await Promise.all([
      bookingPayments(db).where("userId", "in", uids)
        .where("status", "==", "completed").limit(500).get(),
      db.collection(GUEST_PAYMENTS).where("recipientUid", "in", uids)
        .where("status", "==", "admitted").limit(500).get(),
    ]);
    return Promise.all([
      ...inApp.docs.map((doc) => owedInApp(db, doc, deletedAt)),
      ...checkouts.docs.map((doc) => owedCheckout(db, doc, deletedAt)),
    ]);
  }));
  return found.flat().filter((refund) => refund !== null);
}

const eventOf = async (db: Db, eventId: string) =>
  (await db.collection("events").doc(eventId).get()).data() as
    EventDocument | undefined;

async function owedInApp(db: Db, doc: FirebaseFirestore.DocumentSnapshot,
  deletedAt: Map<string, number>): Promise<PastDeletionRefund | null> {
  const payment = doc.data() as PaymentDocument;
  const deletedAtMillis = millisOf(payment.userDeletedAt) ??
    deletedAt.get(payment.userId)!;
  const [event, booking] = await Promise.all([eventOf(db, payment.eventId),
    db.collection("eventBookings")
      .doc(eventParticipationId(payment.eventId, payment.userId)).get()]);
  const owed = assessInApp(payment, doc.id, event,
    booking.data() as EventBookingDocument | undefined, deletedAtMillis);
  return owed && {...owed, source: "payments", paymentId: doc.id,
    eventId: payment.eventId, eventName: event?.name ?? null,
    organizerId: event?.organizerId ?? null,
    providerPaymentId: payment.providerPaymentId ?? payment.paymentId,
    status: payment.status, currency: payment.currency, deletedAtMillis};
}

async function owedCheckout(db: Db, doc: FirebaseFirestore.DocumentSnapshot,
  deletedAt: Map<string, number>): Promise<PastDeletionRefund | null> {
  const payment = doc.data() as EventSeatPaymentState & {purpose: string};
  const {purpose, eventId} = payment;
  if (purpose !== "publicEvent" && purpose !== "offer") return null;
  const deletedAtMillis = deletedAt.get(payment.recipientUid)!;
  const [event, rows] = await Promise.all([eventOf(db, eventId),
    db.collection("eventAttendees").where("eventId", "==", eventId)
      .where("revenueOrderReference", "==", payment.providerOrderId)
      .limit(2).get()]);
  const owed = assessCheckout(payment, event,
    rows.docs.map((row) => row.data()), deletedAtMillis);
  return owed && {...owed, source: purpose, paymentId: doc.id, eventId,
    eventName: event?.name ?? null, organizerId: payment.organizerId,
    providerPaymentId: payment.providerPaymentId, status: payment.status,
    currency: payment.currency, deletedAtMillis};
}

/** The provider's proof and the paths that cancel a checkout's booking. */
export interface PastDeletionRefundDeps {
  authorizeRazorpayRefund: (payment: PaymentDocument) =>
    Promise<LegacyRazorpayRefundAuthorization>;
  cancelPaidAdmission: Record<"publicEvent" | "offer", (input: Pick<
    Parameters<typeof cancelPaidEventAdmission>[0],
    "db" | "paymentId" | "nowMillis" | "pastDeletion">) => Promise<boolean>>;
}

/**
 * Cancels one of these bookings as it would have been cancelled then, and
 * saves its refund in the same transaction. The payment jobs pay it out. The
 * amount must still be the one staff saw, and a booking whose refund is
 * saved already is refused, so it can never be refunded twice.
 */
export async function startPastDeletionRefund(input: {
  db: Db; refund: PastDeletionRefund; nowMillis: number;
}, deps: PastDeletionRefundDeps): Promise<void> {
  const {db, refund, nowMillis} = input;
  if (refund.unclear) changed();
  if (refund.source !== "payments") {
    const cancelled = await deps.cancelPaidAdmission[refund.source]({db,
      paymentId: refund.paymentId, nowMillis, pastDeletion: {
        deletedAtMillis: refund.deletedAtMillis,
        expectedRefundAmountPaise: refund.refundMinor}});
    if (!cancelled) changed();
    return;
  }
  const ref = bookingPaymentRef(db, refund.paymentId);
  const before = requireDoc<PaymentDocument>(await ref.get(),
    "PaymentDocument");
  const razorpayAuthorization = (before.provider ?? "razorpay") ===
    "razorpay" ? await deps.authorizeRazorpayRefund(before) : undefined;
  await db.runTransaction(async (tx) => {
    const payment = requireDoc<PaymentDocument>(await tx.get(ref),
      "PaymentDocument");
    const [event, booking] = await Promise.all([
      tx.get(db.collection("events").doc(payment.eventId)),
      tx.get(db.collection("eventBookings")
        .doc(eventParticipationId(payment.eventId, payment.userId)))]);
    const owed = assessInApp(payment, ref.id,
      event.data() as EventDocument | undefined,
      booking.data() as EventBookingDocument | undefined,
      refund.deletedAtMillis);
    if (!owed || owed.unclear || owed.refundMinor !== refund.refundMinor) {
      changed();
    }
    tx.update(ref, {cancellationRefund: planLegacyCancellationRefund({
      payment, reason: "guestCancelled",
      targetAmountMinor: owed.refundMinor, nowMillis,
      razorpayAuthorization})});
  });
}

function changed(): never {
  throw new HttpsError("failed-precondition",
    "This refund has changed. Reload Money before you send it.");
}
