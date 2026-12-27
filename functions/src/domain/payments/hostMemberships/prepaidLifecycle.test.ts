import assert from "node:assert/strict";
import test from "node:test";
import type {
  HostMembershipDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {endAccountHostMemberships} from "./accountDeletion";
import {advanceHostBillingPause} from "./billingPause";
import type {HostMembershipBillingProvider} from "./billingProvider";
import {membershipIsEntitled} from "./entitlement";
import {hostMembershipId} from "./ids";
import {manageMyHostMembershipHandler} from "./selfServe";
import {
  callable,
  dayMillis,
  now,
  organizerId,
  plan,
  planId,
  program,
  seedStore,
  testDeps,
} from "./testFixture";

const khaltiConnection = `kpc_${"b".repeat(32)}`;
const khaltiPayment = {provider: "khalti" as const,
  moneyFlow: "hostCollected" as const, providerAccountId: khaltiConnection,
  bindingId: khaltiConnection, mode: "test" as const};
const periodEnd = now + 20 * dayMillis;

/** A Khalti member ten days into a paid month. */
function prepaidMembership(uid: string,
  overrides: Partial<HostMembershipDocument> = {}): HostMembershipDocument {
  const joined = now - 10 * dayMillis;
  return {schemaVersion: 1, organizerId, uid, planId,
    planName: "Sunday Runners", interval: "monthly", status: "active",
    statusReason: null, priceInPaise: 150000, currency: "NPR",
    currentPeriodStartMillis: joined, currentPeriodEndMillis: periodEnd,
    trialEndsAtMillis: null, cancelAtPeriodEnd: false, pause: null,
    pastDueSinceMillis: null, memberSinceMillis: joined,
    tenure: {accumulatedMillis: 0, stretchStartedAtMillis: joined},
    provider: "khalti", billing: "prepaid", providerSubscriptionId: null,
    providerPlanId: null, prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "remind", remindedPeriodEndMillis: null},
    payment: khaltiPayment, providerEventAtMillis: joined,
    lastCheckoutId: "hmc_AbCdEfGhIjKlMnOpQrSt", revision: 1,
    createdAtMillis: joined, updatedAtMillis: joined, ...overrides};
}

type Docs = Record<string, Record<string, unknown>>;

function prepaidStore(memberships: HostMembershipDocument[],
  programOverrides: Partial<HostMembershipProgramDocument> = {}) {
  const docs: Docs = {
    [`hostMembershipPrograms/${organizerId}`]: program({
      payment: khaltiPayment, memberCount: memberships.length,
      ...programOverrides}) as unknown as Record<string, unknown>,
    [`hostMembershipPlans/${planId}`]: plan({
      activeMemberCount: memberships.length}) as unknown as
      Record<string, unknown>,
  };
  for (const membership of memberships) {
    assert.ok(validateHostMembershipDocument(membership));
    docs[`hostMemberships/${hostMembershipId(organizerId, membership.uid)}`] =
      membership as unknown as Record<string, unknown>;
  }
  return seedStore(docs);
}

/**
 * Deps whose provider fails any call, and that record every attempt to reach
 * one. Background paths swallow provider errors, so tests assert the record
 * stays empty rather than relying on a throw surfacing.
 */
function noProviderDeps(db: ReturnType<typeof seedStore>) {
  const touches: string[] = [];
  const provider = new Proxy({} as HostMembershipBillingProvider, {
    get(_target, property) {
      // Awaiting a provider reads `then`; that is not a provider call.
      if (property === "then") return undefined;
      return () => {
        touches.push(String(property));
        throw new Error(`Prepaid billing called the provider: ${
          String(property)}`);
      };
    },
  });
  const deps = testDeps(db, undefined, {
    merchantProvider: async () => {
      touches.push("merchantProvider");
      return provider;
    },
    platformProvider: async () => {
      touches.push("platformProvider");
      return provider;
    },
  });
  return {deps, touches};
}

