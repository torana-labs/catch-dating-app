import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import type {
  HostMembershipDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import type {BridgeConfig} from "../../messaging/transactional/config";
import {messages, parseMessage} from "../../messaging/transactional/model";
import {renewalReminderPort} from
  "../../messaging/hostMembershipRenewals/renewalReminderPort";
import {hostMembershipId} from "./ids";
import {
  actingTimeZones,
  localHour,
  renewalReminderDue,
  runPrepaidRenewals,
  type RenewalReminderPort,
} from "./renewals";
import {
  dayMillis,
  organizerId,
  plan,
  planId,
  program,
  seedStore,
} from "./testFixture";

const hourMillis = 60 * 60 * 1000;
/** A repeat of the same run, still inside the market's hour. */
const rerunMillis = 10 * 60 * 1000;
/** 05:00 UTC: 10:45 in Kathmandu and 10:30 in Kolkata, midnight in New York. */
const at = Date.UTC(2026, 11, 22, 5, 0, 0);
const khaltiConnection = `kpc_${"b".repeat(32)}`;
const khaltiPayment = {provider: "khalti" as const,
  moneyFlow: "hostCollected" as const, providerAccountId: khaltiConnection,
  bindingId: khaltiConnection, mode: "live" as const};

const lanesOn: BridgeConfig = {
  lanes: {guestPaymentReceipt: {email: false, whatsapp: false},
    hostMembershipRenewalReminder: {email: true, whatsapp: true},
    paymentRequest: {email: false, whatsapp: false},
    eventRunUpdate: {email: false, whatsapp: false}},
  catchWhatsapp: {wabaId: "100", phoneNumberId: "200"},
};
const lanesOff: BridgeConfig = {
  lanes: {guestPaymentReceipt: {email: true, whatsapp: true},
    hostMembershipRenewalReminder: {email: false, whatsapp: false},
    paymentRequest: {email: false, whatsapp: false},
    eventRunUpdate: {email: false, whatsapp: false}},
  catchWhatsapp: {wabaId: "100", phoneNumberId: "200"},
};

/** A Kathmandu member on a monthly plan whose paid period ends at end. */
function member(uid: string, end: number,
  overrides: Partial<HostMembershipDocument> = {}): HostMembershipDocument {
  const start = end - 30 * dayMillis;
  return {schemaVersion: 1, organizerId, uid, planId,
    planName: "Sunday Runners", interval: "monthly", status: "active",
    statusReason: null, priceInPaise: 150000, currency: "NPR",
    currentPeriodStartMillis: start, currentPeriodEndMillis: end,
    trialEndsAtMillis: null, cancelAtPeriodEnd: false, pause: null,
    pastDueSinceMillis: null, memberSinceMillis: start,
    tenure: {accumulatedMillis: 0, stretchStartedAtMillis: start},
    provider: "khalti", billing: "prepaid", providerSubscriptionId: null,
    providerPlanId: null, prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "remind", remindedPeriodEndMillis: null},
    payment: khaltiPayment, providerEventAtMillis: start,
    lastCheckoutId: "hmc_AbCdEfGhIjKlMnOpQrSt", revision: 1,
    createdAtMillis: start, updatedAtMillis: start, ...overrides};
}

