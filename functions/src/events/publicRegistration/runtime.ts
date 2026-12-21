import {eventPaymentProviderFor} from
  "../../payments/eventCheckout/eventPaymentRuntime";
import {
  collectionRoutingDefaults,
  type CollectionRoutingDeps,
} from "../../payments/collectionRouting";
import {PublicPaymentProcessor} from "./paymentProcessor";
import {brandWebUrl} from "../../shared/generated/brand";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
} from "../../domain/payments/publicEventPayments";

export async function publicPaymentExecutionFor(
  input: {
    db: FirebaseFirestore.Firestore;
    paymentId: string;
  },
  deps: CollectionRoutingDeps = collectionRoutingDefaults,
) {
  const {db, paymentId} = input;
  const payment = parsePublicPayment(
    (
      await db.collection(PUBLIC_PAYMENT_COLLECTION).doc(paymentId).get()
    ).data(),
    paymentId,
  );
  return new PublicPaymentProcessor({
    ...(await eventPaymentProviderFor(
      {
        db,
        routing: payment.routing,
        organizerId: payment.organizerId,
        currency: payment.currency,
        amountPaise: payment.amountPaise,
        receipt: payment.receipt,
        // A hosted checkout returns the guest to the booking page, which
        // asks the server for the payment's status.
        page: {
          returnUrl: brandWebUrl(`/booking/${encodeURIComponent(
            payment.eventId)}?payment=${encodeURIComponent(paymentId)}`),
          websiteUrl: brandWebUrl("/"),
          title: payment.eventName,
          expiresAtMillis: payment.checkoutExpiresAt.toMillis(),
        },
      },
      deps,
    )),
    paymentId,
  });
}
