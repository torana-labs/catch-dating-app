import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {
  HostMembershipChargeDocument,
  HostMembershipCheckoutDocument,
  HostMembershipDocument,
  HostMembershipPaymentDocument,
  HostMembershipPlanDocument,
  HostMembershipProgramDocument,
} from "../shared/generated/firestoreAdminTypes";
import {validateHostMembershipChargeDocument} from
  "../shared/generated/validators/hostMembershipChargeDocument";
import {validateHostMembershipDocument} from
  "../shared/generated/validators/hostMembershipDocument";
import {validateHostMembershipPaymentDocument} from
  "../shared/generated/validators/hostMembershipPaymentDocument";
import {
  GUEST_PAYMENTS,
  MEMBERSHIP_GUEST_PAYMENT_PURPOSE,
} from "../payments/guestPayments";
import {
  assertPaymentRouteSnapshot,
  type PaymentRoutingSnapshot,
} from "../payments/paymentRouting";
import {checkoutHoldMillisForRouting} from
  "../domain/payments/checkoutHold";
import {
  HostMembershipIntegrityError,
  collections,
  moveMemberCounts,
  readCheckout,
  readMembership,
  readPlan,
  readProgram,
} from "./membershipStore";
import {bindingOf, sameBinding, type MembershipPaymentBinding} from
  "./runtime";
import {nextPrepaidPaymentState} from "./stateMachine";

/**
 * The prepaid period ledger (#2717): each prepaid membership period is one
 * guestPayments payment with purpose membership, run by the shared checkout
 * processor. This module owns the payment's id, its parser, the document a
 * checkout opens, the hold's expiry and the one transaction that applies a
 * captured payment to the membership and records its charge.
 */
export type MembershipPayment = HostMembershipPaymentDocument;
export type UnappliedReason =
  NonNullable<MembershipPayment["unappliedReason"]>;

export const MEMBERSHIP_PAYMENT_COLLECTION = GUEST_PAYMENTS;
const PAYMENT_ID = /^mp_[a-f0-9]{32}$/u;
const minuteMillis = 60 * 1000;
const dayMillis = 24 * 60 * minuteMillis;

/** How soon recovery first looks at a new payment; the callable refreshes
 * it before then while the member is on the page. */
export const firstRecoveryDelayMillis = 2 * minuteMillis;
/** An applied payment is looked up daily for a provider-side refund. */
export const appliedRecheckMillis = dayMillis;

/**
 * The payment of one purchase attempt: a hash of the membership, the period
 * end the attempt renews (null for a first join) and the attempt.
 * @param {string} membershipId The membership.
 * @param {number | null} renewsPeriodEndMillis The period end it renews.
 * @param {string} checkoutId The purchase attempt.
 * @return {string} The mp_ payment id.
 */
export function membershipPaymentId(membershipId: string,
  renewsPeriodEndMillis: number | null, checkoutId: string): string {
  return "mp_" + createHash("sha256").update(JSON.stringify([
    "hostMembershipPayment/v1", membershipId, renewsPeriodEndMillis,
    checkoutId])).digest("hex").slice(0, 32);
}

export const isMembershipPaymentId = (value: unknown): value is string =>
  typeof value === "string" && PAYMENT_ID.test(value);

function needsReconciliation(): never {
  throw new HttpsError("failed-precondition",
    "Membership payment needs reconciliation.");
}

/**
 * Parses a stored membership payment and proves it is the one its id names.
 * @param {unknown} raw The guestPayments document.
 * @param {string} paymentId Its id.
 * @return {MembershipPayment} The payment.
 */