function store(memberships: HostMembershipDocument[],
  programOverrides: Partial<HostMembershipProgramDocument> = {}) {
  const docs: Record<string, Record<string, unknown>> = {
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

type Store = ReturnType<typeof store>;

const membershipOf = (db: Store, uid: string) =>
  db.getDoc(`hostMemberships/${hostMembershipId(organizerId, uid)}`) as
    unknown as HostMembershipDocument;

function outbox(db: Store) {
  return [...db.docs.entries()]
    .filter(([path]) => path.startsWith(`${messages}/`))
    .map(([, value]) => parseMessage(value));
}

function run(db: Store, options: {nowMillis?: number; expiry?: boolean;
  config?: BridgeConfig; remind?: RenewalReminderPort; pageSize?: number;
  scheduledAtMillis?: number} = {}) {
  const nowMillis = options.nowMillis ?? at;
  return runPrepaidRenewals({db: db as unknown as Firestore, nowMillis,
    scheduledAtMillis: options.scheduledAtMillis ?? nowMillis,
    expiryEnabled: options.expiry ?? false,
    remind: options.remind ?? renewalReminderPort(
      db as unknown as Firestore, options.config ?? lanesOn),
    pageSize: options.pageSize});
}

const counts = (db: Store) => ({
  plan: (db.getDoc(`hostMembershipPlans/${planId}`) as
    {activeMemberCount: number}).activeMemberCount,
  program: (db.getDoc(`hostMembershipPrograms/${organizerId}`) as
    {memberCount: number}).memberCount,
});

test("each market acts only in its own 10:00 local hour", () => {
  assert.equal(localHour(at, "Asia/Kathmandu"), 10);
  assert.equal(localHour(at, "Asia/Kolkata"), 10);
  const morning = actingTimeZones(at);
  assert.ok(morning.has("Asia/Kathmandu"));
  assert.ok(morning.has("Asia/Kolkata"));
  assert.equal(morning.has("America/New_York"), false);
  assert.equal(actingTimeZones(at - hourMillis).size, 0);
  // 23:00 UTC in December is 10:00 in Sydney (daylight time) only.
  const sydney = actingTimeZones(Date.UTC(2026, 11, 21, 23, 0, 0));
  assert.deepEqual([...sydney], ["Australia/Sydney"]);
  // Every catalog zone gets exactly one run a day.
  const runs = new Map<string, number>();
  for (let hour = 0; hour < 24; hour++) {
    for (const zone of actingTimeZones(Date.UTC(2026, 11, 22, hour))) {
      runs.set(zone, (runs.get(zone) ?? 0) + 1);
    }
  }
  assert.ok(runs.size >= 4);
  for (const count of runs.values()) assert.equal(count, 1);
});

test("a run outside a market's hour reads and changes nothing for it",
  async () => {
    const db = store([member("member-due", at - dayMillis),
      member("member-ny", at - dayMillis, {currency: "USD"})]);
    const before = JSON.stringify([...db.docs.entries()]);
    const quiet = await run(db, {scheduledAtMillis: at - hourMillis});
    assert.equal(quiet.scanned, 0);
    assert.equal(JSON.stringify([...db.docs.entries()]), before);
    // In Kathmandu's hour the Kathmandu member moves on and the New York
    // member waits for its own.
    const morning = await run(db);
    assert.equal(morning.acted, 1);
    assert.equal(membershipOf(db, "member-due").status, "past_due");
    assert.equal(membershipOf(db, "member-ny").status, "active");
  });

test("the lead reminder is enqueued once per lane, however often it runs",
  async () => {
    const end = at + 2 * dayMillis;
    const db = store([member("member-1", end)]);
    const first = await run(db);
    assert.equal(first.queued, 1);
    const sent = outbox(db);
    assert.deepEqual(sent.map((m) => m.intent.lane).sort(),
      ["email", "whatsapp"]);
    const id = hostMembershipId(organizerId, "member-1");
    for (const message of sent) {
      assert.deepEqual(message.intent.context, {mode: "live",
        messageType: "hostMembershipRenewalReminder",
        subjectId: `${id}:${end}:lead`, uid: "member-1"});
      assert.equal(message.intent.createdAt, end - 3 * dayMillis);
    }
    assert.equal(membershipOf(db, "member-1").prepaid?.remindedPeriodEndMillis,
      end);
    const again = await run(db, {nowMillis: at + rerunMillis});
    assert.equal(again.queued, 0);
    assert.equal(again.skipped, 1);
    assert.equal(outbox(db).length, 2);
  });

test("the due reminder follows the period end, once", async () => {
  const end = at + 2 * dayMillis;
  const db = store([member("member-1", end)]);
  await run(db);
  const dueAt = end + dayMillis;
  const due = await run(db, {nowMillis: dueAt});
  assert.equal(due.periodEnds, 1);
  assert.equal(due.queued, 1);
  const membership = membershipOf(db, "member-1");
  assert.equal(membership.status, "past_due");
  assert.equal(membership.pastDueSinceMillis, end);
  const id = hostMembershipId(organizerId, "member-1");
  assert.deepEqual(outbox(db).map((m) => m.intent.context.subjectId).sort(),
    [`${id}:${end}:due`, `${id}:${end}:due`, `${id}:${end}:lead`,
      `${id}:${end}:lead`]);
  const again = await run(db, {nowMillis: dueAt + rerunMillis});
  assert.equal(again.periodEnds, 0);
  assert.equal(again.queued, 0);
  assert.equal(outbox(db).length, 4);
});

test("no reminder for a pending cancel or pause, a pause, a host pause or " +
  "a paid next period", async () => {
  const end = at + 2 * dayMillis;
  const db = store([
    member("canceling", end, {status: "canceling", cancelAtPeriodEnd: true,
      prepaid: {lastPaymentId: "mp_TestPayment1", atPeriodEnd: "expire",
        remindedPeriodEndMillis: null}}),
    member("pausing", end, {prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "pause", remindedPeriodEndMillis: null}}),
    member("paused", at - dayMillis, {status: "paused",
      statusReason: "memberPaused",
      pause: {initiator: "member", pausedAtMillis: at - dayMillis}}),
    member("host-pausing", end, {prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "hostPause", remindedPeriodEndMillis: null}}),
    // Paid early: the period end moved a month on, out of the window.
    member("renewed", end + 30 * dayMillis),
  ]);
  const summary = await run(db);
  assert.equal(summary.queued + summary.held + summary.skipped, 0);
  assert.equal(outbox(db).length, 0);

  const paused = store([member("member-1", end)],
    {billingPause: {state: "paused", requestedAtMillis: at - dayMillis,
      requestedBy: "host-1", processedCount: 1, cursor: null}});
  assert.equal((await run(paused)).queued, 0);
  assert.equal(outbox(paused).length, 0);
  // Test-mode memberships are never reminded.
  assert.equal(renewalReminderDue(member("test-mode", end,
    {payment: {...khaltiPayment, mode: "test"}}),
  {hostPaused: false, nowMillis: at}), null);
});

