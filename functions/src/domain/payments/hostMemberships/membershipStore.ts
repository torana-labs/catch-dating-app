import type {
  HostMembershipCheckoutDocument,
  HostMembershipDocument,
  HostMembershipPlanDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipCheckoutDocument} from
  "../../../platform/generated/validators/hostMembershipCheckoutDocument";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {validateHostMembershipPlanDocument} from
  "../../../platform/generated/validators/hostMembershipPlanDocument";
import {validateHostMembershipProgramDocument} from
  "../../../platform/generated/validators/hostMembershipProgramDocument";
import type {ProviderSubscriptionSnapshot} from "./billingProvider";
import {hostMembershipId, isHostMembershipCheckoutId} from "./ids";
import type {MembershipPaymentBinding} from "./runtime";
import {
  nextMembershipState,
  nextPrepaidState,
  prepaidStateOf,
  type MembershipIntent,
  type PrepaidMembershipIntent,
} from "./stateMachine";

export const collections = {
  programs: "hostMembershipPrograms",
  plans: "hostMembershipPlans",
  memberships: "hostMemberships",
  checkouts: "hostMembershipCheckouts",
  charges: "hostMembershipCharges",
  receipts: "hostMembershipWebhookReceipts",
  benefitUses: "hostMembershipBenefitUses",
  eventRules: "eventMembershipRules",
} as const;

type Tx = FirebaseFirestore.Transaction;
type Db = FirebaseFirestore.Firestore;

export class HostMembershipIntegrityError extends Error {}

function integrity(message: string): never {
  throw new HostMembershipIntegrityError(message);
}

export async function readValid<T>(tx: Tx, ref: FirebaseFirestore
  .DocumentReference, validate: (value: unknown) => value is T):
  Promise<T | null> {
  const snap = await tx.get(ref);
  if (!snap.exists) return null;
  const data = snap.data();
  if (!validate(data)) integrity(`Invalid ${ref.path}`);
  return data;
}

export const readMembership = (db: Db, tx: Tx, id: string) =>
  readValid<HostMembershipDocument>(tx,
    db.collection(collections.memberships).doc(id),
    validateHostMembershipDocument);
export const readPlan = (db: Db, tx: Tx, id: string) =>
  readValid<HostMembershipPlanDocument>(tx,
    db.collection(collections.plans).doc(id),
    validateHostMembershipPlanDocument);
export const readProgram = (db: Db, tx: Tx, organizerId: string) =>
  readValid<HostMembershipProgramDocument>(tx,
    db.collection(collections.programs).doc(organizerId),
    validateHostMembershipProgramDocument);
export const readCheckout = (db: Db, tx: Tx, id: string) =>
  readValid<HostMembershipCheckoutDocument>(tx,
    db.collection(collections.checkouts).doc(id),
    validateHostMembershipCheckoutDocument);

/**
 * The provider subscription of a subscription-billed membership. A prepaid
 * membership has none, so subscription actions never reach it.
 */
export function subscriptionIdOf(membership: HostMembershipDocument): string {
  if (membership.billing !== "subscription" ||
      !membership.providerSubscriptionId) {
    integrity("Membership has no provider subscription.");
  }
  return membership.providerSubscriptionId;
}

/** Moves the plan and program non-expired member counts together. */
export function moveMemberCounts(tx: Tx, params: {
  planRef: FirebaseFirestore.DocumentReference;
  plan: HostMembershipPlanDocument | null;
  programRef: FirebaseFirestore.DocumentReference;
  program: HostMembershipProgramDocument | null;
  delta: number;
  nowMillis: number;
}): void {
  const {plan, program, delta} = params;
  if (delta === 0) return;
  if (plan) {
    tx.update(params.planRef, {activeMemberCount: Math.max(0,
      plan.activeMemberCount + delta)});
  }
  if (program) {
    tx.update(params.programRef, {memberCount: Math.max(0,
      program.memberCount + delta), updatedAtMillis: params.nowMillis});
  }
}

export interface AppliedPrepaidIntent {
  membership: HostMembershipDocument | null;
  changed: boolean;
}

/**
 * The prepaid counterpart of applySubscriptionSnapshot: applies a member,
 * host or account intent to a prepaid membership and moves member counters
 * in the same transaction. Prepaid billing has no provider subscription, so
 * this never calls a provider; a subscription-billed membership is left as
 * it is.
 */
export async function applyPrepaidIntent(params: {
  db: Db;
  membershipId: string;
  intent: PrepaidMembershipIntent;
  nowMillis: number;
}): Promise<AppliedPrepaidIntent> {
  const {db, membershipId, nowMillis} = params;
  return db.runTransaction(async (tx) => {
    const membershipRef = db.collection(collections.memberships)
      .doc(membershipId);
    const current = await readMembership(db, tx, membershipId);
    if (!current || current.billing !== "prepaid") {
      return {membership: current, changed: false};
    }
    const planRef = db.collection(collections.plans).doc(current.planId);
    const programRef = db.collection(collections.programs)
      .doc(current.organizerId);
    const [plan, program] = await Promise.all([
      readPlan(db, tx, current.planId),
      readProgram(db, tx, current.organizerId),
    ]);
    const pauseState = program?.billingPause.state;
    const transition = nextPrepaidState({current, intent: params.intent,
      nowMillis, hostPaused: pauseState === "pausing" ||
        pauseState === "paused"});
    const next = transition.next;
    if (!transition.changed || !next) {
      return {membership: current, changed: false};
    }
    if (!validateHostMembershipDocument(next)) {
      integrity("Prepaid transition produced an invalid document.");
    }
    tx.set(membershipRef, next);
    moveMemberCounts(tx, {planRef, plan, programRef, program,
      delta: transition.countDelta, nowMillis});
    return {membership: next, changed: true};
  });
}

