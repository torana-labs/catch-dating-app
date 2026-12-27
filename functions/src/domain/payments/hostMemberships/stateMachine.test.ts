import assert from "node:assert/strict";
import test from "node:test";
import type {HostMembershipDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {
  nextMembershipState,
  nextPrepaidState,
  type MembershipSeed,
  type PrepaidMembershipIntent,
} from "./stateMachine";
import type {ProviderSubscriptionStatus} from "./billingProvider";
import {dayMillis, now, subscription} from "./testFixture";

const seed: MembershipSeed = {organizerId: "organizer-1", uid: "member-1",
  planId: "hmp_AbCdEfGhIjKlMnOpQrSt", planName: "Sunday Runners",
  interval: "monthly", priceInPaise: 49900, currency: "INR",
  checkoutId: "hmc_AbCdEfGhIjKlMnOpQrSt"};

function apply(current: HostMembershipDocument | null,
  status: ProviderSubscriptionStatus, at: number,
  extra: Partial<Parameters<typeof nextMembershipState>[0]> = {}) {
  return nextMembershipState({current,
    snapshot: subscription({status, ...(extra.snapshot ?? {})}),
    observedAtMillis: at, nowMillis: at, seed, ...extra});
}

function activeMembership(): HostMembershipDocument {
  const result = apply(null, "active", now);
  assert.ok(result.next);
  return result.next;
}

test("activation creates a valid counted membership", () => {
  const result = apply(null, "active", now);
  assert.equal(result.changed, true);
  assert.equal(result.countDelta, 1);
  assert.ok(result.next && validateHostMembershipDocument(result.next));
  assert.equal(result.next.status, "active");
  assert.equal(result.next.memberSinceMillis, now);
  assert.equal(result.next.tenure.stretchStartedAtMillis, now);
  assert.equal(result.next.currentPeriodEndMillis, now + 30 * dayMillis);
});

test("a membership takes its currency from the purchase and keeps it", () => {
  const bought = nextMembershipState({current: null, snapshot: subscription(),
    observedAtMillis: now, nowMillis: now,
    seed: {...seed, currency: "NPR"}}).next!;
  assert.equal(bought.currency, "NPR");
  assert.equal(bought.billing, "subscription");
  assert.ok(validateHostMembershipDocument(bought));
  // Later evidence about the same subscription never changes the currency.
  const later = nextMembershipState({current: bought,
    snapshot: subscription({status: "pending"}), observedAtMillis: now + 1,
    nowMillis: now + 1, seed}).next!;
  assert.equal(later.currency, "NPR");
});

test("only subscription billing carries a provider subscription", () => {
  const doc = activeMembership();
  assert.equal(validateHostMembershipDocument({...doc,
    providerSubscriptionId: null}), false);
  const prepaid = {...doc, billing: "prepaid", provider: "khalti",
    providerSubscriptionId: null, providerPlanId: null,
    statusReason: "notRenewed", status: "expired",
    payment: {provider: "khalti", moneyFlow: "hostCollected",
      providerAccountId: `kpc_${"a".repeat(32)}`,
      bindingId: `kpc_${"a".repeat(32)}`, mode: "test"},
    prepaid: {lastPaymentId: null, atPeriodEnd: "remind",
      remindedPeriodEndMillis: null}};
  assert.ok(validateHostMembershipDocument(prepaid));
  assert.equal(validateHostMembershipDocument({...prepaid,
    providerSubscriptionId: "sub_TestSub1"}), false);
  assert.equal(validateHostMembershipDocument({...doc,
    prepaid: prepaid.prepaid}), false);
});

test("provider statuses map to membership statuses", () => {
  const active = activeMembership();
  const cases: Array<[string, string, string | null]> = [
    ["pending", "past_due", null],
    ["halted", "expired", "paymentFailed"],
    ["paused", "paused", "memberPaused"],
    ["cancelled", "expired", "providerCanceled"],
    ["completed", "expired", "planCompleted"],
    ["expired", "expired", "planCompleted"],
  ];
  for (const [provider, status, reason] of cases) {
    const next = apply(active, provider as ProviderSubscriptionStatus,
      now + 1).next!;
    assert.equal(next.status, status, provider);
    assert.equal(next.statusReason, reason, provider);
    assert.ok(validateHostMembershipDocument(next), provider);
  }
  assert.equal(apply(active, "pending", now + 1).next!.pastDueSinceMillis,
    now + 1);
});

test("created and immediate authentication grant nothing yet", () => {
  assert.equal(apply(null, "created", now).next, null);
  assert.equal(apply(null, "authenticated", now).next, null);
});

test("a future start after authentication is a trial", () => {
  const trialEnd = now + 7 * dayMillis;
  const result = apply(null, "authenticated", now, {snapshot:
    subscription({status: "authenticated", startAtMillis: trialEnd,
      currentStartMillis: null, currentEndMillis: null})});
  assert.equal(result.next?.status, "trialing");
  assert.equal(result.next?.trialEndsAtMillis, trialEnd);
  assert.equal(result.next?.currentPeriodEndMillis, trialEnd);
});

test("older provider evidence never overwrites newer state", () => {
  const paused = apply(activeMembership(), "paused", now + 10).next!;
  const stale = apply(paused, "active", now + 5);
  assert.equal(stale.outcome, "stale");
  assert.equal(stale.next, paused);
  // A local intent carries the provider's fresh response and always applies.
  const resumed = apply(paused, "active", now + 5, {intent: "memberResume"});
  assert.equal(resumed.next?.status, "active");
});

test("duplicate evidence is a no-op that keeps the revision", () => {
  const active = activeMembership();
  const again = apply(active, "active", now + 1);
  assert.equal(again.changed, false);
  assert.equal(again.next?.revision, active.revision);
  assert.equal(again.countDelta, 0);
});

test("pause initiator comes from the intent and is kept on replay", () => {
  const hostPaused = apply(activeMembership(), "paused", now + 1,
    {intent: "hostPause"}).next!;
  assert.deepEqual(hostPaused.pause, {initiator: "host",
    pausedAtMillis: now + 1});
  assert.equal(hostPaused.statusReason, "hostPaused");
  const replay = apply(hostPaused, "paused", now + 2).next!;
  assert.equal(replay.pause?.initiator, "host");
});

test("cancel at period end is canceling until the provider ends it", () => {
  const canceling = apply(activeMembership(), "active", now + 1,
    {intent: "memberCancel"}).next!;
  assert.equal(canceling.status, "canceling");
  assert.equal(canceling.cancelAtPeriodEnd, true);
  const renewed = apply(canceling, "active", now + 2).next!;
  assert.equal(renewed.status, "canceling");
  const ended = apply(canceling, "cancelled", now + 3);
  assert.equal(ended.next?.status, "expired");
  assert.equal(ended.next?.statusReason, "memberCanceled");
  assert.equal(ended.countDelta, -1);
});

test("tenure accumulates across pause, expiry and rejoin", () => {
  const active = activeMembership();
  const paused = apply(active, "paused", now + 10 * dayMillis).next!;
  assert.equal(paused.tenure.accumulatedMillis, 10 * dayMillis);
  assert.equal(paused.tenure.stretchStartedAtMillis, null);
  const resumed = apply(paused, "active", now + 20 * dayMillis).next!;
  const expired = apply(resumed, "cancelled", now + 25 * dayMillis).next!;
  assert.deepEqual(expired.tenure, {accumulatedMillis: 15 * dayMillis,
    stretchStartedAtMillis: null});
  // Rejoining with a new subscription keeps member-since and tenure.
  const rejoined = nextMembershipState({current: expired,
    snapshot: subscription({id: "sub_TestSub2", status: "active"}),
    observedAtMillis: now + 30 * dayMillis,
    nowMillis: now + 30 * dayMillis,
    seed: {...seed, checkoutId: "hmc_ZyXwVuTsRqPoNmLkJiHg"}});
  assert.equal(rejoined.countDelta, 1);
  assert.equal(rejoined.next?.memberSinceMillis, now);
  assert.equal(rejoined.next?.providerSubscriptionId, "sub_TestSub2");
  assert.equal(rejoined.next?.lastCheckoutId, "hmc_ZyXwVuTsRqPoNmLkJiHg");
  assert.deepEqual(rejoined.next?.tenure, {accumulatedMillis: 15 * dayMillis,
    stretchStartedAtMillis: now + 30 * dayMillis});
});

test("transitions carry the trigger-owned savings totals", () => {
  const saved = {...activeMembership(), savedInPaise: 35000,
    memberPricedBookings: 2};
  const paused = apply(saved, "paused", now + dayMillis).next!;
  assert.equal(paused.savedInPaise, 35000);
  assert.equal(paused.memberPricedBookings, 2);
  assert.ok(validateHostMembershipDocument(paused));
  const expired = apply(paused, "cancelled", now + 2 * dayMillis).next!;
  const rejoined = nextMembershipState({current: expired,
    snapshot: subscription({id: "sub_TestSub2", status: "active"}),
    observedAtMillis: now + 3 * dayMillis, nowMillis: now + 3 * dayMillis,
    seed: {...seed, checkoutId: "hmc_ZyXwVuTsRqPoNmLkJiHg"}}).next!;
  assert.equal(rejoined.savedInPaise, 35000);
  assert.equal(rejoined.memberPricedBookings, 2);
  // A membership without totals yet gets none invented.
  assert.equal("savedInPaise" in activeMembership(), false);
});

test("evidence about another subscription never touches a live one", () => {
  const active = activeMembership();
  const other = nextMembershipState({current: active,
    snapshot: subscription({id: "sub_TestSub9", status: "cancelled"}),
    observedAtMillis: now + 1, nowMillis: now + 1, seed});
  assert.equal(other.outcome, "ignored");
  assert.equal(other.next, active);
});

test("a halted subscription that recovers is revived", () => {
  const halted = apply(activeMembership(), "halted", now + 1);
  assert.equal(halted.countDelta, -1);
  const revived = apply(halted.next, "active", now + 2);
  assert.equal(revived.next?.status, "active");
  assert.equal(revived.countDelta, 1);
});

const khaltiConnection = `kpc_${"a".repeat(32)}`;

function prepaidMembership(overrides: Partial<HostMembershipDocument> = {}):
  HostMembershipDocument {
  return {...activeMembership(), billing: "prepaid", provider: "khalti",
    currency: "NPR", providerSubscriptionId: null, providerPlanId: null,
    payment: {provider: "khalti", moneyFlow: "hostCollected",
      providerAccountId: khaltiConnection, bindingId: khaltiConnection,
      mode: "test"},
    prepaid: {lastPaymentId: "mp_TestPayment1", atPeriodEnd: "remind",
      remindedPeriodEndMillis: null}, ...overrides};
}

function prepaid(current: HostMembershipDocument,
  intent: PrepaidMembershipIntent, at = now + dayMillis, hostPaused = false) {
  const result = nextPrepaidState({current, intent, nowMillis: at,
    hostPaused});
  if (result.next) assert.ok(validateHostMembershipDocument(result.next));
  return result;
}

test("prepaid intents never touch a subscription-billed membership", () => {
  const active = activeMembership();
  for (const intent of ["memberPause", "memberCancel", "hostPause",
    "accountDeleted"] as const) {
    const result = prepaid(active, intent);
    assert.equal(result.outcome, "ignored", intent);
    assert.equal(result.next, active, intent);
  }
});

test("a prepaid cancel runs to the period end and can be undone", () => {
  const canceling = prepaid(prepaidMembership(), "memberCancel");
  assert.equal(canceling.next?.status, "canceling");
  assert.equal(canceling.next?.cancelAtPeriodEnd, true);
  assert.equal(canceling.next?.prepaid?.atPeriodEnd, "expire");
  assert.equal(canceling.countDelta, 0);
  // Period dates are untouched: nothing is refunded or shortened.
  assert.equal(canceling.next?.currentPeriodEndMillis, now + 30 * dayMillis);
  const kept = prepaid(canceling.next!, "memberResume");
  assert.equal(kept.next?.status, "active");
  assert.equal(kept.next?.cancelAtPeriodEnd, false);
  assert.equal(kept.next?.prepaid?.atPeriodEnd, "remind");
  // Undoing during a host billing pause restores the host's suppression.
  assert.equal(prepaid(canceling.next!, "memberResume", now + dayMillis,
    true).next?.prepaid?.atPeriodEnd, "hostPause");
  // A past-due member who cancels stays due until the job expires them.
  const due = prepaid(prepaidMembership({status: "past_due",
    pastDueSinceMillis: now}), "memberCancel").next!;
  assert.equal(due.status, "past_due");
  assert.equal(due.prepaid?.atPeriodEnd, "expire");
});

test("a prepaid pause is recorded for the end, or applies once it passed",
  () => {
    const pending = prepaid(prepaidMembership(), "memberPause").next!;
    assert.equal(pending.status, "active");
    assert.equal(pending.pause, null);
    assert.equal(pending.prepaid?.atPeriodEnd, "pause");
    assert.equal(prepaid(pending, "memberResume").next?.prepaid?.atPeriodEnd,
      "remind");
    const late = now + 31 * dayMillis;
    const paused = prepaid(prepaidMembership(), "memberPause", late).next!;
    assert.equal(paused.status, "paused");
    assert.equal(paused.statusReason, "memberPaused");
    assert.deepEqual(paused.pause, {initiator: "member",
      pausedAtMillis: late});
    assert.equal(paused.tenure.stretchStartedAtMillis, null);
    // A paused prepaid member resumes by paying a renewal, not an intent.
    assert.equal(prepaid(paused, "memberResume", late + 1).outcome,
      "ignored");
  });

test("a prepaid host pause suppresses reminders, then resumes due", () => {
  const suppressed = prepaid(prepaidMembership(), "hostPause").next!;
  assert.equal(suppressed.status, "active");
  assert.equal(suppressed.prepaid?.atPeriodEnd, "hostPause");
  // Resumed before the period end: reminders simply resume.
  const back = prepaid(suppressed, "hostResume").next!;
  assert.equal(back.status, "active");
  assert.equal(back.prepaid?.atPeriodEnd, "remind");
  // Paused after the end (or while due): paused at once and still counted.
  const late = now + 31 * dayMillis;
  const paused = prepaid(prepaidMembership(), "hostPause", late);
  assert.equal(paused.next?.status, "paused");
  assert.equal(paused.next?.statusReason, "hostPaused");
  assert.equal(paused.countDelta, 0);
  assert.notEqual(paused.next?.tenure.stretchStartedAtMillis, null);
  const resumeAt = late + 40 * dayMillis;
  const due = prepaid(paused.next!, "hostResume", resumeAt).next!;
  assert.equal(due.status, "past_due");
  assert.equal(due.pause, null);
  assert.equal(due.pastDueSinceMillis, resumeAt);
  // The paused stretch is not billed: the due period ends at the resume, so
  // the renewal reminder is fresh and grace runs from here.
  assert.equal(due.currentPeriodEndMillis, resumeAt);
  // A suppressed member whose period ended before the job paused them
  // falls due on resume too.
  assert.equal(prepaid(suppressed, "hostResume", late).next?.status,
    "past_due");
  // A member's own pending pause or cancel outlasts the host's pause.
  const ownPause = prepaid(prepaidMembership(), "memberPause").next!;
  assert.equal(prepaid(ownPause, "hostPause").outcome, "ignored");
  const memberPaused = prepaid(prepaidMembership(), "memberPause",
    late).next!;
  assert.equal(prepaid(memberPaused, "hostResume", late + 1).outcome,
    "ignored");
});

test("account deletion expires a prepaid membership at once", () => {
  for (const current of [prepaidMembership(),
    prepaidMembership({status: "canceling", cancelAtPeriodEnd: true})]) {
    const ended = prepaid(current, "accountDeleted");
    assert.equal(ended.next?.status, "expired");
    assert.equal(ended.next?.statusReason, "memberCanceled");
    assert.equal(ended.next?.cancelAtPeriodEnd, false);
    assert.equal(ended.countDelta, -1);
    assert.equal(prepaid(ended.next!, "accountDeleted").outcome, "ignored");
  }
});

test("a prepaid membership without a ledger block reads as remind", () => {
  const bare = prepaidMembership();
  delete bare.prepaid;
  assert.ok(validateHostMembershipDocument(bare));
  const pending = prepaid(bare, "memberPause").next!;
  assert.deepEqual(pending.prepaid, {lastPaymentId: null,
    atPeriodEnd: "pause", remindedPeriodEndMillis: null});
});