const membershipOf = (db: ReturnType<typeof seedStore>, uid: string) =>
  db.getDoc(`hostMemberships/${hostMembershipId(organizerId, uid)}`) as
    unknown as HostMembershipDocument;

const manage = (deps: ReturnType<typeof noProviderDeps>["deps"],
  uid: string, action: string) => manageMyHostMembershipHandler(
  callable(uid, {action, membershipId: hostMembershipId(organizerId, uid)}),
  deps);

test("a prepaid member cancels to the period end and can undo it",
  async () => {
    const db = prepaidStore([prepaidMembership("member-1")]);
    const {deps, touches} = noProviderDeps(db);
    const canceled = await manage(deps, "member-1", "cancelAtPeriodEnd");
    assert.deepEqual(canceled, {
      membershipId: hostMembershipId(organizerId, "member-1"),
      status: "canceling", cancelAtPeriodEnd: true,
      currentPeriodEndMillis: periodEnd, atPeriodEnd: "expire"});
    const stored = membershipOf(db, "member-1");
    // Still entitled and still counted until the paid period ends.
    assert.equal(membershipIsEntitled(stored, now + dayMillis), true);
    assert.equal(db.getDoc(`hostMembershipPlans/${planId}`)!
      .activeMemberCount, 1);
    // As on subscription billing, a canceling member cannot cancel again.
    await assert.rejects(manage(deps, "member-1", "cancelAtPeriodEnd"),
      /cannot be changed that way/);
    assert.equal(membershipOf(db, "member-1").revision, stored.revision);
    const kept = await manage(deps, "member-1", "resume");
    assert.equal(kept.status, "active");
    assert.equal(kept.cancelAtPeriodEnd, false);
    assert.equal(kept.atPeriodEnd, "remind");
    // Nothing is pending any more, so there is nothing to resume.
    await assert.rejects(manage(deps, "member-1", "resume"),
      /cannot be changed that way/);
    assert.deepEqual(touches, []);
  });

test("a prepaid pause keeps benefits to the period end", async () => {
  const db = prepaidStore([prepaidMembership("member-1"),
    prepaidMembership("member-2", {currentPeriodEndMillis: now - dayMillis,
      currentPeriodStartMillis: now - 31 * dayMillis})]);
  const {deps, touches} = noProviderDeps(db);
  const pending = await manage(deps, "member-1", "pause");
  assert.equal(pending.status, "active");
  assert.equal(pending.atPeriodEnd, "pause");
  const stored = membershipOf(db, "member-1");
  assert.equal(stored.pause, null);
  assert.equal(membershipIsEntitled(stored, now + dayMillis), true);
  const undone = await manage(deps, "member-1", "resume");
  assert.equal(undone.atPeriodEnd, "remind");
  // A pause after the paid period ended (before the daily job ran) applies
  // at once; resuming then means paying a renewal.
  const paused = await manage(deps, "member-2", "pause");
  assert.equal(paused.status, "paused");
  const member2 = membershipOf(db, "member-2");
  assert.equal(member2.statusReason, "memberPaused");
  assert.equal(membershipIsEntitled(member2, now + dayMillis), false);
  await assert.rejects(manage(deps, "member-2", "resume"),
    /Renew your membership/);
  assert.deepEqual(touches, []);
});