/**
 * Records, in the transaction that enqueues a prepaid renewal reminder, the
 * period end it was sent for (prepaid.remindedPeriodEndMillis). Nothing else
 * changes, so it is not a transition and bumps no revision.
 */
export function recordRenewalReminded(db: Db, tx: Tx, params: {
  membershipId: string;
  membership: HostMembershipDocument;
  periodEndMillis: number;
}): void {
  const prepaid = prepaidStateOf(params.membership);
  if (params.membership.billing !== "prepaid" ||
      prepaid.remindedPeriodEndMillis === params.periodEndMillis) return;
  tx.update(db.collection(collections.memberships).doc(params.membershipId),
    {prepaid: {...prepaid, remindedPeriodEndMillis: params.periodEndMillis}});
}

export interface AppliedSnapshot {
  membershipId: string | null;
  membership: HostMembershipDocument | null;
  checkoutId: string | null;
  outcome: "applied" | "stale" | "ignored";
}

/**
 * The writer of subscription-billed hostMemberships (applyPrepaidIntent
 * writes prepaid ones) apart from the savings totals, which
 * onHostMembershipBenefitUseWritten keeps and every transition carries.
 * Resolves the purchase from the provider subscription's Catch notes,
 * applies the pure transition and moves member counters in the same
 * transaction.
 */
export async function applySubscriptionSnapshot(params: {
  db: Db;
  snapshot: ProviderSubscriptionSnapshot;
  observedAtMillis: number;
  nowMillis: number;
  catchProject: string;
  intent?: MembershipIntent | null;
  expectedMembershipId?: string;
  /**
   * The account the snapshot was read from or delivered by. A snapshot only
   * applies to a checkout created on that same account, so an organizer's
   * merchant account can never write another account's memberships.
   */
  deliveredBy?: Pick<MembershipPaymentBinding, "moneyFlow" | "bindingId">;
}): Promise<AppliedSnapshot> {
  const {db, snapshot, nowMillis} = params;
  const ignored: AppliedSnapshot = {membershipId: null, membership: null,
    checkoutId: null, outcome: "ignored"};
  const checkoutId = snapshot.notes.catchCheckoutId;
  if (snapshot.notes.catchProject !== params.catchProject ||
      !isHostMembershipCheckoutId(checkoutId)) return ignored;
  return db.runTransaction(async (tx) => {
    const checkoutRef = db.collection(collections.checkouts).doc(checkoutId);
    const checkout = await readCheckout(db, tx, checkoutId);
    if (!checkout || checkout.uid !== snapshot.notes.uid ||
        checkout.organizerId !== snapshot.notes.organizerId ||
        checkout.planId !== snapshot.notes.planId ||
        checkout.providerSubscriptionId !== null &&
          checkout.providerSubscriptionId !== snapshot.id) {
      return {...ignored, checkoutId};
    }
    const delivered = params.deliveredBy;
    if (delivered) {
      const owner = checkout.payment;
      const ownerFlow = owner?.moneyFlow ?? "platformSplit";
      if (ownerFlow !== delivered.moneyFlow ||
          ownerFlow === "hostCollected" &&
            owner?.bindingId !== delivered.bindingId) {
        return {...ignored, checkoutId};
      }
    }
    const membershipId = hostMembershipId(checkout.organizerId, checkout.uid);
    if (params.expectedMembershipId &&
        params.expectedMembershipId !== membershipId) {
      return {...ignored, checkoutId};
    }
    const membershipRef = db.collection(collections.memberships)
      .doc(membershipId);
    const planRef = db.collection(collections.plans).doc(checkout.planId);
    const programRef = db.collection(collections.programs)
      .doc(checkout.organizerId);
    const [current, plan, program] = await Promise.all([
      readMembership(db, tx, membershipId),
      readPlan(db, tx, checkout.planId),
      readProgram(db, tx, checkout.organizerId),
    ]);
    const transition = nextMembershipState({current, snapshot,
      observedAtMillis: params.observedAtMillis, nowMillis,
      intent: params.intent ?? null,
      seed: plan ? {organizerId: checkout.organizerId, uid: checkout.uid,
        planId: checkout.planId, planName: plan.name,
        interval: checkout.interval, priceInPaise: checkout.priceInPaise,
        currency: snapshot.currency, checkoutId} : null});
    let next = transition.next;
    // The membership records the account its current subscription lives on.
    if (next && checkout.payment &&
        next.providerSubscriptionId === snapshot.id) {
      next = {...next, payment: {...checkout.payment}};
    }
    if (transition.outcome === "applied" && next) {
      if (!validateHostMembershipDocument(next)) {
        integrity("Membership transition produced an invalid document.");
      }
      tx.set(membershipRef, next);
      moveMemberCounts(tx, {planRef, plan, programRef, program,
        delta: transition.countDelta, nowMillis});
    }
    const owned = next?.providerSubscriptionId === snapshot.id;
    const checkoutState: HostMembershipCheckoutDocument["state"] =
      owned && next && next.status !== "expired" ? "authorized" :
        ["halted", "cancelled", "completed", "expired"]
          .includes(snapshot.status) && checkout.state !== "authorized" ?
          "failed" : checkout.state;
    if (checkoutState !== checkout.state ||
        checkout.providerSubscriptionId === null) {
      tx.update(checkoutRef, {state: checkoutState,
        providerSubscriptionId: snapshot.id, updatedAtMillis: nowMillis});
    }
    return {membershipId, membership: next, checkoutId,
      outcome: transition.outcome};
  });
}
