import {isRazorpayConnection} from "../../payments/formPayments/razorpayConnections";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";
import {Timestamp, FieldValue} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {assertPaymentRouteSnapshot, type PaymentRoutingSnapshot} from
  "../../payments/paymentRouting";
import type {RazorpayCredentialVault} from "../../payments/formPayments/razorpayCredentialVault";
import type {FormPaymentCredentials} from "../../payments/formPayments/formPaymentCredentials";
import type {CheckoutProvider} from "../../payments/providerPort";
import {requireReadyFormPaymentConnection} from "../../payments/formPayments/formPaymentConnectionPolicy";
import {expireFormPaymentReservation, finalizeCapturedFormPayment} from
  "./formPaymentSubmission";
import {CheckoutProcessor, type CheckoutSourcePort} from
  "../../payments/checkout/checkoutProcessor";
import {FormPaymentAuthority, FormPaymentMerchant} from
  "../../payments/formPayments/formPaymentAuthority";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormDocument} from
  "../../../platform/generated/validators/organizerFormDocument";
import {validateOrganizerPaymentConnectionDocument} from
  "../../../platform/generated/validators/organizerPaymentConnectionDocument";

interface ProcessorDeps {
  db: FirebaseFirestore.Firestore;
  boundPaymentId?: string;
  expectedRouting?: PaymentRoutingSnapshot;
  provider: CheckoutProvider;
  vault?: Pick<RazorpayCredentialVault, "access">;
  authority?: FormPaymentAuthority;
  credentials?: Pick<FormPaymentCredentials, "access">;
  now?: () => number;
}

/**
 * Form fees on the shared checkout processor (#2954). A payment is
 * fulfilled by the form response it pays for. Routed payments bring their
 * saved route's authority; legacy payments from before routing snapshots
 * resolve the organizer's OAuth connection by id.
 */
export class FormPaymentProcessor {
  constructor(private readonly deps: ProcessorDeps) {
    if (deps.authority && !deps.boundPaymentId) {
      throw new Error("A routed processor must be bound to one payment.");
    }
  }

  async ensureOrder(paymentId: string): Promise<Payment> {
    return this.checkout(paymentId).ensureOrder();
  }

  async verifyClientCallback(input: {
    paymentId: string; respondentUid: string;
    providerPaymentId: string; signature: string;
  }): Promise<Payment> {
    return this.checkout(input.paymentId).verifyClientCallback({
      uid: input.respondentUid, providerPaymentId: input.providerPaymentId,
      signature: input.signature});
  }

  async reconcile(paymentId: string, providerPaymentId?: string):
    Promise<Payment> {
    return this.checkout(paymentId).reconcile(providerPaymentId);
  }

  async read(paymentId: string): Promise<Payment> {
    return this.checkout(paymentId).read();
  }

  /** Records a full refund made outside the provider (see
   * CheckoutProcessor.recordOutsideRefund). */
  async recordOutsideRefund(paymentId: string, byUid: string):
    Promise<Payment> {
    return this.checkout(paymentId).recordOutsideRefund(byUid);
  }

  private checkout(paymentId: string): CheckoutProcessor<Payment> {
    if (this.deps.boundPaymentId && paymentId !== this.deps.boundPaymentId) {
      throw new HttpsError("permission-denied", "Payment runtime mismatch.");
    }
    if (!/^fp_[a-f0-9]{32}$/u.test(paymentId)) {
      throw new HttpsError("invalid-argument", "Invalid form payment id.");
    }
    const {db} = this.deps;
    return new CheckoutProcessor<Payment>({db, paymentId,
      routing: this.deps.expectedRouting, provider: this.deps.provider,
      now: this.deps.now,
      authority: this.deps.authority ??
        new LegacyConnectionAuthority(this.deps),
      port: formCheckoutPort(db, paymentId)});
  }
}

