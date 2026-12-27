import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {assertPaymentRouteSnapshot, paymentRoutingSnapshotsMatch,
  type PaymentRoutingSnapshot} from "../paymentRouting";
import {assertKhaltiBindingReady, resolveKhaltiMerchant,
  defaultKhaltiMerchantDeps, type KhaltiMerchantDeps} from
  "../khalti/khaltiCollection";
import type {FormPaymentAuthority, FormPaymentMerchant} from
  "./formPaymentAuthority";

/**
 * A form fee paid into the organizer's own Khalti account. The payment is
 * bound to the one ready Khalti connection its route saved; a new checkout
 * needs that connection to still be the organizer's one ready connection.
 */
export class KhaltiFormAuthority implements FormPaymentAuthority {
  constructor(private readonly db: FirebaseFirestore.Firestore,
    private readonly snapshot: PaymentRoutingSnapshot,
    private readonly deps: KhaltiMerchantDeps = defaultKhaltiMerchantDeps) {
    assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
      purpose: "formFee", currency: snapshot.selection.currency});
    if (snapshot.selection.route !== "nepalDirect" ||
        snapshot.provider !== "khalti") unavailable();
  }

  async resolve(payment: Payment): Promise<FormPaymentMerchant> {
    this.assertBound(payment);
    return resolveKhaltiMerchant(this.db, this.snapshot, this.deps);
  }

  async assertReady(tx: FirebaseFirestore.Transaction, payment: Payment,
    merchant: FormPaymentMerchant): Promise<void> {
    this.assertBound(payment);
    if (merchant.accountId !== this.snapshot.bindingId ||
        merchant.mode !== this.snapshot.selection.mode) unavailable();
    await assertKhaltiBindingReady({db: this.db, tx, snapshot: this.snapshot});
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
    "The organizer's Khalti account is not ready for this payment.");
}