test("with the reminder lanes off nothing is enqueued", async () => {
  const db = store([member("member-1", at + 2 * dayMillis),
    member("member-2", at - dayMillis)]);
  const summary = await run(db, {config: lanesOff});
  assert.equal(summary.held, 2);
  assert.equal(summary.queued, 0);
  assert.equal(outbox(db).length, 0);
  assert.equal(membershipOf(db, "member-1").prepaid?.remindedPeriodEndMillis,
    null);
  // The period end still applies: the renewal is due.
  assert.equal(membershipOf(db, "member-2").status, "past_due");
});

test("with expiry off a lapse is only counted", async () => {
  const end = at - 4 * dayMillis;
  const db = store([
    member("due", end, {status: "past_due", pastDueSinceMillis: end}),
    // The job missed the period end: it becomes due, then would lapse.
    member("missed", end),
  ]);
  const summary = await run(db, {expiry: false});
  assert.equal(summary.wouldExpire, 2);
  assert.equal(summary.expired, 0);
  assert.equal(membershipOf(db, "due").status, "past_due");
  assert.equal(membershipOf(db, "missed").status, "past_due");
  assert.deepEqual(counts(db), {plan: 2, program: 2});
  // Past the grace period no due reminder goes out either.
  assert.equal(outbox(db).length, 0);
});

test("with expiry on a member who did not renew expires after the grace " +
  "period, once", async () => {
  const end = at - 4 * dayMillis;
  const db = store([
    member("due", end, {status: "past_due", pastDueSinceMillis: end}),
    member("in-grace", at - dayMillis, {status: "past_due",
      pastDueSinceMillis: at - dayMillis}),
  ]);
  const summary = await run(db, {expiry: true});
  assert.equal(summary.expired, 1);
  const lapsed = membershipOf(db, "due");
  assert.equal(lapsed.status, "expired");
  assert.equal(lapsed.statusReason, "notRenewed");
  assert.equal(lapsed.tenure.stretchStartedAtMillis, null);
  assert.equal(membershipOf(db, "in-grace").status, "past_due");
  assert.deepEqual(counts(db), {plan: 1, program: 1});
  const again = await run(db, {expiry: true, nowMillis: at + rerunMillis});
  assert.equal(again.expired, 0);
  assert.deepEqual(counts(db), {plan: 1, program: 1});
});

