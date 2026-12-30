import {checkoutNextAction, hostedCheckoutNextAction,
  type PaymentNextAction} from "../../payments/checkout/nextAction";
import {assertKhaltiBindingReady} from "../../payments/khalti/khaltiCollection";
import {assertStripeBindingReady, isStripeRoute} from
  "../../payments/stripe/stripeCollection";
import {HttpsError} from "firebase-functions/v2/https";
import type {GetOrganizerFormPaymentCallableResponse} from
  "../../../platform/generated/getOrganizerFormPaymentCallableResponse";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {assertPaymentRouteSnapshot} from "../../payments/paymentRouting";
import {organizerFormResponseReceipt} from
  "../organizerFormResponses";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormResponseDocument} from
  "../../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../../platform/generated/validators/organizerFormVersionDocument";
import {validateOrganizerPaymentConnectionDocument} from
  "../../../platform/generated/validators/organizerPaymentConnectionDocument";

/** Never expose an order unless this caller owns its frozen submission. */
export async function projectFormPayment(input: {
  db: FirebaseFirestore.Firestore; paymentId: string; payment: Payment;
  respondentUid: string; now?: number;
}): Promise<GetOrganizerFormPaymentCallableResponse> {
  const {db, payment, paymentId, respondentUid} = input;
  if (payment.respondentUid !== respondentUid) {
    throw new HttpsError("permission-denied", "Payment unavailable.");
  }
  let receipt: GetOrganizerFormPaymentCallableResponse["receipt"] = null;
  let checkout: GetOrganizerFormPaymentCallableResponse["checkout"] = null;
  let hosted: PaymentNextAction | null = null;
  if (payment.responseId) {
    const [responseSnap, versionSnap] = await Promise.all([
      db.collection("organizerFormResponses").doc(payment.responseId).get(),
      db.collection("organizerFormVersions").doc(payment.versionId).get(),
    ]);
    const response = readRecord(responseSnap,
      validateOrganizerFormResponseDocument);
    const version = readRecord(versionSnap,
      validateOrganizerFormVersionDocument);
    if (response.respondentUid !== respondentUid ||
        response.formId !== payment.formId ||
        response.versionId !== payment.versionId ||
        response.organizerId !== payment.organizerId ||
        version.organizerId !== payment.organizerId ||
        version.formId !== payment.formId) {
      throw new HttpsError("internal", "Payment receipt unavailable.");
    }
    receipt = await organizerFormResponseReceipt(db, payment.responseId,
      response, version, null);
  } else if (["checkoutReady", "failed"].includes(payment.status) &&
      payment.providerOrderId &&
      !payment.reservationReleased &&
      payment.checkoutExpiresAt.toMillis() > (input.now ?? Date.now())) {
    let checkoutKey: string | null = null;
    if (payment.routing) {
      assertPaymentRouteSnapshot(payment.routing, {
        organizerId: payment.organizerId, purpose: "formFee",
        currency: payment.currency, amountMinor: payment.amountPaise});
      if (payment.routing.merchantAccountId !== payment.accountId ||
          payment.routing.selection.mode !== payment.mode) {
        throw new HttpsError("internal", "Payment checkout unavailable.");
      }
      if (payment.routing.selection.route === "razorpayRoute" &&
          payment.connectionId === null) {
        checkoutKey = payment.routing.checkoutKey;
      }
      // A failed hosted checkout (an expired or cancelled Khalti or Stripe
      // page) cannot be paid again; only a ready one names the page.
      const route = payment.routing.selection.route;
      if ((route === "nepalDirect" || isStripeRoute(route)) &&
          payment.status === "checkoutReady" &&
          payment.connectionId === payment.routing.bindingId) {
        const routing = payment.routing;
        const ready = await db.runTransaction((tx) =>
          route === "nepalDirect" ?
            assertKhaltiBindingReady({db, tx, snapshot: routing}) :
            assertStripeBindingReady({db, tx, snapshot: routing}))
          .then(() => true, (error: unknown) => {
            if (error instanceof HttpsError &&
                error.code === "failed-precondition") return false;
            throw error;
          });
        if (ready) {
          hosted = hostedCheckoutNextAction(routing, payment.providerOrderId,
            payment.providerPageUrl);
        }
      }
    }
    if (payment.connectionId && (!payment.routing ||
        payment.routing.selection.route === "razorpayOAuth")) {
      const connection = readRecord(await db
        .collection("organizerPaymentConnections").doc(payment.connectionId)
        .get(),
      validateOrganizerPaymentConnectionDocument);
      if (connection.status === "ready" && !connection.disconnectedAt &&
          connection.organizerId === payment.organizerId &&
          connection.accountId === payment.accountId &&
          connection.mode === payment.mode && connection.publicToken &&
          connection.webhookVerifiedAt && !connection.lastErrorCode &&
          connection.tokenExpiresAt &&
          connection.tokenExpiresAt.toMillis() > (input.now ?? Date.now()) &&
          (!payment.routing ||
            payment.routing.bindingId === payment.connectionId &&
            payment.routing.checkoutKey === connection.publicToken)) {
        checkoutKey = payment.routing?.checkoutKey ?? connection.publicToken;
      }
    }
    if (checkoutKey) {
      checkout = {publicToken: checkoutKey,
        orderId: payment.providerOrderId, amountPaise: payment.amountPaise,
        currency: payment.currency, description: payment.description,
        expiresAtMillis: payment.checkoutExpiresAt.toMillis()};
    }
  }
  return {paymentId, status: payment.status, amountPaise: payment.amountPaise,
    currency: payment.currency, mode: payment.mode,
    refundPolicy: payment.refundPolicy,
    refundedAmountPaise: payment.refundedAmountPaise, checkout,
    ...checkoutNextAction(checkout, hosted), receipt};
}