test("a host billing pause and resume move prepaid members locally",
  async () => {
    const db = prepaidStore([
      prepaidMembership("member-1"),
      prepaidMembership("member-2", {status: "past_due",
        currentPeriodEndMillis: now - dayMillis,
        currentPeriodStartMillis: now - 31 * dayMillis,
        pastDueSinceMillis: now - dayMillis}),
      prepaidMembership("member-3", {prepaid: {
        lastPaymentId: "mp_TestPayment3", atPeriodEnd: "pause",
        remindedPeriodEndMillis: null}}),
    ], {billingPause: {state: "pausing", requestedAtMillis: now,
      requestedBy: "host-1", processedCount: 0, cursor: null}});
    const {deps, touches} = noProviderDeps(db);
    assert.equal(await advanceHostBillingPause(organizerId, deps), "done");
    const pauseState = db.getDoc(`hostMembershipPrograms/${organizerId}`)!
      .billingPause as HostMembershipProgramDocument["billingPause"];
    assert.equal(pauseState.state, "paused");
    assert.equal(pauseState.processedCount, 2);
    // In its paid period: reminders suppressed, paused when it ends.
    const inPeriod = membershipOf(db, "member-1");
    assert.equal(inPeriod.status, "active");
    assert.equal(inPeriod.prepaid?.atPeriodEnd, "hostPause");
    // Already due: paused by the host at once and still entitled.
    const due = membershipOf(db, "member-2");
    assert.equal(due.status, "paused");
    assert.equal(due.statusReason, "hostPaused");
    assert.equal(due.pastDueSinceMillis, null);
    assert.equal(membershipIsEntitled(due, now + 60 * dayMillis), true);
    // A member's own pending pause is theirs and is left alone.
    assert.equal(membershipOf(db, "member-3").prepaid?.atPeriodEnd, "pause");
    // Members cannot restart billing during the host's pause, and undoing
    // a cancel keeps the host's suppression.
    await assert.rejects(manage(deps, "member-2", "resume"), /paused billing/);
    await manage(deps, "member-1", "cancelAtPeriodEnd");
    const kept = await manage(deps, "member-1", "resume");
    assert.equal(kept.atPeriodEnd, "hostPause");

    db.setDoc(`hostMembershipPrograms/${organizerId}`, {
      ...db.getDoc(`hostMembershipPrograms/${organizerId}`)!,
      billingPause: {state: "resuming", requestedAtMillis: now,
        requestedBy: "host-1", processedCount: 0, cursor: null}});
    assert.equal(await advanceHostBillingPause(organizerId, deps), "done");
    assert.equal(membershipOf(db, "member-1").prepaid?.atPeriodEnd, "remind");
    // Host-paused members fall due now, with a fresh reminder and grace.
    const resumed = membershipOf(db, "member-2");
    assert.equal(resumed.status, "past_due");
    assert.equal(resumed.pause, null);
    assert.ok(resumed.pastDueSinceMillis! >= now);
    assert.equal(resumed.currentPeriodEndMillis, resumed.pastDueSinceMillis);
    assert.equal(membershipIsEntitled(resumed, now + dayMillis), true);
    assert.equal(membershipOf(db, "member-3").prepaid?.atPeriodEnd, "pause");
    // No transition moved a member count.
    assert.equal(db.getDoc(`hostMembershipPrograms/${organizerId}`)!
      .memberCount, 3);
    assert.deepEqual(touches, []);
  });

test("account deletion expires prepaid memberships at once", async () => {
  const db = prepaidStore([prepaidMembership("member-1", {
    status: "canceling", cancelAtPeriodEnd: true, prepaid: {
      lastPaymentId: "mp_TestPayment1", atPeriodEnd: "expire",
      remindedPeriodEndMillis: null}})]);
  const {deps, touches} = noProviderDeps(db);
  assert.equal(await endAccountHostMemberships("member-1", deps), 1);
  const ended = membershipOf(db, "member-1");
  assert.equal(ended.status, "expired");
  assert.equal(ended.statusReason, "memberCanceled");
  assert.equal(ended.tenure.stretchStartedAtMillis, null);
  assert.ok(validateHostMembershipDocument(ended));
  assert.equal(db.getDoc(`hostMembershipPlans/${planId}`)!
    .activeMemberCount, 0);
  assert.equal(db.getDoc(`hostMembershipPrograms/${organizerId}`)!
    .memberCount, 0);
  // An expired membership is not ended twice.
  assert.equal(await endAccountHostMemberships("member-1", deps), 0);
  assert.deepEqual(touches, []);
});