export function parseMembershipPayment(raw: unknown, paymentId: string):
  MembershipPayment {
  if (raw === undefined || raw === null) {
    throw new HttpsError("not-found", "Payment not found.");
  }
  if (!validateHostMembershipPaymentDocument(raw)) needsReconciliation();
  const p = raw as unknown as MembershipPayment;
  if (p.purpose !== MEMBERSHIP_GUEST_PAYMENT_PURPOSE ||
      p.receipt !== paymentId ||
      membershipPaymentId(p.membershipId, p.renewsPeriodEndMillis,
        p.checkoutId) !== paymentId ||
      p.mode !== p.routing.selection.mode ||
      p.refundedAmountPaise > p.amountPaise ||
      p.chargeId !== null && p.chargeId !== paymentId ||
      p.status === "applied" && (!p.chargeId || !p.appliedPeriod) ||
      p.kind === "renewal" && p.renewsPeriodEndMillis === null) {
    needsReconciliation();
  }
  assertPaymentRouteSnapshot(p.routing, {organizerId: p.organizerId,
    purpose: "hostMembership", currency: p.currency,
    amountMinor: p.amountPaise});
  return p;
}

/** The binding a payment's saved route collects into. */
export function bindingOfMembershipPayment(payment: MembershipPayment):
  MembershipPaymentBinding {
  const {routing} = payment;
  if (!routing.provider) needsReconciliation();
  return {provider: routing.provider, moneyFlow: "hostCollected",
    providerAccountId: routing.merchantAccountId,
    bindingId: routing.bindingId, mode: routing.selection.mode};
}

/**
 * The payment a prepaid checkout opens, before any provider call.
 * @param {object} input What the attempt pays for and when it opens.
 * @return {object} The payment id and document.
 */
export function newMembershipPayment(input: {
  organizerId: string; uid: string; membershipId: string; checkoutId: string;
  plan: Pick<HostMembershipPlanDocument, "name">; planId: string;
  interval: HostMembershipDocument["interval"];
  kind: MembershipPayment["kind"]; renewsPeriodEndMillis: number | null;
  routing: PaymentRoutingSnapshot; nowMillis: number;
}): {paymentId: string; payment: MembershipPayment} {
  const {routing, nowMillis} = input;
  const paymentId = membershipPaymentId(input.membershipId,
    input.renewsPeriodEndMillis, input.checkoutId);
  const now = Timestamp.fromMillis(nowMillis);
  const payment: MembershipPayment = {
    purpose: MEMBERSHIP_GUEST_PAYMENT_PURPOSE,
    organizerId: input.organizerId, uid: input.uid,
    membershipId: input.membershipId, checkoutId: input.checkoutId,
    planId: input.planId, planName: input.plan.name,
    interval: input.interval, kind: input.kind,
    renewsPeriodEndMillis: input.renewsPeriodEndMillis,
    mode: routing.selection.mode, routing,
    amountPaise: routing.amountMinor, currency: routing.selection.currency,
    receipt: paymentId, status: "creatingOrder", providerOrderId: null,
    providerPaymentId: null, refundedAmountPaise: 0, refunds: [],
    reservationReleased: false, leaseUntil: null,
    checkoutExpiresAt: Timestamp.fromMillis(nowMillis +
      checkoutHoldMillisForRouting(routing)),
    capturedAt: null, lastErrorCode: null, chargeId: null,
    appliedPeriod: null, appliedAt: null, unappliedReason: null,
    recoveryDueAtMillis: nowMillis + firstRecoveryDelayMillis,
    createdAt: now, updatedAt: now,
  };
  parseMembershipPayment(payment, paymentId);
  return {paymentId, payment};
}

const UNPAID = ["creatingOrder", "orderUnknown", "checkoutReady",
  "verifying", "failed", "expired"];

/**
 * Releases an unpaid payment's hold once its checkout window has passed, and
 * marks its checkout expired. It needs no provider, so a provider outage
 * never keeps a hold. A captured payment is never expired here: it is
 * applied or refunded by applyMembershipPayment, and a capture seen after
 * release is refunded by the processor.
 * @param {object} params Firestore, the payment and now.
 * @return {Promise<string>} The payment's status afterwards.
 */
