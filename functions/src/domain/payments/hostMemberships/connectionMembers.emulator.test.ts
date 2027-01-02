import assert from "node:assert/strict";
import test, {after, before, beforeEach} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {HostMembershipDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {getEmulatorFirestore} from
  "../../../platform/testing/emulatorFirestore";
import type {FcmParams} from "../../../platform/push/notifications";
import {manageOrganizerFormPaymentConnectionHandler} from
  "../../forms/formPayments/formPaymentHandlers";
import {OrganizerRazorpayConnectionService, type OrganizerRazorpayConnectionDeps}
  from "../formPayments/organizerRazorpayConnection";
import {HostMembershipProviderError, type ProviderSubscriptionSnapshot} from
  "./billingProvider";
import {countChargedMembers, endConnectionMemberships} from
  "./connectionMembers";
import {membershipIsEntitled} from "./entitlement";
import {hostMembershipId} from "./ids";
import {applyPrepaidIntent, applySubscriptionSnapshot} from
  "./membershipStore";
import {catchProject, connectionId, dayMillis, hostCollectedPayment, now,
  organizerId, plan, planId, readyConnection, seedStore, subscription,
  testDeps} from "./testFixture";
import {renewalReminderDue} from "./renewals";
import type {HostMembershipRuntime} from "./runtime";

// A host disconnects Razorpay with members on it, through the deployed
// handler on a real Firestore. Only Razorpay, pushes and the clock are
// stood in for.

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = "demo-catch-connection-members";
const of = {organizerId, connectionId};
const periodEnd = now + 30 * dayMillis;
let app: App;
let db: FirebaseFirestore.Firestore;

before(() => {
  if (!emulator) return;
  app = initializeApp({projectId}, `connection-members-${Date.now()}`);
  db = getEmulatorFirestore(app);
});
after(async () => {
  if (app) await deleteApp(app);
});

const subId = (uid: string) => `sub_${uid.replace("-", "")}`;
const checkoutIdOf = (uid: string) =>
  `hmc_${uid.replace("-", "").padEnd(20, "0")}`;
const razorpayStatus = {active: "active", trialing: "authenticated",
  past_due: "pending", paused: "paused"} as const;

/** Razorpay with one subscription per member, as its documentation has it:
 * only a running period can be ended later. */
class Razorpay {
  subscriptions = new Map<string, ProviderSubscriptionSnapshot>();
  scheduled = new Set<string>();
  calls: string[] = [];
  refuses = new Set<string>();
  losesAnswer = new Set<string>();

  private answer(id: string) {
    if (this.losesAnswer.delete(id)) {
      throw new HostMembershipProviderError("Lost", "outcomeUnknown");
    }
    return this.subscriptions.get(id)!;
  }
  private check(id: string, call: string) {
    this.calls.push(`${call} ${id}`);
    if (this.refuses.has(id) ||
        this.subscriptions.get(id)!.status === "cancelled") {
      throw new HostMembershipProviderError("Refused", "rejected", 400);
    }
  }
  async cancelAtPeriodEnd(id: string) {
    this.check(id, "end");
    if (this.subscriptions.get(id)!.status !== "active") {
      throw new HostMembershipProviderError("No billing cycle", "rejected",
        400);
    }
    this.scheduled.add(id);
    return this.answer(id);
  }
  async cancelImmediately(id: string) {
    this.check(id, "now");
    this.subscriptions.set(id, {...this.subscriptions.get(id)!,
      status: "cancelled"});
    return this.answer(id);
  }
  async fetchSubscription(id: string) {
    return this.subscriptions.get(id)!;
  }
}
let razorpay: Razorpay;

async function join(uid: string,
  overrides: Partial<HostMembershipDocument> = {}) {
  const checkoutId = checkoutIdOf(uid);
  const status = overrides.status ?? "active";
  const running = status === "active" || status === "canceling";
  const snapshot = subscription({id: subId(uid),
    status: razorpayStatus[status as keyof typeof razorpayStatus] ??
      "active",
    ...(running ? {} : {currentStartMillis: null, currentEndMillis: null}),
    notes: {catchProject, catchCheckoutId: checkoutId, organizerId, planId,
      uid}});
  razorpay.subscriptions.set(snapshot.id, snapshot);
  const membership: HostMembershipDocument = {schemaVersion: 1, organizerId,
    uid, planId, planName: "Sunday Runners", interval: "monthly", status,
    statusReason: null, priceInPaise: 49900, currency: "INR",
    currentPeriodStartMillis: now,
    currentPeriodEndMillis: running ? periodEnd : null,
    trialEndsAtMillis: null, cancelAtPeriodEnd: status === "canceling",
    pause: status === "paused" ?
      {initiator: "member", pausedAtMillis: now} : null,
    pastDueSinceMillis: status === "past_due" ? now : null,
    memberSinceMillis: now, tenure: {accumulatedMillis: 0,
      stretchStartedAtMillis: status === "paused" ? null : now},
    provider: "razorpay", billing: "subscription",
    providerSubscriptionId: snapshot.id, providerPlanId: "plan_TestMonthly1",
    payment: {...hostCollectedPayment}, providerEventAtMillis: now,
    lastCheckoutId: checkoutId, revision: 1, createdAtMillis: now,
    updatedAtMillis: now, ...overrides};
  const batch = db.batch();
  batch.set(db.doc(`hostMemberships/${hostMembershipId(organizerId, uid)}`),
    membership);
  batch.set(db.doc(`hostMembershipCheckouts/${checkoutId}`), {
    schemaVersion: 1, organizerId, planId, uid, interval: "monthly",
    priceInPaise: 49900, state: "authorized", provider: "razorpay",
    providerSubscriptionId: snapshot.id, payment: {...hostCollectedPayment},
    authorizationUrl: null, expiresAtMillis: now, createdAtMillis: now,
    updatedAtMillis: now});
  batch.set(db.doc(`users/${uid}`), {name: uid});
  batch.set(db.doc(`users/${uid}/pushInstallations/phone`), {
    token: `push-${uid}`, appRole: "consumer", updatedAt: new Date(now)});
  await batch.commit();
}

beforeEach(async () => {
  if (!emulator) return;
  await fetch(`http://${emulator}/emulator/v1/projects/${projectId}` +
    "/databases/(default)/documents", {method: "DELETE"});
  razorpay = new Razorpay();
  const batch = db.batch();
  const store = seedStore({...readyConnection(),
    [`organizers/${organizerId}`]: {name: "Driftwood Bay Runners",
      ownerUserId: "host-1"},
    [`hostMembershipPlans/${planId}`]:
      plan({activeMemberCount: 6}) as unknown as Record<string, unknown>});
  for (const [path, value] of store.docs) batch.set(db.doc(path), value);
  await batch.commit();
});

const membershipOf = async (uid: string) => (await db.doc(
  `hostMemberships/${hostMembershipId(organizerId, uid)}`).get()).data() as
  HostMembershipDocument;
const connection = async () => (await db.doc(
  `organizerPaymentConnections/${connectionId}`).get()).data()!;
const newsFor = async (uid: string) => (await db
  .collection(`notifications/${uid}/items`).get()).docs
  .map((doc) => doc.data().body as string);

function host(overrides: Partial<HostMembershipRuntime> = {}) {
  const pushes: FcmParams[] = [];
  const runtime = {...testDeps(seedStore()), db: () => db,
    merchantProvider: async () => razorpay,
    ...overrides} as unknown as HostMembershipRuntime;
  const connections = new OrganizerRazorpayConnectionService({db,
    mode: "test", webhookBaseUrl: "https://example.test/form",
    requireManager: async () => undefined} as unknown as
    OrganizerRazorpayConnectionDeps);
  const unused = async (): Promise<never> => {
    throw new Error("Unexpected call");
  };
  return {pushes, call: (data: Record<string, unknown>, uid = "host-1") =>
    manageOrganizerFormPaymentConnectionHandler({
      auth: {uid}, data: {organizerId, connectionId, ...data},
    } as unknown as CallableRequest<unknown>, {
      db: () => db, configured: () => true, collectionSetup: async () => null,
      prepareRouting: unused, executionFor: unused,
      rateLimit: async () => undefined,
      requireManager: async ({actorUid, need}) => {
        if (actorUid !== "host-1") throw new Error(`Needs ${need}`);
      },
      runtime: async () => ({connections}) as never,
      countChargedMembers,
      endMemberships: (input) => endConnectionMemberships(input, runtime,
        async (push) => pushes.push(push))})};
}
const end = {action: "disconnect", memberships: "end"};

const emulated = (name: string, run: () => Promise<void>) =>
  test(name, {skip: !emulator}, run);

emulated("the host sees how many members keep being charged", async () => {
  await join("member-1");
  await join("member-2", {status: "trialing"});
  await join("member-3", {status: "past_due"});
  await join("member-4", {status: "paused"});
  await join("member-5", {status: "canceling"});
  await join("member-6", {payment: {...hostCollectedPayment,
    bindingId: "rpc_" + "d".repeat(32)}});
  const listed = await host().call({action: "list", connectionId: null});
  assert.equal(listed.connections[0].chargedMemberCount, 4);
});

emulated("members who paused themselves can be ended on their own",
  async () => {
    await join("member-1", {status: "paused"});
    const h = host();
    const listed = await h.call({action: "list", connectionId: null});
    assert.equal(listed.connections[0].chargedMemberCount, 1);
    const answer = await h.call(end);
    assert.equal(answer.connections[0].chargedMemberCount, 0);
    assert.equal(answer.connections[0].status, "disconnected");
    assert.equal((await membershipOf("member-1")).status, "expired");
  });

emulated("an older app only disconnects, and members stay", async () => {
  await join("member-1");
  const answer = await host().call({action: "disconnect"});
  assert.equal(answer.connections[0].status, "disconnected");
  // The count is still there, so the host can end them afterwards.
  assert.equal(answer.connections[0].chargedMemberCount, 1);
  assert.equal(answer.membershipsNotEnded, undefined);
  assert.deepEqual(razorpay.calls, []);
  assert.equal((await membershipOf("member-1")).status, "active");

  const later = await host().call(end);
  assert.equal(later.connections[0].chargedMemberCount, 0);
  assert.equal((await membershipOf("member-1")).status, "canceling");
});

emulated("ending keeps what a member paid for and tells them once",
  async () => {
    await join("member-1");
    await join("member-2", {status: "trialing"});
    await join("member-3", {status: "past_due"});
    await join("member-4", {status: "paused"});
    await join("member-5", {status: "canceling"});
    const h = host();
    const answer = await h.call(end);
    assert.equal(answer.membershipsNotEnded, undefined);
    assert.equal(answer.connections[0].status, "disconnected");
    assert.equal(answer.connections[0].chargedMemberCount, 0);
    assert.deepEqual([...razorpay.calls].sort(), ["end sub_member1",
      "now sub_member2", "now sub_member3", "now sub_member4"]);

    const paid = await membershipOf("member-1");
    assert.equal(paid.status, "canceling");
    assert.equal(paid.cancelAtPeriodEnd, true);
    assert.equal(paid.currentPeriodEndMillis, periodEnd);
    for (const uid of ["member-2", "member-3", "member-4"]) {
      assert.equal((await membershipOf(uid)).status, "expired");
      assert.deepEqual(await newsFor(uid), ["Your Sunday Runners " +
        "membership with Driftwood Bay Runners has ended. You won’t be " +
        "charged again."]);
    }
    assert.deepEqual(await newsFor("member-1"), ["Your Sunday Runners " +
      "membership with Driftwood Bay Runners ends on 27 November 2025. " +
      "You won’t be charged again."]);
    assert.deepEqual(await newsFor("member-5"), []);
    assert.equal(h.pushes.length, 4);

    // The same tap again, after its answer got lost.
    assert.equal((await h.call(end)).membershipsNotEnded, undefined);
    assert.equal(razorpay.calls.length, 4);
    assert.equal(h.pushes.length, 4);
  });

emulated("a member the host paused keeps the days they paid for", async () => {
  const paused = {status: "paused" as const, statusReason: "hostPaused" as const,
    pause: {initiator: "host" as const, pausedAtMillis: now}};
  await join("member-1", {...paused, currentPeriodEndMillis: periodEnd});
  await join("member-2", {...paused, currentPeriodEndMillis: now - dayMillis});
  const h = host();
  assert.equal((await h.call(end)).membershipsNotEnded, undefined);

  const paid = await membershipOf("member-1");
  assert.equal(paid.status, "canceling");
  assert.equal(paid.currentPeriodEndMillis, periodEnd);
  assert.equal(membershipIsEntitled(paid, periodEnd - 1), true);
  assert.deepEqual(await newsFor("member-1"), ["Your Sunday Runners " +
    "membership with Driftwood Bay Runners ends on 27 November 2025. " +
    "You won’t be charged again."]);
  assert.equal((await membershipOf("member-2")).status, "expired");

  // Razorpay reports the cancellation again, and the host taps twice.
  await applySubscriptionSnapshot({db,
    snapshot: razorpay.subscriptions.get("sub_member1")!,
    observedAtMillis: now + 1000, nowMillis: now + 1000, catchProject});
  await h.call(end);
  assert.deepEqual(await membershipOf("member-1"), paid);
  assert.equal(h.pushes.length, 2);

  // Nobody is asked to renew what can't be renewed any more.
  for (const day of [-7, -3, -1, 0, 1]) {
    assert.equal(renewalReminderDue(paid, {hostPaused: false,
      nowMillis: periodEnd + day * dayMillis}), null);
  }

  // The daily renewal job ends it on its last day, without a grace period.
  const membershipId = hostMembershipId(organizerId, "member-1");
  await applyPrepaidIntent({db, membershipId, intent: "periodEnded",
    nowMillis: periodEnd - 1});
  assert.equal((await membershipOf("member-1")).status, "canceling");
  await applyPrepaidIntent({db, membershipId, intent: "periodEnded",
    nowMillis: periodEnd});
  const ended = await membershipOf("member-1");
  assert.equal(ended.status, "expired");
  assert.equal(membershipIsEntitled(ended, periodEnd), false);
  assert.equal(renewalReminderDue(ended, {hostPaused: false,
    nowMillis: periodEnd}), null);
});

emulated("open payment pages close, and one that can't doesn't hold the " +
  "host up", async () => {
  await join("member-1");
  for (const uid of ["visitor-1", "visitor-2"]) {
    await join(uid);
    await db.doc(`hostMemberships/${hostMembershipId(organizerId, uid)}`)
      .delete();
    await db.doc(`hostMembershipCheckouts/${checkoutIdOf(uid)}`)
      .update({state: "open"});
    razorpay.subscriptions.set(subId(uid),
      {...razorpay.subscriptions.get(subId(uid))!, status: "created"});
  }
  razorpay.refuses.add("sub_visitor2");
  const answer = await host().call(end);
  assert.equal(answer.membershipsNotEnded, undefined);
  assert.equal((await connection()).status, "disconnected");
  const state = async (uid: string) => (await db.doc(
    `hostMembershipCheckouts/${checkoutIdOf(uid)}`).get()).data()!.state;
  assert.equal(await state("visitor-1"), "failed");
  assert.equal(await state("visitor-2"), "open");
});

emulated("if some can't be ended, Razorpay stays connected and a second " +
  "try finishes", async () => {
  await join("member-1");
  await join("member-2");
  razorpay.refuses.add("sub_member2");
  const h = host();
  const first = await h.call(end);
  assert.equal(first.membershipsNotEnded, 1);
  assert.equal(first.connections[0].status, "ready");
  assert.equal(first.connections[0].chargedMemberCount, 1);
  assert.equal((await connection()).status, "ready");
  assert.deepEqual(await newsFor("member-2"), []);

  razorpay.refuses.clear();
  const second = await h.call(end);
  assert.equal(second.membershipsNotEnded, undefined);
  assert.equal((await connection()).status, "disconnected");
  assert.equal(razorpay.calls.filter((call) =>
    call.endsWith("sub_member1")).length, 1);
});

emulated("a lost answer from Razorpay is found again", async () => {
  await join("member-1");
  await join("member-2", {status: "past_due"});
  razorpay.losesAnswer.add("sub_member1").add("sub_member2");
  const h = host();
  // Razorpay says the second has ended; the first looks as it did before.
  assert.equal((await h.call(end)).membershipsNotEnded, 1);
  assert.equal((await membershipOf("member-2")).status, "expired");
  assert.equal((await h.call(end)).membershipsNotEnded, undefined);
  assert.equal(h.pushes.length, 2);
});

emulated("when Razorpay no longer lets us in, nothing changes", async () => {
  await join("member-1");
  const answer = await host({merchantProvider: async () => {
    throw new Error("Access was withdrawn");
  }}).call(end);
  assert.equal(answer.membershipsNotEnded, 1);
  assert.equal((await connection()).status, "ready");
  assert.equal((await membershipOf("member-1")).status, "active");
});

emulated("someone who joins meanwhile keeps Razorpay connected", async () => {
  await join("member-1");
  const cancel = razorpay.cancelAtPeriodEnd.bind(razorpay);
  const h = host();
  razorpay.cancelAtPeriodEnd = async (id) => {
    await join("member-0");
    razorpay.cancelAtPeriodEnd = cancel;
    return cancel(id);
  };
  const answer = await h.call(end);
  assert.equal(answer.membershipsNotEnded, 1);
  assert.equal((await connection()).status, "ready");
});

emulated("only the owner ends memberships, and only their own", async () => {
  await join("member-1");
  await assert.rejects(host().call(end, "someone"), /Needs owner/u);
  await db.doc(`organizerPaymentConnections/${connectionId}`)
    .update({organizerId: "organizer-2"});
  await assert.rejects(host().call(end), /not found/u);
  assert.deepEqual(razorpay.calls, []);
  assert.equal((await membershipOf("member-1")).status, "active");
  assert.equal(await countChargedMembers(db, of), 1);
});
