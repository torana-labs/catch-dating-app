import {checkoutNextAction, hostedCheckoutNextAction, paysOnHostedPage,
  type PaymentNextAction} from "../../payments/checkout/nextAction";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerEventOfferPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import type {ManageEventOfferCheckoutCallableResponse as Response} from
  "../../../platform/generated/manageEventOfferCheckoutCallableResponse";
import {readVerifiedOfferRecipient} from
  "../organizerEventOfferRecipients/recipientGrant";
import {assertCollectionBindingReady} from
  "../../payments/collectionRouting";

import {offerGuestCancellationQuote} from "./offerCancellationPolicy";
import {type LoadRecipientAuth} from "../../../platform/access/recipientAuth";

/** What the guest is paying for, on the checkout and the provider page. */
export const OFFER_CHECKOUT_TITLE = "Event admission";

/** Account-owned financial history remains readable after invitation expiry. */
export async function projectOfferPayment(input: {
  db: FirebaseFirestore.Firestore; paymentId: string; payment: Payment;
  uid: string; nowMillis: number; loadCurrentAuthUser?: LoadRecipientAuth;
}): Promise<NonNullable<Response["payment"]>> {
  const {db, paymentId, payment, uid, nowMillis} = input;
  if (payment.recipientUid !== uid) {
    throw new HttpsError("permission-denied", "Payment unavailable.");
  }
  let checkout: NonNullable<Response["payment"]>["checkout"] = null;
  let hosted: PaymentNextAction | null = null;
  // A failed hosted checkout (an expired or cancelled provider page)
  // cannot be paid again; a failed SDK attempt can retry on its order.
  const hostedPage = paysOnHostedPage(payment.routing);
  if ((hostedPage ? payment.status === "checkoutReady" :
    ["checkoutReady", "failed"].includes(payment.status)) &&
      !payment.capturedAt && !payment.admissionReceiptId &&
      !payment.reservationReleased && payment.providerOrderId &&
      (hostedPage || typeof payment.routing.checkoutKey === "string") &&
      payment.checkoutExpiresAt.toMillis() > nowMillis) {
    try {
      await db.runTransaction(async (tx) => {
        await readVerifiedOfferRecipient({db, tx, grantId: payment.grantId,
          uid, nowMillis, loadCurrentAuthUser: input.loadCurrentAuthUser});
        await assertCollectionBindingReady({db, tx,
          snapshot: payment.routing, nowMillis});
      });
      if (hostedPage) {
        hosted = hostedCheckoutNextAction(payment.routing,
          payment.providerOrderId, payment.providerPageUrl);
      } else if (typeof payment.routing.checkoutKey === "string") {
        checkout = {publicToken: payment.routing.checkoutKey,
          orderId: payment.providerOrderId, amountPaise: payment.amountPaise,
          currency: payment.currency, description: OFFER_CHECKOUT_TITLE,
          expiresAtMillis: payment.checkoutExpiresAt.toMillis()};
      }
    } catch (error) {
      if (!(error instanceof HttpsError) ||
          !["failed-precondition", "permission-denied"].includes(error.code)) {
        throw error;
      }
    }
  }
  let cancellationQuote = offerGuestCancellationQuote(payment, nowMillis);
  if (cancellationQuote) {
    const [eventSnap, attendeeSnap] = await Promise.all([
      db.collection("events").doc(payment.eventId).get(),
      db.collection("organizerFormAdmissionReceipts")
        .doc(payment.admissionReceiptId!).get(),
    ]);
    const event = eventSnap.data();
    const attendeeId = attendeeSnap.data()?.attendeeId;
    const attendee = typeof attendeeId === "string" ?
      (await db.collection("eventAttendees").doc(attendeeId).get()).data() :
      null;
    const start = event?.startTime?.toMillis?.();
    if (event?.status !== "active" || !Number.isSafeInteger(start) ||
        start <= nowMillis || attendee?.status !== "registered" ||
        attendee.linkedUid !== uid || attendee.eventId !== payment.eventId) {
      cancellationQuote = null;
    }
  }
  return {paymentId, eventId: payment.eventId, status: payment.status,
    amountPaise: payment.amountPaise,
    currency: payment.currency, mode: payment.routing.selection.mode,
    refundedAmountPaise: payment.refundedAmountPaise,
    cancellationReason: payment.cancellation?.reason ?? null,
    cancellationPolicy: payment.cancellationPolicy ?? null, cancellationQuote,
    expiresAtMillis: payment.checkoutExpiresAt.toMillis(), checkout,
    ...checkoutNextAction(checkout, hosted)};
}