export async function expireMembershipPayment(params: {
  db: FirebaseFirestore.Firestore; paymentId: string; nowMillis: number;
}): Promise<string> {
  const {db, paymentId, nowMillis} = params;
  return db.runTransaction(async (tx) => {
    const ref = db.collection(MEMBERSHIP_PAYMENT_COLLECTION).doc(paymentId);
    const payment = parseMembershipPayment((await tx.get(ref)).data(),
      paymentId);
    if (payment.reservationReleased || payment.chargeId ||
        payment.capturedAt || !UNPAID.includes(payment.status)) {
      return payment.status;
    }
    const rejectedOrder = payment.status === "failed" &&
      payment.lastErrorCode === "orderRejected" && !payment.providerOrderId;
    if (!rejectedOrder && nowMillis < payment.checkoutExpiresAt.toMillis()) {
      return payment.status;
    }
    const checkout = await readCheckout(db, tx, payment.checkoutId);
    tx.update(ref, {reservationReleased: true, status: "expired",
      updatedAt: Timestamp.fromMillis(nowMillis)});
    if (checkout && ["creating", "open"].includes(checkout.state)) {
      tx.update(db.collection(collections.checkouts).doc(payment.checkoutId),
        {state: "expired", updatedAtMillis: nowMillis});
    }
    return "expired";
  });
}

/**
 * Why a captured payment cannot apply, or null when it can. A payment
 * applies only while the membership still ends where the payment renews
 * from, so a second payment for one period is refunded; a join (including a
 * renewal that arrives after the membership expired) also needs the plan
 * published with room, and every payment needs the program enabled on the
 * account it was paid into and the member's account to exist.
 */
export function unappliedReasonFor(params: {
  payment: MembershipPayment;
  current: HostMembershipDocument | null;
  plan: HostMembershipPlanDocument | null;
  program: HostMembershipProgramDocument | null;
  accountDeleted: boolean;
}): UnappliedReason | null {
  const {payment, current, plan, program} = params;
  if (params.accountDeleted) return "accountDeleted";
  if (!program || program.state !== "enabled" ||
      !sameBinding(bindingOf(program.payment),
        bindingOfMembershipPayment(payment))) return "programDisabled";
  if ((current?.currentPeriodEndMillis ?? null) !==
      payment.renewsPeriodEndMillis) return "periodAlreadyPaid";
  const renewing = current !== null && current.status !== "expired";
  if (renewing && (payment.kind === "join" ||
      current.billing !== "prepaid" || current.planId !== payment.planId ||
      current.interval !== payment.interval)) return "periodAlreadyPaid";
  if (!plan || plan.organizerId !== payment.organizerId) {
    return "planUnavailable";
  }
  if (renewing) return plan.status === "draft" ? "planUnavailable" : null;
  if (plan.status !== "published") return "planUnavailable";
  if (plan.memberCap !== null && plan.activeMemberCount >= plan.memberCap) {
    return "planFull";
  }
  return null;
}

/**
 * Applies one captured payment, in one transaction: a charge that already
 * exists for the payment is a no-op that only repairs the payment; a payment
 * that cannot apply moves to refundPending with its reason; otherwise the
 * period is applied to the membership, member counts move, and the
 * hostMembershipCharges charge is recorded (fee 0, host-collected, keyed by
 * the payment id).
 * @param {object} params Firestore, the payment and now.
 * @return {Promise<string>} The payment's status afterwards.
 */
