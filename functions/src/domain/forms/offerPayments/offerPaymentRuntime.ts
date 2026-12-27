import {eventPaymentProviderFor} from "../../bookings/eventCheckout/eventPaymentRuntime";
import {collectionRoutingDefaults,
  type CollectionRoutingDeps} from "../../payments/collectionRouting";
import {brandWebUrl} from "../../../platform/generated/brand";
import {OfferPaymentProcessor} from "./offerPaymentProcessor";
import {OFFER_CHECKOUT_TITLE} from "./offerPaymentProjection";
import {OFFER_PAYMENT_COLLECTION, parseOfferPayment} from
  "./offerPaymentReservation";

/** Source adapter validates the full offer ledger before merchant recovery. */
export async function offerPaymentDependenciesFor(input: {
  db: FirebaseFirestore.Firestore; paymentId: string;
}, deps: CollectionRoutingDeps = collectionRoutingDefaults) {
  const {db, paymentId} = input;
  const payment = parseOfferPayment((await db
    .collection(OFFER_PAYMENT_COLLECTION).doc(paymentId).get()).data(),
  paymentId);
  return {...await eventPaymentProviderFor({db, routing: payment.routing,
    organizerId: payment.organizerId, currency: payment.currency,
    amountPaise: payment.amountPaise, receipt: payment.receipt,
    // A hosted checkout returns the guest to the offer page, which asks the
    // server for the payment's status.
    page: {
      returnUrl: brandWebUrl(`/offer?payment=${encodeURIComponent(paymentId)}`),
      websiteUrl: brandWebUrl("/"),
      title: OFFER_CHECKOUT_TITLE,
      expiresAtMillis: payment.checkoutExpiresAt.toMillis(),
    }}, deps),
  paymentId};
}

export async function offerPaymentExecutionFor(input: {
  db: FirebaseFirestore.Firestore; paymentId: string;
}, deps: CollectionRoutingDeps = collectionRoutingDefaults) {
  return new OfferPaymentProcessor(await offerPaymentDependenciesFor(input,
    deps));
}
