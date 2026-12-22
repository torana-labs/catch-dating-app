import {HttpsError} from "firebase-functions/v2/https";
import {brandWebUrl} from "../shared/generated/brand";
import {
  CheckoutProcessor,
  type CheckoutAuthority,
  type CheckoutMerchant,
  type CheckoutSourcePort,
} from "../payments/checkout/checkoutProcessor";
import {routedProvider} from "../payments/checkout/nextAction";
import {assertCollectionBindingReady} from "../payments/collectionRouting";
import type {HostedCheckoutPage} from
  "../payments/eventCheckout/eventPaymentRuntime";
import {KhaltiCheckoutProvider} from
  "../payments/khalti/khaltiCheckoutProvider";
import {
  defaultKhaltiMerchantDeps,
  resolveKhaltiMerchant,
  type KhaltiMerchantDeps,
} from "../payments/khalti/khaltiCollection";
import type {PaymentRoutingSnapshot} from "../payments/paymentRouting";
import type {CheckoutProvider, PaymentProviderId} from
  "../payments/providerPort";
import {
  MEMBERSHIP_PAYMENT_COLLECTION,
  applyMembershipPayment,
  expireMembershipPayment,
  parseMembershipPayment,
  type MembershipPayment,
} from "./prepaidPayment";

/**
 * The membership-owned runtime for prepaid periods: the shared checkout
 * processor, pinned to one payment and the merchant its saved route names.
 * The processor owns the provider conversation; the membership port owns the
 * hold, the period it applies and when a refund may be sent.
 */
export type PrepaidPaymentProcessor = CheckoutProcessor<MembershipPayment>;

export interface PrepaidRuntimeDeps {
  khalti: KhaltiMerchantDeps;
  /** Tests replace Khalti's HTTP client; production builds its own. */
  khaltiClient?: ConstructorParameters<
    typeof KhaltiCheckoutProvider>[0]["client"];
  now?: () => number;
}

export const defaultPrepaidRuntimeDeps: PrepaidRuntimeDeps = {
  khalti: defaultKhaltiMerchantDeps,
};

/**
 * Each prepaid provider's checkout and merchant credential. Only Khalti is
 * built; eSewa joins with #2716, and until then an eSewa route is refused.
 */
const PREPAID_PROVIDERS: Partial<Record<PaymentProviderId, (input: {
  db: FirebaseFirestore.Firestore; snapshot: PaymentRoutingSnapshot;
  receipt: string; page: HostedCheckoutPage | null; deps: PrepaidRuntimeDeps;
}) => {provider: CheckoutProvider; resolve: () => Promise<CheckoutMerchant>}>> =
  {
    khalti: ({db, snapshot, receipt, page, deps}) => ({
      provider: new KhaltiCheckoutProvider({mode: snapshot.selection.mode,
        receipt, page, client: deps.khaltiClient}),
      resolve: () => resolveKhaltiMerchant(db, snapshot, deps.khalti),
    }),
  };

/** The membership's side of the shared checkout processor. */
export function prepaidCheckoutPort(db: FirebaseFirestore.Firestore,
  paymentId: string): CheckoutSourcePort<MembershipPayment> {
  return {
    collection: MEMBERSHIP_PAYMENT_COLLECTION,
    parse: parseMembershipPayment,
    recipientUid: (payment) => payment.uid,
    fulfillmentId: (payment) => payment.chargeId,
    fulfilledStatus: "applied",
    refundIdempotencyKey: `membership_refund_${paymentId}`,
    expire: (nowMillis) => expireMembershipPayment({db, paymentId,
      nowMillis}),
    finalize: (nowMillis) => applyMembershipPayment({db, paymentId,
      nowMillis}),
    // Only a payment that never applied is refunded; a member cancel never
    // refunds, and an applied period is never taken back.
    canRefund: (payment) => payment.chargeId === null &&
      payment.reservationReleased,
    reviewRefundAfterFulfillment: true,
  };
}

/**
 * A processor for one membership payment from its parts; tests and the
 * runtime below build it the same way.
 */
export function prepaidPaymentProcessor(input: {
  db: FirebaseFirestore.Firestore; paymentId: string;
  routing: PaymentRoutingSnapshot; provider: CheckoutProvider;
  authority: CheckoutAuthority<MembershipPayment>; now?: () => number;
}): PrepaidPaymentProcessor {
  return new CheckoutProcessor<MembershipPayment>({db: input.db,
    paymentId: input.paymentId, routing: input.routing,
    provider: input.provider, authority: input.authority, now: input.now,
    port: prepaidCheckoutPort(input.db, input.paymentId)});
}

/** The website page a hosted prepaid checkout returns the member to. */
export function prepaidReturnUrl(checkoutId: string): string {
  return brandWebUrl(
    `/membership/checkout?checkout=${encodeURIComponent(checkoutId)}`);
}

/**
 * The processor for a stored membership payment, on the frozen route it was
 * paid on, whatever today's routing says.
 * @param {object} input Firestore and the payment.
 * @param {PrepaidRuntimeDeps} deps The merchant credential sources.
 * @return {Promise<PrepaidPaymentProcessor>} The processor.
 */
export async function prepaidPaymentExecutionFor(input: {
  db: FirebaseFirestore.Firestore; paymentId: string;
}, deps: PrepaidRuntimeDeps = defaultPrepaidRuntimeDeps):
  Promise<PrepaidPaymentProcessor> {
  const {db, paymentId} = input;
  const payment = parseMembershipPayment((await db
    .collection(MEMBERSHIP_PAYMENT_COLLECTION).doc(paymentId).get()).data(),
  paymentId);
  const routing = payment.routing;
  const adapter = PREPAID_PROVIDERS[routedProvider(routing)];
  if (!adapter) {
    throw new HttpsError("failed-precondition",
      "This payment method is not available for memberships yet.");
  }
  const {provider, resolve} = adapter({db, snapshot: routing,
    receipt: payment.receipt, deps, page: {
      returnUrl: prepaidReturnUrl(payment.checkoutId),
      websiteUrl: brandWebUrl("/"), title: payment.planName,
      expiresAtMillis: payment.checkoutExpiresAt.toMillis()}});
  const now = deps.now ?? Date.now;
  return prepaidPaymentProcessor({db, paymentId, routing, provider, now,
    authority: {resolve: () => resolve(),
      assertReady: (tx) => assertCollectionBindingReady({db, tx,
        snapshot: routing, nowMillis: now()})}});
}