test("no lapse while the host's billing pause is on", async () => {
  const end = at - 4 * dayMillis;
  const db = store([member("due", end, {status: "past_due",
    pastDueSinceMillis: end})], {billingPause: {state: "pausing",
    requestedAtMillis: at - dayMillis, requestedBy: "host-1",
    processedCount: 0, cursor: null}});
  const summary = await run(db, {expiry: true});
  assert.equal(summary.expired, 0);
  // The period end applies the host's pause instead.
  const paused = membershipOf(db, "due");
  assert.equal(paused.status, "paused");
  assert.equal(paused.statusReason, "hostPaused");
});

test("cancel and pause at the period end apply with expiry off, with no " +
  "grace", async () => {
  const end = at - hourMillis;
  const db = store([
    member("canceling", end, {status: "canceling", cancelAtPeriodEnd: true,
      prepaid: {lastPaymentId: "mp_TestPayment1", atPeriodEnd: "expire",
        remindedPeriodEndMillis: null}}),
    member("pausing", end, {prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "pause", remindedPeriodEndMillis: null}}),
    member("host-pausing", end, {prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "hostPause", remindedPeriodEndMillis: null}}),
    member("not-yet", at + hourMillis, {status: "canceling",
      cancelAtPeriodEnd: true, prepaid: {lastPaymentId: "mp_TestPayment1",
        atPeriodEnd: "expire", remindedPeriodEndMillis: null}}),
  ]);
  const summary = await run(db, {expiry: false});
  assert.equal(summary.periodEnds, 3);
  const canceled = membershipOf(db, "canceling");
  assert.equal(canceled.status, "expired");
  assert.equal(canceled.statusReason, "memberCanceled");
  assert.equal(canceled.cancelAtPeriodEnd, false);
  const paused = membershipOf(db, "pausing");
  assert.equal(paused.status, "paused");
  assert.equal(paused.statusReason, "memberPaused");
  assert.equal(paused.pause?.initiator, "member");
  assert.equal(paused.prepaid?.atPeriodEnd, "remind");
  const hostPaused = membershipOf(db, "host-pausing");
  assert.equal(hostPaused.status, "paused");
  assert.equal(hostPaused.statusReason, "hostPaused");
  assert.equal(membershipOf(db, "not-yet").status, "canceling");
  // Only the canceled member left; paused members still count.
  assert.deepEqual(counts(db), {plan: 3, program: 3});
  const again = await run(db, {nowMillis: at + rerunMillis});
  assert.equal(again.periodEnds, 0);
  assert.deepEqual(counts(db), {plan: 3, program: 3});
});

test("the scan pages past a full page", async () => {
  const members = Array.from({length: 7}, (_, index) =>
    member(`member-${index}`, at - dayMillis - index * hourMillis));
  // Records outside the window, or not prepaid, are read past or skipped.
  const subscription = member("subscription", at - dayMillis, {
    billing: "subscription", provider: "razorpay", currency: "INR",
    providerSubscriptionId: "sub_TestSubscription1",
    providerPlanId: "plan_TestMonthly1"});
  delete subscription.prepaid;
  delete subscription.payment;
  members.push(subscription);
  members.push(member("long-gone", at - 60 * dayMillis));
  const db = store(members);
  const summary = await run(db, {pageSize: 2});
  assert.equal(summary.scanned, 8);
  assert.equal(summary.acted, 7);
  assert.equal(summary.periodEnds, 7);
  for (let index = 0; index < 7; index++) {
    assert.equal(membershipOf(db, `member-${index}`).status, "past_due");
  }
  assert.equal(membershipOf(db, "subscription").status, "active");
  assert.equal(membershipOf(db, "long-gone").status, "active");
});