export async function applyMembershipPayment(params: {
  db: FirebaseFirestore.Firestore; paymentId: string; nowMillis: number;
}): Promise<string> {
  const {db, paymentId, nowMillis} = params;
  return db.runTransaction(async (tx) => {
    const ref = db.collection(MEMBERSHIP_PAYMENT_COLLECTION).doc(paymentId);
    const payment = parseMembershipPayment((await tx.get(ref)).data(),
      paymentId);
    if (payment.status !== "captured" || payment.chargeId !== null) {
      return payment.status;
    }
    if (!payment.capturedAt || !payment.providerPaymentId) {
      throw new HostMembershipIntegrityError(
        "Captured membership payment has no capture.");
    }
    const now = Timestamp.fromMillis(nowMillis);
    const chargeRef = db.collection(collections.charges).doc(paymentId);
    const checkoutRef = db.collection(collections.checkouts)
      .doc(payment.checkoutId);
    const membershipRef = db.collection(collections.memberships)
      .doc(payment.membershipId);
    const planRef = db.collection(collections.plans).doc(payment.planId);
    const programRef = db.collection(collections.programs)
      .doc(payment.organizerId);
    const [chargeSnap, current, plan, program, checkout, deleted] =
      await Promise.all([
        tx.get(chargeRef),
        readMembership(db, tx, payment.membershipId),
        readPlan(db, tx, payment.planId),
        readProgram(db, tx, payment.organizerId),
        readCheckout(db, tx, payment.checkoutId),
        tx.get(db.collection("deletedUsers").doc(payment.uid)),
      ]);
    const markCheckout = (state: HostMembershipCheckoutDocument["state"]) => {
      if (checkout && checkout.state !== state) {
        tx.update(checkoutRef, {state, updatedAtMillis: nowMillis});
      }
    };
    if (chargeSnap.exists) {
      const charge = chargeSnap.data()!;
      tx.update(ref, {status: "applied", chargeId: paymentId,
        appliedPeriod: payment.appliedPeriod ?? {
          startMillis: charge.periodStartMillis,
          endMillis: charge.periodEndMillis},
        appliedAt: payment.appliedAt ?? now, updatedAt: now,
        recoveryDueAtMillis: nowMillis + appliedRecheckMillis});
      markCheckout("authorized");
      return "applied";
    }
    const reason = unappliedReasonFor({payment, current, plan, program,
      accountDeleted: deleted.exists});
    if (reason || !plan || !program) {
      tx.update(ref, {status: "refundPending", reservationReleased: true,
        unappliedReason: reason ?? "planUnavailable", updatedAt: now});
      markCheckout("failed");
      return "refundPending";
    }
    const binding = bindingOfMembershipPayment(payment);
    const pause = program.billingPause.state;
    const transition = nextPrepaidPaymentState({current, nowMillis,
      capturedAtMillis: payment.capturedAt.toMillis(),
      hostPaused: pause === "pausing" || pause === "paused",
      seed: {organizerId: payment.organizerId, uid: payment.uid,
        planId: payment.planId, planName: plan.name,
        interval: payment.interval, priceInPaise: payment.amountPaise,
        currency: payment.currency, checkoutId: payment.checkoutId,
        paymentId, payment: binding}});
    const next = transition.next!;
    if (!validateHostMembershipDocument(next)) {
      throw new HostMembershipIntegrityError(
        "Prepaid payment produced an invalid membership.");
    }
    const charge: HostMembershipChargeDocument = {schemaVersion: 1,
      membershipId: payment.membershipId, organizerId: payment.organizerId,
      uid: payment.uid, provider: binding.provider,
      providerSubscriptionId: null, currency: payment.currency,
      amountPaise: payment.amountPaise, feePaise: 0, transferAmountPaise: 0,
      periodStartMillis: transition.period.startMillis,
      periodEndMillis: transition.period.endMillis,
      providerAccountId: binding.providerAccountId, mode: binding.mode,
      moneyFlow: "hostCollected",
      ...(payment.routing.commercialTerms ?
        {commercialTerms: payment.routing.commercialTerms} : {}),
      transfer: {state: "notRequired", transferId: null, attempts: 0,
        lastError: null},
      createdAtMillis: nowMillis, updatedAtMillis: nowMillis};
    if (!validateHostMembershipChargeDocument(charge)) {
      throw new HostMembershipIntegrityError(
        "Prepaid payment produced an invalid charge.");
    }
    tx.set(membershipRef, next);
    moveMemberCounts(tx, {planRef, plan, programRef, program,
      delta: transition.countDelta, nowMillis});
    tx.create(chargeRef, charge);
    tx.update(ref, {status: "applied", chargeId: paymentId,
      appliedPeriod: transition.period, appliedAt: now, updatedAt: now,
      lastErrorCode: null,
      recoveryDueAtMillis: nowMillis + appliedRecheckMillis});
    markCheckout("authorized");
    return "applied";
  });
}
