import type {EventPaymentState, EventPaymentPort} from "./eventPaymentState";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import type {CheckoutProvider} from "../../payments/providerPort";
import {CheckoutProcessor, type CheckoutMerchant} from
  "../../payments/checkout/checkoutProcessor";

export interface EventPaymentAuthority {
  resolve(): Promise<CheckoutMerchant>;
  assertReady(tx: FirebaseFirestore.Transaction): Promise<void>;
}
export interface EventPaymentProcessorDeps<P extends EventPaymentState> {
  db: FirebaseFirestore.Firestore;
  paymentId: string;
  routing: PaymentRoutingSnapshot;
  authority: EventPaymentAuthority;
  provider: CheckoutProvider;
  now?: () => number;
  port: EventPaymentPort<P>;
}

/**
 * Event admission and event offers on the shared checkout processor. A
 * payment is fulfilled by an admission receipt; a cancelled event can still
 * refund an admitted guest, and Route payments settle after admission.
 */
export class EventPaymentProcessor<P extends EventPaymentState>
  extends CheckoutProcessor<P> {
  constructor(deps: EventPaymentProcessorDeps<P>) {
    const {port, authority} = deps;
    super({db: deps.db, paymentId: deps.paymentId, routing: deps.routing,
      provider: deps.provider, now: deps.now,
      authority: {resolve: () => authority.resolve(),
        assertReady: (tx) => authority.assertReady(tx)},
      port: {collection: port.collection, parse: port.parse.bind(port),
        recipientUid: (payment) => payment.recipientUid,
        fulfillmentId: (payment) => payment.admissionReceiptId,
        fulfilledStatus: "admitted",
        refundIdempotencyKey: port.refundIdempotencyKey,
        expire: (now) => port.expire(now),
        finalize: (now) => port.finalize(now),
        afterFulfilled: (now) => port.cancelIfEventCancelled(now),
        // A seat is refunded only once its place is released, and an
        // admitted guest only through a recorded cancellation.
        canRefund: (payment) => payment.reservationReleased &&
          (!payment.admissionReceiptId || !!payment.cancellation)}});
  }
}
