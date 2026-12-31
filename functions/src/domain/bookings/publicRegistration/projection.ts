import {checkoutNextAction, hostedCheckoutNextAction, paysOnHostedPage,
  type PaymentNextAction, routedProvider} from
  "../../payments/checkout/nextAction";
import type {LoadRecipientAuth} from "../../../platform/access/recipientAuth";
import {HttpsError} from "firebase-functions/v2/https";
import type {PublicEventPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import type {ManagePublicEventCheckoutCallableResponse as Response} from
  "../../../platform/generated/managePublicEventCheckoutCallableResponse";
import {assertCollectionBindingReady} from
  "../../payments/collectionRouting";
import {eventGuestCancellationQuote} from
  "../eventCheckout/eventCancellationPolicy";
import {
  assertCurrentPublicGuest,
  readPublicEventSource,
  publicGuestMembership,
} from "./authority";
import {assertPublicRegistrationPolicy, readPublicWaitlistOfferAccess} from
  "./policy";
import {readPublicPaidAdmission} from "./admissionProof";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
  publicPaymentPlaces,
} from "../../payments/publicEventPayments";

/** Read a current, UID-owned view. No merchant IDs, routing secrets, phone or
 * other guest records leave the callable. Ended payment history stays readable.
 */
export async function projectPublicPayment(input: {
  db: FirebaseFirestore.Firestore;
  tx?: FirebaseFirestore.Transaction;
  eventId?: string;
  organizerId?: string;
  includeCheckout?: boolean;
  paymentId: string;
  uid: string;
  nowMillis: number;
  loadCurrentAuthUser?: LoadRecipientAuth;
}): Promise<Pick<Response, "payment" | "admission">> {
  const {db, paymentId, uid, nowMillis} = input;
  const read = async (tx: FirebaseFirestore.Transaction) => {
    const p = parsePublicPayment(
      (
        await tx.get(
          db.collection(PUBLIC_PAYMENT_COLLECTION).doc(paymentId),
        )
      ).data(),
      paymentId,
    );
    if (p.recipientUid !== uid ||
        input.eventId !== undefined && p.eventId !== input.eventId ||
        input.organizerId !== undefined &&
          p.organizerId !== input.organizerId) {
      throw new HttpsError("permission-denied", "Payment unavailable.");
    }
    let checkout: NonNullable<Response["payment"]>["checkout"] = null;
    let hosted: PaymentNextAction | null = null;
    let admission: Response["admission"] = null;
    // A failed hosted checkout (an expired or cancelled provider page)
    // cannot be paid again; a failed SDK attempt can retry on its order.
    const hostedPage = paysOnHostedPage(p.routing);
    if (
      input.includeCheckout !== false &&
      (hostedPage ? p.status === "checkoutReady" :
        ["checkoutReady", "failed"].includes(p.status)) &&
      !p.capturedAt &&
      !p.admissionReceiptId &&
      !p.reservationReleased &&
      p.providerOrderId &&
      (hostedPage || p.routing.checkoutKey) &&
      p.checkoutExpiresAt.toMillis() > nowMillis
    ) {
      try {
        await assertCurrentPublicGuest({
          db,
          tx,
          uid,
          phoneE164: p.phoneE164,
          loadCurrentAuthUser: input.loadCurrentAuthUser,
        });
        const {event, organizer} = await readPublicEventSource({
          db,
          tx,
          eventId: p.eventId,
        });
        assertPublicRegistrationPolicy(event, organizer, "paid", nowMillis,
          await publicGuestMembership({db, tx, event, uid, nowMillis}),
          await readPublicWaitlistOfferAccess({db, tx, eventId: p.eventId,
            uid, nowMillis}));
        if (
          event.startTime.toMillis() ===
          p.cancellationPolicy.eventStartsAtMillis
        ) {
          await assertCollectionBindingReady({
            db,
            tx,
            snapshot: p.routing,
            nowMillis,
          });
          if (hostedPage) {
            hosted = hostedCheckoutNextAction(p.routing, p.providerOrderId,
              p.providerPageUrl);
          } else if (p.routing.checkoutKey) {
            checkout = {
              publicToken: p.routing.checkoutKey,
              orderId: p.providerOrderId,
              amountPaise: p.amountPaise,
              currency: p.currency,
              description: checkoutDescription(p),
              expiresAtMillis: p.checkoutExpiresAt.toMillis(),
            };
          }
        }
      } catch (error) {
        if (
          !(error instanceof HttpsError) ||
          ![
            "permission-denied",
            "failed-precondition",
            "not-found",
          ].includes(error.code)
        ) {
          throw error;
        }
      }
    }
    let cancellationQuote = eventGuestCancellationQuote(p, nowMillis);
    if (p.status === "admitted") {
      const proof = await readPublicPaidAdmission({
        db,
        tx,
        payment: p,
        paymentId,
      });
      const [event, attendee] = await Promise.all([
        tx.get(db.collection("events").doc(p.eventId)),
        tx.get(db.collection("eventAttendees").doc(proof.attendeeId)),
      ]);
      const row = attendee.data();
      if (
        row?.eventId === p.eventId &&
        row.organizerId === p.organizerId &&
        row.linkedUid === uid &&
        ["registered", "checkedIn"].includes(row.status) &&
        row.revenueOrderReference === p.providerOrderId
      ) {
        admission = {
          eventId: p.eventId,
          attendeeId: proof.attendeeId,
          status: row.status,
          placeCount: publicPaymentPlaces(p).placeCount,
        };
      }
      if (
        !admission ||
        row?.status !== "registered" ||
        event.data()?.status !== "active" ||
        !(event.data()?.startTime?.toMillis?.() > nowMillis)
      ) {
        cancellationQuote = null;
      }
    }
    return {
      payment: paymentProjection(p, paymentId, checkout, hosted,
        cancellationQuote),
      admission,
    };
  };
  return input.tx ? read(input.tx) : db.runTransaction(read);
}

/** The provider sheet names the party size so the guest sees what they pay
 * for; one place keeps the plain event name. */
function checkoutDescription(p: Payment): string {
  const {placeCount} = publicPaymentPlaces(p);
  return placeCount > 1 ? `${p.eventName} · ${placeCount} places` :
    p.eventName;
}

function paymentProjection(
  p: Payment,
  paymentId: string,
  checkout: NonNullable<Response["payment"]>["checkout"],
  hosted: PaymentNextAction | null,
  cancellationQuote: NonNullable<Response["payment"]>["cancellationQuote"],
): NonNullable<Response["payment"]> {
  const {placeCount, unitAmountPaise, memberPlaceCount, guestUnitAmountPaise} =
    publicPaymentPlaces(p);
  return {
    paymentId,
    status: p.status,
    amountPaise: p.amountPaise,
    placeCount,
    unitAmountPaise,
    ...(memberPlaceCount === 1 ? {memberPlaceCount, guestUnitAmountPaise} :
      {}),
    currency: p.currency,
    provider: routedProvider(p.routing),
    mode: p.routing.selection.mode,
    refundedAmountPaise: p.refundedAmountPaise,
    cancellationReason: p.cancellation?.reason ?? null,
    cancellationPolicy: p.cancellationPolicy,
    cancellationQuote,
    expiresAtMillis: p.checkoutExpiresAt.toMillis(),
    checkout,
    ...checkoutNextAction(checkout, hosted),
    eventId: p.eventId,
    eventName: p.eventName,
    startTimeMillis: p.cancellationPolicy.eventStartsAtMillis,
  };
}
