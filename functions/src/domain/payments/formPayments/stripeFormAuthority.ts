import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {assertPaymentRouteSnapshot, paymentRoutingSnapshotsMatch,
  type PaymentRoutingSnapshot} from "../paymentRouting";
import type {CheckoutMerchant} from "../checkout/checkoutProcessor";
import {assertStripeBindingReady, isStripeRoute} from
  "../stripe/stripeCollection";
import type {FormPaymentAuthority, FormPaymentMerchant} from
  "./formPaymentAuthority";

/**
 * A form fee paid through the organizer's Stripe account (#2956), on a
 * direct or a destination charge. The payment is bound to the one Stripe
 * connection its route saved; a new checkout needs that connection to still
 * be ready, on the same account.
 */
export class StripeFormAuthority implements FormPaymentAuthority {
  constructor(private readonly db: FirebaseFirestore.Firestore,
    private readonly snapshot: PaymentRoutingSnapshot,
    private readonly merchant: () => Promise<CheckoutMerchant>) {
    assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
      purpose: "formFee", currency: snapshot.selection.currency});
    if (!isStripeRoute(snapshot.selection.route)) unavailable();
  }

  async resolve(payment: Payment): Promise<FormPaymentMerchant> {
    this.assertBound(payment);
    return this.merchant();
  }

  async assertReady(tx: FirebaseFirestore.Transaction, payment: Payment,
    merchant: FormPaymentMerchant): Promise<void> {
    this.assertBound(payment);
    if (merchant.accountId !== this.snapshot.merchantAccountId ||
        merchant.mode !== this.snapshot.selection.mode) unavailable();
    await assertStripeBindingReady({db: this.db, tx, snapshot: this.snapshot});
  }

  private assertBound(payment: Payment): void {
    if (!payment.routing ||
        !paymentRoutingSnapshotsMatch(payment.routing, this.snapshot) ||
        payment.connectionId !== this.snapshot.bindingId ||
        payment.accountId !== this.snapshot.merchantAccountId ||
        payment.mode !== this.snapshot.selection.mode) unavailable();
  }
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "The organizer's Stripe account is not ready for this payment.");
}