function formCheckoutPort(db: FirebaseFirestore.Firestore,
  paymentId: string): CheckoutSourcePort<Payment> {
  return {
    collection: GUEST_PAYMENTS,
    parse: (raw) => parseFormPayment(raw),
    recipientUid: (payment) => payment.respondentUid,
    fulfillmentId: (payment) => payment.responseId,
    fulfilledStatus: "submitted",
    // Preserve the provider idempotency key already used for form refunds.
    refundIdempotencyKey: `form_refund_${paymentId}`,
    expire: (nowMillis) => expireFormPaymentReservation({db, paymentId,
      now: Timestamp.fromMillis(nowMillis)}),
    finalize: (nowMillis) => finalizeCapturedFormPayment({db, paymentId,
      now: Timestamp.fromMillis(nowMillis)}),
    canRefund: (payment) => !payment.responseId,
    // A refund releases the form slot the payment still held.
    onRefundRecorded: async (tx, current) => {
      const formRef = db.collection("organizerForms").doc(current.formId);
      const formSnap = await tx.get(formRef);
      const form = formSnap.exists ? readRecord(formSnap,
        validateOrganizerFormDocument) : null;
      if (!current.reservationReleased && form &&
          form.organizerId === current.organizerId &&
          (form.pendingPaymentCount ?? 0) > 0) {
        tx.update(formRef, {pendingPaymentCount: FieldValue.increment(-1)});
      }
      return {reservationReleased: true};
    },
  };
}

function parseFormPayment(raw: unknown): Payment {
  if (raw === undefined || raw === null) {
    throw new HttpsError("not-found", "Payment not found.");
  }
  const payment = raw as Payment;
  if (payment.routing) {
    assertPaymentRouteSnapshot(payment.routing, {
      organizerId: payment.organizerId, purpose: "formFee",
      currency: payment.currency, amountMinor: payment.amountPaise});
    // Routes bound to one of the organizer's own connections name it.
    const ownConnection = ["razorpayOAuth", "nepalDirect",
      "stripeConnectDirect", "stripeConnectDestination"]
      .includes(payment.routing.selection.route);
    if (payment.accountId !== payment.routing.merchantAccountId ||
        payment.mode !== payment.routing.selection.mode ||
        (ownConnection ? payment.connectionId !== payment.routing.bindingId :
          payment.connectionId !== null)) {
      throw new HttpsError("failed-precondition", "Payment binding changed.");
    }
  }
  return payment;
}

/** Form payments from before routing snapshots: the organizer's OAuth
 * connection, found by the id the payment recorded. */
class LegacyConnectionAuthority implements FormPaymentAuthority {
  private readonly now: () => number;
  constructor(private readonly deps: ProcessorDeps) {
    this.now = deps.now ?? Date.now;
  }

  async resolve(payment: Payment): Promise<FormPaymentMerchant> {
    if (!this.deps.vault || !payment.connectionId) {
      throw new Error("Form payment authority is unavailable.");
    }
    const snap = await this.deps.db.collection("organizerPaymentConnections")
      .doc(payment.connectionId).get();
    const connection = readRecord(snap,
      validateOrganizerPaymentConnectionDocument);
    if (!isRazorpayConnection(connection) ||
        connection.organizerId !== payment.organizerId ||
        connection.accountId !== payment.accountId ||
        connection.mode !== payment.mode || !connection.secretVersionResource) {
      throw new Error("Merchant does not match the form payment.");
    }
    const binding = {organizerId: payment.organizerId,
      connectionId: payment.connectionId, accountId: payment.accountId,
      mode: payment.mode};
    const credential = this.deps.credentials ?
      await this.deps.credentials.access(binding) :
      await this.deps.vault.access(connection.secretVersionResource, binding);
    if (credential.token.expiresAt <= this.now()) {
      throw new HttpsError("unavailable",
        "Merchant connection needs refreshing.");
    }
    return {accountId: credential.accountId, mode: credential.mode,
      authorizationHandle: credential.token.accessToken,
      checkoutKey: credential.token.publicToken,
      expiresAtMillis: credential.token.expiresAt};
  }

  async assertReady(tx: FirebaseFirestore.Transaction, payment: Payment,
    merchant: FormPaymentMerchant): Promise<void> {
    if (!payment.connectionId) {
      throw new Error("Merchant OAuth connection is required.");
    }
    const connectionSnap = await tx.get(this.deps.db
      .collection("organizerPaymentConnections").doc(payment.connectionId));
    const connection = readRecord(connectionSnap,
      validateOrganizerPaymentConnectionDocument);
    requireReadyFormPaymentConnection(connection, payment.organizerId,
      this.now());
    if (connection.accountId !== merchant.accountId ||
        connection.mode !== merchant.mode ||
        connection.publicToken !== merchant.checkoutKey) {
      throw new HttpsError("unavailable", "Merchant connection changed.");
    }
  }
}
