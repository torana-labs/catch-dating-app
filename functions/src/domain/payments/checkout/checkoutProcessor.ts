import {Timestamp} from "firebase-admin/firestore";
import type {PublicEventPaymentDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {HttpsError} from "firebase-functions/v2/https";
import {paymentRoutingSnapshotsMatch, type PaymentRoutingSnapshot} from
  "../paymentRouting";
import {providerFeesUpdate} from "../formPayments/razorpayPaymentProvider";
import {type CheckoutProvider, PaymentProviderError, type ProviderPayment} from
  "../providerPort";
import {decideFormPaymentObservation} from "../formPayments/formPaymentState";

/**
 * The financial fields every guest checkout ledger shares, whatever it pays
 * for: event admission, an event offer or a form fee (#2954). Each source
 * parses its full persisted contract and hands the processor this view.
 */
export interface CheckoutLedgerState {
  routing?: PaymentRoutingSnapshot | null;
  receipt: string;
  amountPaise: number;
  currency: string;
  status: string;
  providerOrderId: string | null;
  /** The provider's page for that checkout, when its id does not give it. */
  providerPageUrl?: string | null;
  providerPaymentId: string | null;
  refundedAmountPaise: number;
  /** Every refund, in order; empty until the first one. */
  refunds: PaymentRefund[];
  reservationReleased: boolean;
  leaseUntil: FirebaseFirestore.Timestamp | null;
  capturedAt: FirebaseFirestore.Timestamp | null;
  checkoutExpiresAt: FirebaseFirestore.Timestamp;
  lastErrorCode: string | null;
  cancellation?: {refundAmountPaise: number};
  settlement?: EventPaymentSettlement;
  providerFees?: {feePaise: number; taxPaise: number};
}

/** A provider page a ledger may keep: https, bounded, no whitespace. */
const PAGE_URL = /^https:\/\/\S{1,2040}$/u;

/** The merchant credential the saved route resolves to for one payment. */
export interface CheckoutMerchant {
  accountId: string;
  mode: "test" | "live";
  authorizationHandle: string;
  checkoutKey: string;
  expiresAtMillis: number;
}

export interface CheckoutAuthority<P> {
  resolve(payment: P): Promise<CheckoutMerchant>;
  /** Proves, inside the reservation transaction, that the merchant may still
   * be charged before a checkout is created. */
  assertReady(tx: FirebaseFirestore.Transaction, payment: P,
    merchant: CheckoutMerchant): Promise<void>;
}

/**
 * What a payment source plugs into the shared processor. The source owns its
 * ledger contract, its inventory (seats or form slots) and its fulfillment
 * proof (an admission receipt or a form response); the processor owns the
 * provider conversation and the financial state machine.
 */
export interface CheckoutSourcePort<P extends CheckoutLedgerState> {
  collection: string;
  parse(raw: unknown, paymentId: string): P;
  /** Who started the checkout; only they may report its return. */
  recipientUid(payment: P): string;
  /** The receipt or response that fulfilled the payment, if any. */
  fulfillmentId(payment: P): string | null;
  /** The ledger status that means "paid and fulfilled". */
  fulfilledStatus: string;
  refundIdempotencyKey: string;
  /** Releases held inventory once the checkout window has passed. Must not
   * depend on the provider being reachable. */
  expire(nowMillis: number): Promise<unknown>;
  /** Fulfills a captured payment in the source's own transaction. */
  finalize(nowMillis: number): Promise<unknown>;
  /** Source checks after fulfillment, such as an event cancelled since. */
  afterFulfilled?(nowMillis: number): Promise<unknown>;
  /** Source-specific conditions for refunding a refundPending payment. */
  canRefund(payment: P): boolean;
  /** A provider-side refund after fulfillment goes to review and leaves the
   * fulfillment standing, rather than marking the payment refunded. A prepaid
   * membership period stays applied, so the money fact needs a person. */
  reviewRefundAfterFulfillment?: boolean;
  /** Extra writes in the transaction that records a refund. */
  onRefundRecorded?(tx: FirebaseFirestore.Transaction, current: P):
    Promise<Record<string, unknown>>;
}

export interface CheckoutProcessorDeps<P extends CheckoutLedgerState> {
  db: FirebaseFirestore.Firestore;
  paymentId: string;
  /** The saved route this runtime was built for. Absent only for legacy
   * form payments created before routing snapshots existed. */
  routing?: PaymentRoutingSnapshot;
  authority: CheckoutAuthority<P>;
  provider: CheckoutProvider;
  port: CheckoutSourcePort<P>;
  now?: () => number;
}

/**
 * One runtime pinned to one payment and its saved merchant. Every guest
 * checkout runs this same state machine:
 * creatingOrder → orderUnknown → checkoutReady → verifying → captured →
 * fulfilled, with expired, failed, refundPending, refunded, reviewRequired
 * and (events) cancelled. Provider lookups are the only source of truth; a
 * client return or webhook only says what to look up.
 */
export class CheckoutProcessor<P extends CheckoutLedgerState> {
  protected readonly now: () => number;
  constructor(protected readonly deps: CheckoutProcessorDeps<P>) {
    this.now = deps.now ?? Date.now;
  }

  async read(): Promise<P> {
    return this.deps.db.runTransaction(async (tx) =>
      this.bound((await tx.get(this.ref())).data()));
  }

  async ensureOrder(): Promise<P> {
    const {port} = this.deps;
    const initial = await this.read();
    if (initial.providerOrderId || port.fulfillmentId(initial)) return initial;
    if (initial.status === "failed" &&
        initial.lastErrorCode === "orderRejected") {
      await this.expire();
      return this.read();
    }
    const merchant = await this.deps.authority.resolve(initial);
    const claim = await this.deps.db.runTransaction(async (tx) => {
      const current = this.bound((await tx.get(this.ref())).data());
      const now = this.now();
      if (current.providerOrderId || port.fulfillmentId(current) ||
          current.leaseUntil && current.leaseUntil.toMillis() > now ||
          !["creatingOrder", "orderUnknown", "expired"]
            .includes(current.status)) return null;
      const create = current.status === "creatingOrder" &&
        !current.reservationReleased && current.checkoutExpiresAt.toMillis() >
          now;
      if (create) await this.deps.authority.assertReady(tx, current, merchant);
      const leaseUntil = Timestamp.fromMillis(now + 60_000);
      // Persist uncertainty BEFORE POST. A crashed owner never posts again.
      tx.update(this.ref(), {leaseUntil, updatedAt: Timestamp.fromMillis(now),
        status: current.status === "expired" ? "expired" : "orderUnknown"});
      return {payment: current, create, leaseUntil};
    });
    if (!claim) return this.read();
    try {
      const token = merchant.authorizationHandle;
      const order = claim.create ?
        await this.deps.provider.createCheckout(token, {
          amount: claim.payment.amountPaise, currency: claim.payment.currency,
          receipt: claim.payment.receipt}) :
        await this.deps.provider.findCheckoutByReceipt(token,
          claim.payment.receipt);
      if (order && (order.receipt !== claim.payment.receipt ||
          order.amount !== claim.payment.amountPaise ||
          order.currency !== claim.payment.currency)) {
        throw new Error("Recovered checkout differs from the frozen payment.");
      }
      await this.deps.db.runTransaction(async (tx) => {
        const current = this.bound((await tx.get(this.ref())).data());
        if (current.leaseUntil?.toMillis() !== claim.leaseUntil.toMillis()) {
          return;
        }
        if (current.providerOrderId && current.providerOrderId !== order?.id) {
          throw new Error("Payment checkout identity changed.");
        }
        // Expiry may commit while the provider request is in flight.
        const expired = current.reservationReleased ||
          current.checkoutExpiresAt.toMillis() <= this.now();
        // A page only the provider can name (Stripe's) is kept beside the
        // checkout id, so the guest can be sent back to it.
        const pageUrl = order?.pageUrl;
        tx.update(this.ref(), {providerOrderId: order?.id ?? null,
          ...(pageUrl && PAGE_URL.test(pageUrl) ?
            {providerPageUrl: pageUrl} : {}),
          leaseUntil: null, status: expired ? "expired" :
            order ? "checkoutReady" : "orderUnknown",
          updatedAt: Timestamp.fromMillis(this.now()), lastErrorCode: null});
      });
    } catch (error) {
      const rejectedOrder = await this.deps.db.runTransaction(async (tx) => {
        const current = this.bound((await tx.get(this.ref())).data());
        if (current.leaseUntil?.toMillis() !== claim.leaseUntil.toMillis()) {
          return false;
        }
        const rejected = claim.create &&
          error instanceof PaymentProviderError &&
          error.disposition !== "outcomeUnknown";
        tx.update(this.ref(), {leaseUntil: null,
          status: current.reservationReleased ? "expired" :
            rejected ? "failed" : "orderUnknown",
          lastErrorCode: rejected ? "orderRejected" : "orderOutcomeUnknown",
          updatedAt: Timestamp.fromMillis(this.now())});
        return rejected;
      });
      if (rejectedOrder) await this.expire();
      throw new HttpsError("unavailable",
        "Payment setup is being checked. Please do not start another payment.");
    }
    return this.read();
  }

  /** A client return only names the payment to look up; it proves nothing. */
  async verifyClientCallback(input: {
    uid: string; providerPaymentId: string; signature: string;
  }): Promise<P> {
    const payment = await this.read();
    if (this.deps.port.recipientUid(payment) !== input.uid ||
        !payment.providerOrderId ||
        !this.deps.provider.verifyReturn({
          serverOrderId: payment.providerOrderId,
          paymentId: input.providerPaymentId, signature: input.signature})) {
      throw new HttpsError("permission-denied", "Payment unavailable.");
    }
    return this.reconcile(input.providerPaymentId);
  }

  async reconcile(providerPaymentId?: string): Promise<P> {
    const {port, provider} = this.deps;
    // Inventory expiry must not depend on provider availability.
    await this.expire();
    let ledger = await this.ensureOrder();
    if (ledger.status === port.fulfilledStatus ||
        ledger.status === "cancelled") {
      await port.afterFulfilled?.(this.now());
      ledger = await this.read();
    }
    if (!ledger.providerOrderId) return ledger;
    const {authorizationHandle: token} =
      await this.deps.authority.resolve(ledger);
    const order = await provider.fetchCheckout(token, ledger.providerOrderId);
    if (order.receipt !== ledger.receipt ||
        order.amount !== ledger.amountPaise ||
        order.currency !== ledger.currency) {
      throw new Error("Provider checkout differs from the frozen payment.");
    }
    const observations = providerPaymentId ?
      [await provider.fetchPayment(token, providerPaymentId)] :
      await provider.listCheckoutPayments(token, ledger.providerOrderId);
    for (let observation of observations) {
      // Validate before any capture: no unrelated payment is ever mutated.
      this.decide(ledger, observation);
      if (observation.status === "authorized" &&
          provider.capabilities.capture === "manual" &&
          !port.fulfillmentId(ledger) &&
          !ledger.capturedAt && !ledger.reservationReleased &&
          ["checkoutReady", "failed", "verifying"].includes(ledger.status) &&
          ledger.checkoutExpiresAt.toMillis() > this.now()) {
        try {
          observation = await provider.capturePayment(token, observation.id,
            ledger.amountPaise, ledger.currency);
        } catch {
          observation = await provider.fetchPayment(token, observation.id);
        }
      }
      await this.observe(observation);
      ledger = await this.read();
    }
    if (ledger.status === "captured") await port.finalize(this.now());
    await this.expire();
    ledger = await this.read();
    if (ledger.status === "refundPending") await this.refund();
    return this.read();
  }

  /** Shared financial rules over the source's fulfillment vocabulary. */
  private decide(ledger: P, observation: ProviderPayment) {
    const {port} = this.deps;
    const fulfilled = ledger.status === port.fulfilledStatus ||
      ledger.status === "cancelled";
    const decision = decideFormPaymentObservation({
      ...ledger,
      responseId: ledger.cancellation?.refundAmountPaise ?
        null : port.fulfillmentId(ledger),
      status: (fulfilled ? "submitted" : ledger.status) as
        Parameters<typeof decideFormPaymentObservation>[0]["status"],
    }, observation);
    // A provider-side refund after a confirmed no-refund cancellation is an
    // anomaly; keep the guest decision and route the money fact to review.
    // So is one after a fulfillment the source never takes back.
    if ((ledger.cancellation?.refundAmountPaise === 0 ||
        port.reviewRefundAfterFulfillment && fulfilled) &&
        decision.refundedAmountPaise > 0) {
      return {...decision, action: "review" as const,
        status: "reviewRequired"};
    }
    return {...decision,
      status: decision.status === "submitted" ?
        ledger.cancellation?.refundAmountPaise === 0 ? "cancelled" :
          port.fulfilledStatus :
        decision.status as string};
  }

  private async observe(observation: ProviderPayment): Promise<void> {
    await this.deps.db.runTransaction(async (tx) => {
      const ledger = this.bound((await tx.get(this.ref())).data());
      const {action, ...decision} = this.decide(ledger, observation);
      const now = Timestamp.fromMillis(this.now());
      tx.update(this.ref(), {...decision, updatedAt: now,
        ...(ledger.cancellation && ledger.settlement &&
          decision.status === "refunded" ? {settlement: {...ledger.settlement,
            state: "reversed"}} : {}),
        capturedAt: ledger.capturedAt ?? (observation.captured ? now : null),
        ...providerFeesUpdate(observation, ledger.providerFees),
        lastErrorCode: action === "review" ? "paymentNeedsReview" :
          ledger.lastErrorCode});
    });
  }

  private async refund(): Promise<void> {
    const {port} = this.deps;
    // A provider with no refund API leaves the refund to the organizer, who
    // refunds in their own dashboard and confirms it in Host
    // (recordOutsideRefund). Nothing is asked of the provider and no pending
    // entry is written, so the payment stays refundPending until then.
    if (this.deps.provider.capabilities.refund === "manual") return;
    const eligible = (payment: P) => payment.status === "refundPending" &&
      payment.providerPaymentId !== null && payment.providerOrderId !== null &&
      payment.refundedAmountPaise === 0 &&
      port.canRefund(payment);
    const initial = await this.read();
    if (!eligible(initial)) return;
    const {authorizationHandle: token} =
      await this.deps.authority.resolve(initial);
    const claim = await this.deps.db.runTransaction(async (tx) => {
      const payment = this.bound((await tx.get(this.ref())).data());
      const now = this.now();
      if (!eligible(payment) ||
          payment.leaseUntil && payment.leaseUntil.toMillis() > now ||
          (payment.settlement?.leaseUntilMillis ?? 0) > now) return null;
      const leaseUntil = Timestamp.fromMillis(now + 180_000);
      // The refund is recorded, with its frozen key, before the provider is
      // asked, so a lost answer is looked up rather than refunded twice.
      const refunds = pendingRefund(payment, port.refundIdempotencyKey, now);
      tx.update(this.ref(), {leaseUntil, refunds});
      return {payment: {...payment, refunds}, leaseUntil};
    });
    if (!claim) return;
    try {
      const ledger = claim.payment;
      const known = ledger.refunds.find((entry) =>
        entry.idempotencyKey === port.refundIdempotencyKey)?.providerRefundId;
      const refund = known ?
        await this.deps.provider.fetchRefund(token, known) :
        await this.deps.provider.refundPayment(token, {
          paymentId: ledger.providerPaymentId!,
          checkoutId: ledger.providerOrderId!, amount: ledger.amountPaise,
          idempotencyKey: port.refundIdempotencyKey});
      if (refund.paymentId !== ledger.providerPaymentId ||
          refund.amount !== ledger.amountPaise ||
          refund.currency !== ledger.currency) {
        throw new Error("Refund differs from the payment.");
      }
      await this.deps.db.runTransaction(async (tx) => {
        const current = this.bound((await tx.get(this.ref())).data());
        if (current.leaseUntil?.toMillis() !== claim.leaseUntil.toMillis()) {
          return;
        }
        if (!eligible(current)) {
          tx.update(this.ref(), {leaseUntil: null});
          return;
        }
        const extra = await port.onRefundRecorded?.(tx, current) ?? {};
        const settledAtMillis = refund.status === "pending" ? null :
          this.now();
        tx.update(this.ref(), {...extra,
          refunds: current.refunds.map((entry) =>
            entry.idempotencyKey === port.refundIdempotencyKey ?
              {...entry, providerRefundId: refund.id, state: refund.status,
                settledAtMillis} : entry),
          leaseUntil: null,
          ...(current.cancellation && current.settlement &&
            refund.status === "processed" ? {
              settlement: {...current.settlement, state: "reversed"},
            } : {}),
          status: refund.status === "processed" ? "refunded" :
            refund.status === "failed" ? "reviewRequired" : "refundPending",
          refundedAmountPaise: refund.status === "processed" ?
            current.amountPaise : current.refundedAmountPaise,
          lastErrorCode: refund.status === "failed" ? "refundFailed" : null,
          updatedAt: Timestamp.fromMillis(this.now())});
      });
    } catch (error) {
      await this.deps.db.runTransaction(async (tx) => {
        const current = this.bound((await tx.get(this.ref())).data());
        if (current.leaseUntil?.toMillis() === claim.leaseUntil.toMillis()) {
          tx.update(this.ref(), {leaseUntil: null,
            updatedAt: Timestamp.fromMillis(this.now())});
        }
      });
      throw error;
    }
  }

  /**
   * Records a full refund made outside the provider, such as a bank transfer
   * from the organizer, on a payment the processor would refund itself. Staff
   * record one after a provider refund failed; an organizer's owner confirms
   * one they made in their own dashboard when the provider has no refund API.
   * It is refused while a provider refund may still be on its way, so the
   * guest is never refunded twice.
   * @param {string} byUid The staff member or organizer owner recording it.
   * @return {Promise<P>} The payment afterwards.
   */
  async recordOutsideRefund(byUid: string): Promise<P> {
    const {port} = this.deps;
    await this.deps.db.runTransaction(async (tx) => {
      const current = this.bound((await tx.get(this.ref())).data());
      const now = this.now();
      if (!["refundPending", "reviewRequired"].includes(current.status) ||
          current.refundedAmountPaise !== 0 ||
          current.providerPaymentId === null || !port.canRefund(current)) {
        throw new HttpsError("failed-precondition",
          "This payment is not waiting for a refund.");
      }
      if (current.refunds.some((entry) => entry.state === "pending") ||
          current.leaseUntil && current.leaseUntil.toMillis() > now ||
          (current.settlement?.leaseUntilMillis ?? 0) > now) {
        throw new HttpsError("failed-precondition",
          "A refund through the provider may still be on its way. " +
          "Check the payment again first.");
      }
      const extra = await port.onRefundRecorded?.(tx, current) ?? {};
      tx.update(this.ref(), {...extra,
        refunds: [...current.refunds, {amountMinor: current.amountPaise,
          idempotencyKey: `${port.refundIdempotencyKey}:outside`,
          providerRefundId: null, state: "processed",
          reason: current.cancellation ? "cancellation" : "unfulfilled",
          startedAtMillis: now, settledAtMillis: now,
          recordedByUid: byUid}],
        ...(current.cancellation && current.settlement ? {
          settlement: {...current.settlement, state: "reversed"},
        } : {}),
        status: "refunded", refundedAmountPaise: current.amountPaise,
        leaseUntil: null, lastErrorCode: null,
        updatedAt: Timestamp.fromMillis(now)});
    });
    return this.read();
  }

  private bound(raw: unknown): P {
    const payment = this.deps.port.parse(raw, this.deps.paymentId);
    const expected = this.deps.routing;
    if (expected && (!payment.routing ||
        !paymentRoutingSnapshotsMatch(payment.routing, expected))) {
      throw new HttpsError("failed-precondition", "Payment routing changed.");
    }
    return payment;
  }
  private ref() {
    return this.deps.db.collection(this.deps.port.collection)
      .doc(this.deps.paymentId);
  }
  private expire() {
    return this.deps.port.expire(this.now());
  }
}

/** One refund of a payment, as every payment record embeds it. */
export type PaymentRefund =
  NonNullable<PublicEventPaymentDocument["refunds"]>[number];

/**
 * The payment's refunds with this refund pending: the one already recorded
 * under the key, or a new full refund.
 * @param {CheckoutLedgerState} payment The payment being refunded.
 * @param {string} idempotencyKey The refund's frozen provider key.
 * @param {number} now Epoch milliseconds.
 * @return {PaymentRefund[]} The refunds to store.
 */
export function pendingRefund(payment: CheckoutLedgerState,
  idempotencyKey: string, now: number): PaymentRefund[] {
  const {refunds} = payment;
  if (refunds.some((entry) => entry.idempotencyKey === idempotencyKey)) {
    return refunds;
  }
  return [...refunds, {amountMinor: payment.amountPaise, idempotencyKey,
    providerRefundId: null, state: "pending",
    reason: payment.cancellation ? "cancellation" : "unfulfilled",
    startedAtMillis: now, settledAtMillis: null, recordedByUid: null}];
}

export interface EventPaymentSettlement {
  state: "waiting" | "releasePending" | "released" | "settled" | "blocked" |
    "reviewRequired" | "reversed";
  transferId: string | null;
  nextAttemptAtMillis: number;
  leaseUntilMillis: number;
  leaseId: string | null;
  authorizedAtMillis: number | null;
  completedAtMillis: number | null;
  releasedAtMillis: number | null;
  settledAtMillis: number | null;
}
