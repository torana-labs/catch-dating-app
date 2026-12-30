import {membershipReadiness} from "./paymentMode";
import {setPrepaidSalesOpenForTests} from "./prepaidSales";
import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {
  HostMembershipDocument,
  HostMembershipPlanDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {FakeDocRef} from "../../../platform/testing/programFirestore";
import type {KhaltiLookup} from "../khalti/khaltiClient";
import {
  billablePaymentsByOrganizer,
  membershipBillable,
} from "../money/billSources";
import {computeBill} from "../money/billComputation";
import {testCommercialTerms} from "../commercialTerms/testFixture";
import {
  reconcileHostMembershipChargesOnce,
  settleMembershipCharge,
} from "./charges";
import {openIssues} from "../../../surfaces/admin/money/paymentIssues";
import {readHostSaleView, salePurposes} from
  "../../../surfaces/host/hostReadModels/saleViewStore";
import {guestPaymentReceiptInput} from
  "../../messaging/guestReceipts/guestPaymentInput";
import {stripeLedgerReference} from "../../forms/stripe/stripeLedgerWebhook";
import {
  GUEST_PAYMENT_PURPOSES,
  GUEST_PAYMENTS,
  MEMBERSHIP_GUEST_PAYMENT_PURPOSE,
} from "../guestPayments";
import {manageHostMembershipCheckoutHandler} from "./checkout";
import {hostMembershipId} from "./ids";
import {manageHostMembershipPlansHandler} from "./plans";
import {
  expireMembershipPayment,
  membershipPaymentId,
  newMembershipPayment,
  parseMembershipPayment,
  type MembershipPayment,
} from "./prepaidPayment";
import {
  nextRecoveryDueAtMillis,
  reconcilePrepaidMembershipPayments,
} from "./prepaidRecovery";
import {preparePrepaidRouting} from "./prepaidRouting";
import {prepaidPaymentExecutionFor} from "./prepaidRuntime";
import {
  addUtcCalendarMonths,
  prepaidPeriodFor,
  prepaidRenewalOpensAtMillis,
} from "./stateMachine";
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
const price = 150000;
const membershipId = hostMembershipId(organizerId, "member-1");

type Docs = Record<string, Record<string, unknown>>;
const asDocs = (value: unknown) => value as Record<string, unknown>;

/** An organizer collecting NPR through one ready Khalti account. */
function khaltiStore(input: {
  program?: Partial<HostMembershipProgramDocument>;
  plan?: Partial<HostMembershipPlanDocument>;
  membership?: HostMembershipDocument;
  extra?: Docs;
} = {}) {
  const at = Timestamp.fromMillis(now);
  const docs: Docs = {
    "paymentRoutingPolicies/app": {scope: "app", organizerId: null,
      revision: 1, formFee: null, eventAdmission: null,
      hostMembership: {route: "nepalDirect", mode: "test", currency: "NPR",
        merchantCountry: "NP"}, updatedAt: at},
    [`organizerPaymentConnections/${khaltiConnection}`]: {organizerId,
      provider: "khalti", connection: "apiKeys", mode: "test",
      status: "ready", accountId: null, publicToken: null,
      secretVersionResource:
        "projects/catch-test/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
      tokenExpiresAt: null, webhookId: null, webhookUrl: null,
      webhookVerifiedAt: null, connectedByUid: "host-1", revision: 1,
      refreshLeaseUntil: null, createdAt: at, updatedAt: at,
      disconnectedAt: null, lastErrorCode: null},
    [`hostMembershipPrograms/${organizerId}`]: asDocs(program({
      payment: khaltiPayment, memberCount: input.membership ? 1 : 0,
      ...input.program})),
    [`hostMembershipPlans/${planId}`]: asDocs(plan({
      prices: {monthly: {amountPaise: price, providerPriceIds: {},
        revision: 1}},
      activeMemberCount: input.membership ? 1 : 0, ...input.plan})),
    ...input.extra,
  };
  if (input.membership) {
    docs[`hostMemberships/${membershipId}`] = asDocs(input.membership);
  }
  return seedStore(docs);
}

/** A Khalti member whose paid month ends at `end`. */
function prepaidMember(end: number,
  overrides: Partial<HostMembershipDocument> = {}): HostMembershipDocument {
  const start = addUtcCalendarMonths(end, -1);
  return {schemaVersion: 1, organizerId, uid: "member-1", planId,
    planName: "Sunday Runners", interval: "monthly", status: "active",
    statusReason: null, priceInPaise: price, currency: "NPR",
    currentPeriodStartMillis: start, currentPeriodEndMillis: end,
    trialEndsAtMillis: null, cancelAtPeriodEnd: false, pause: null,
    pastDueSinceMillis: null, memberSinceMillis: start,
    tenure: {accumulatedMillis: 0, stretchStartedAtMillis: start},
    provider: "khalti", billing: "prepaid", providerSubscriptionId: null,
    providerPlanId: null, prepaid: {lastPaymentId: `mp_${"0".repeat(32)}`,
      atPeriodEnd: "remind", remindedPeriodEndMillis: null},
    payment: khaltiPayment, providerEventAtMillis: start,
    lastCheckoutId: "hmc_AbCdEfGhIjKlMnOpQrSt", revision: 1,
    createdAtMillis: start, updatedAtMillis: start, ...overrides};
}

/**
 * Callable deps whose prepaid payments run on the real runtime, with a
 * scripted Khalti and a clock the test moves.
 */
function khaltiDeps(db: ReturnType<typeof seedStore>) {
  let clock = now;
  let lookup: Partial<KhaltiLookup> = {status: "initiated"};
  let pidxCount = 0;
  const refunds: string[] = [];
  const khaltiClient = {
    initiate: async () => {
      const pidx = `KhaltiPidx${String(++pidxCount).padStart(10, "0")}`;
      return {pidx, paymentUrl: `https://test-pay.khalti.com/?pidx=${pidx}`,
        expiresAtMillis: clock + 60 * 60 * 1000};
    },
    lookup: async (_key: string, pidx: string): Promise<KhaltiLookup> => ({
      pidx, status: "initiated", totalAmountPaisa: price,
      transactionId: null, feePaisa: null, refunded: false, ...lookup}),
    refundInFull: async (_key: string, transactionId: string) => {
      refunds.push(transactionId);
      lookup = {...lookup, status: "refunded", refunded: true};
    },
  };
  const execution = (input: {db: FirebaseFirestore.Firestore;
    paymentId: string}) => prepaidPaymentExecutionFor(input, {
    khalti: {vault: () => ({access: async () =>
      ({secretKey: "test_secret_key_0123456789"})}) as never},
    khaltiClient, now: () => clock});
  const deps = testDeps(db, undefined, {nowMillis: () => clock,
    prepaidExecution: execution});
  return {deps, refunds, execution,
    at: (millis: number) => {
      clock = millis;
    },
    pay: (transactionId = "KhaltiTxn0001") => {
      lookup = {status: "completed", transactionId, feePaisa: 0};
    },
    setLookup: (next: Partial<KhaltiLookup>) => {
      lookup = next;
    }};
}

const prepare = (deps: ReturnType<typeof khaltiDeps>["deps"],
  uid = "member-1") => manageHostMembershipCheckoutHandler(callable(uid, {
  action: "prepare", organizerId, planId, interval: "monthly"}), deps);
const refresh = (deps: ReturnType<typeof khaltiDeps>["deps"],
  checkoutId: string, uid = "member-1") =>
  manageHostMembershipCheckoutHandler(
    callable(uid, {action: "refresh", checkoutId}), deps);

const paymentOf = (db: ReturnType<typeof seedStore>, checkoutId: string) => {
  const checkout = db.getDoc(`hostMembershipCheckouts/${checkoutId}`)!;
  const paymentId = checkout.paymentId as string;
  return {paymentId, payment: parseMembershipPayment(
    db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`), paymentId)};
};
const membershipIn = (db: ReturnType<typeof seedStore>) =>
  db.getDoc(`hostMemberships/${membershipId}`) as unknown as
    HostMembershipDocument;
const chargeCount = (db: ReturnType<typeof seedStore>) =>
  [...db.docs.keys()].filter((key) =>
    key.startsWith("hostMembershipCharges/")).length;

// These tests sell prepaid memberships; the gate's own test closes it.
setPrepaidSalesOpenForTests(true);

test("closed prepaid sales refuse new members and still take renewals",
  async () => {
    setPrepaidSalesOpenForTests(false);
    try {
      const joinDb = khaltiStore();
      const joinDeps = khaltiDeps(joinDb).deps;
      // The Host sees memberships as not offered, so it can't enable one.
      assert.equal((await membershipReadiness(joinDeps, organizerId)).reason,
        "notOffered");
      await assert.rejects(prepare(joinDeps), /not taking new members/);
      assert.equal(chargeCount(joinDb), 0);
      const end = now + 2 * dayMillis;
      const renewDb = khaltiStore({membership: prepaidMember(end)});
      const prepared = await prepare(khaltiDeps(renewDb).deps);
      assert.equal(paymentOf(renewDb, prepared.checkoutId).payment.kind,
        "renewal");
    } finally {
      setPrepaidSalesOpenForTests(true);
    }
  });

test("prepaid periods are UTC calendar months, clamped to month end", () => {
  const jan31 = Date.UTC(2027, 0, 31, 9, 30);
  assert.equal(addUtcCalendarMonths(jan31, 1), Date.UTC(2027, 1, 28, 9, 30));
  assert.equal(addUtcCalendarMonths(Date.UTC(2028, 0, 31), 1),
    Date.UTC(2028, 1, 29));
  assert.equal(addUtcCalendarMonths(Date.UTC(2027, 11, 15), 1),
    Date.UTC(2028, 0, 15));
  assert.equal(addUtcCalendarMonths(Date.UTC(2028, 1, 29), 12),
    Date.UTC(2029, 1, 28));
  const end = Date.UTC(2027, 2, 10);
  // Paid before the end plus grace: the new period follows the old one.
  assert.deepEqual(prepaidPeriodFor({renewsPeriodEndMillis: end,
    interval: "monthly", capturedAtMillis: end + 2 * dayMillis}),
  {startMillis: end, endMillis: Date.UTC(2027, 3, 10)});
  // Paid after it: the period starts at the payment.
  const late = end + 4 * dayMillis;
  assert.deepEqual(prepaidPeriodFor({renewsPeriodEndMillis: end,
    interval: "annual", capturedAtMillis: late}),
  {startMillis: late, endMillis: addUtcCalendarMonths(late, 12)});
  assert.equal(prepaidRenewalOpensAtMillis({currentPeriodEndMillis: end,
    interval: "monthly"}), end - 3 * dayMillis);
  assert.equal(prepaidRenewalOpensAtMillis({currentPeriodEndMillis: end,
    interval: "annual"}), end - 7 * dayMillis);
});

test("a Khalti join opens Khalti's page, then applies once with one charge",
  async () => {
    const db = khaltiStore();
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    assert.equal(prepared.state, "open");
    assert.match(prepared.authorizationUrl!,
      /^https:\/\/test-pay\.khalti\.com\/\?pidx=KhaltiPidx/);
    const {paymentId, payment} = paymentOf(db, prepared.checkoutId);
    assert.equal(paymentId, membershipPaymentId(membershipId, null,
      prepared.checkoutId));
    assert.equal(payment.purpose, MEMBERSHIP_GUEST_PAYMENT_PURPOSE);
    assert.equal(payment.mode, "test");
    assert.equal(payment.status, "checkoutReady");
    assert.equal(payment.kind, "join");
    assert.equal(payment.amountPaise, price);
    assert.equal(payment.currency, "NPR");
    // The same member asking again gets the open checkout back.
    assert.equal((await prepare(h.deps)).checkoutId, prepared.checkoutId);

    // A return with nothing paid changes nothing.
    assert.equal((await refresh(h.deps, prepared.checkoutId)).state, "open");
    h.at(now + 60_000);
    h.pay();
    const paid = await refresh(h.deps, prepared.checkoutId);
    assert.equal(paid.state, "authorized");
    assert.equal(paid.membershipStatus, "active");
    const membership = membershipIn(db);
    assert.equal(membership.billing, "prepaid");
    assert.equal(membership.currentPeriodStartMillis, now + 60_000);
    assert.equal(membership.currentPeriodEndMillis,
      addUtcCalendarMonths(now + 60_000, 1));
    assert.equal(membership.prepaid?.lastPaymentId, paymentId);
    const charge = db.getDoc(`hostMembershipCharges/${paymentId}`)!;
    assert.deepEqual([charge.feePaise, charge.moneyFlow, charge.amountPaise,
      charge.periodEndMillis, (charge.transfer as {state: string}).state],
    [0, "hostCollected", price, membership.currentPeriodEndMillis,
      "notRequired"]);
    const applied = paymentOf(db, prepared.checkoutId).payment;
    assert.equal(applied.status, "applied");
    assert.equal(applied.chargeId, paymentId);

    // Finalizing again is a no-op: one charge, one member.
    await (await h.execution({db: h.deps.db(), paymentId})).reconcile();
    assert.equal((await refresh(h.deps, prepared.checkoutId)).state,
      "authorized");
    assert.equal(chargeCount(db), 1);
    assert.equal(db.getDoc(`hostMembershipPlans/${planId}`)!
      .activeMemberCount, 1);
    assert.equal(membershipIn(db).revision, membership.revision);
    assert.deepEqual(h.refunds, []);
  });

test("a renewal opens near the period end and extends from the old end",
  async () => {
    const end = now + 10 * dayMillis;
    const db = khaltiStore({membership: prepaidMember(end)});
    const h = khaltiDeps(db);
    // Paid up: the window opens three days before the end.
    await assert.rejects(prepare(h.deps), /paid up/);
    h.at(end - 2 * dayMillis);
    const prepared = await prepare(h.deps);
    const {payment} = paymentOf(db, prepared.checkoutId);
    assert.deepEqual([payment.kind, payment.renewsPeriodEndMillis],
      ["renewal", end]);
    h.pay();
    assert.equal((await refresh(h.deps, prepared.checkoutId)).state,
      "authorized");
    const renewed = membershipIn(db);
    assert.equal(renewed.currentPeriodStartMillis, end);
    assert.equal(renewed.currentPeriodEndMillis, addUtcCalendarMonths(end, 1));
    // A renewal does not add a member.
    assert.equal(db.getDoc(`hostMembershipPlans/${planId}`)!
      .activeMemberCount, 1);
    // One period ahead at most: the next window is a month away.
    await assert.rejects(prepare(h.deps), /paid up/);
  });

test("a second payment for a period already paid is refunded by API",
  async () => {
    const end = now + 2 * dayMillis;
    const db = khaltiStore({membership: prepaidMember(end)});
    const h = khaltiDeps(db);
    const first = await prepare(h.deps);
    const firstPayment = paymentOf(db, first.checkoutId).payment;
    // A second attempt for the same period, as from another device.
    const checkoutId = "hmc_SecondAttempt0000001";
    const {paymentId, payment} = newMembershipPayment({organizerId,
      uid: "member-1", membershipId, checkoutId, plan: {name: "Sunday Runners"},
      planId, interval: "monthly", kind: "renewal",
      renewsPeriodEndMillis: end, routing: firstPayment.routing,
      nowMillis: now});
    db.setDoc(`hostMembershipCheckouts/${checkoutId}`, {
      ...db.getDoc(`hostMembershipCheckouts/${first.checkoutId}`)!,
      state: "creating", paymentId, authorizationUrl: null});
    db.setDoc(`${GUEST_PAYMENTS}/${paymentId}`, asDocs(payment));
    await (await h.execution({db: h.deps.db(), paymentId})).ensureOrder();

    h.pay("KhaltiTxnFirst");
    assert.equal((await refresh(h.deps, first.checkoutId)).state,
      "authorized");
    h.pay("KhaltiTxnSecond");
    const second = await refresh(h.deps, checkoutId);
    assert.equal(second.state, "failed");
    const refunded = paymentOf(db, checkoutId).payment;
    assert.equal(refunded.unappliedReason, "periodAlreadyPaid");
    assert.equal(refunded.status, "refunded");
    assert.equal(refunded.chargeId, null);
    assert.deepEqual(h.refunds, ["KhaltiTxnSecond"]);
    assert.equal(chargeCount(db), 1);
    assert.equal(membershipIn(db).currentPeriodEndMillis,
      addUtcCalendarMonths(end, 1));
  });

test("a join captured after the plan filled is refunded", async () => {
  const db = khaltiStore({plan: {memberCap: 1}});
  const h = khaltiDeps(db);
  const prepared = await prepare(h.deps);
  // The last place went to someone else before this payment landed.
  db.setDoc(`hostMembershipPlans/${planId}`, {
    ...db.getDoc(`hostMembershipPlans/${planId}`)!, activeMemberCount: 1});
  h.pay();
  await refresh(h.deps, prepared.checkoutId);
  const {payment} = paymentOf(db, prepared.checkoutId);
  assert.equal(payment.status, "refunded");
  assert.equal(payment.unappliedReason, "planFull");
  assert.equal(membershipIn(db), undefined);
  assert.equal(h.refunds.length, 1);
});

test("a renewal on a full plan applies and holds no place", async () => {
  const end = now + 2 * dayMillis;
  const db = khaltiStore({membership: prepaidMember(end),
    plan: {memberCap: 1}});
  const h = khaltiDeps(db);
  const prepared = await prepare(h.deps);
  const checkout = db.getDoc(`hostMembershipCheckouts/${prepared.checkoutId}`)!;
  assert.equal(checkout.prepaidKind, "renewal");
  h.pay();
  assert.equal((await refresh(h.deps, prepared.checkoutId)).state,
    "authorized");
  assert.equal(membershipIn(db).currentPeriodEndMillis,
    addUtcCalendarMonths(end, 1));
  assert.equal(db.getDoc(`hostMembershipPlans/${planId}`)!
    .activeMemberCount, 1);
});

test("a past-due member within grace renews a full plan", async () => {
  const end = now - dayMillis;
  const db = khaltiStore({plan: {memberCap: 1},
    membership: prepaidMember(end, {status: "past_due",
      pastDueSinceMillis: end})});
  const h = khaltiDeps(db);
  const prepared = await prepare(h.deps);
  h.pay();
  assert.equal((await refresh(h.deps, prepared.checkoutId)).state,
    "authorized");
  const renewed = membershipIn(db);
  assert.equal(renewed.status, "active");
  assert.equal(renewed.currentPeriodStartMillis, end);
});

test("an open renewal does not count against a new join", async () => {
  const end = now + 2 * dayMillis;
  const db = khaltiStore({membership: prepaidMember(end),
    plan: {memberCap: 2}});
  const h = khaltiDeps(db);
  const renewal = await prepare(h.deps);
  assert.equal(renewal.state, "open");
  // One member and one open renewal on a plan of two: one place is left.
  const join = await prepare(h.deps, "member-2");
  assert.equal(join.state, "open");
  // That join holds the last place.
  await assert.rejects(prepare(h.deps, "member-3"), /plan is full/);
});

test("a lapsed member rejoining a plan that filled is refunded",
  async () => {
    const end = now - 10 * dayMillis;
    const db = khaltiStore({plan: {memberCap: 1, activeMemberCount: 0},
      membership: prepaidMember(end, {status: "expired",
        statusReason: "notRenewed"})});
    db.setDoc(`hostMembershipPrograms/${organizerId}`, {
      ...db.getDoc(`hostMembershipPrograms/${organizerId}`)!,
      memberCount: 0});
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    const {payment: opened} = paymentOf(db, prepared.checkoutId);
    assert.deepEqual([opened.kind, opened.renewsPeriodEndMillis],
      ["join", end]);
    // Someone else takes the only place before the payment lands.
    db.setDoc(`hostMembershipPlans/${planId}`, {
      ...db.getDoc(`hostMembershipPlans/${planId}`)!, activeMemberCount: 1});
    h.pay();
    assert.equal((await refresh(h.deps, prepared.checkoutId)).state,
      "failed");
    const {payment} = paymentOf(db, prepared.checkoutId);
    assert.deepEqual([payment.status, payment.unappliedReason],
      ["refunded", "planFull"]);
    assert.equal(membershipIn(db).status, "expired");
    assert.equal(h.refunds.length, 1);
  });

test("a payment captured after its hold ended is refunded, not applied",
  async () => {
    const db = khaltiStore();
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    h.at(now + 20 * 60_000);
    h.pay();
    const late = await refresh(h.deps, prepared.checkoutId);
    assert.equal(late.state, "expired");
    const {payment} = paymentOf(db, prepared.checkoutId);
    assert.equal(payment.status, "refunded");
    assert.equal(payment.chargeId, null);
    assert.equal(membershipIn(db), undefined);
    assert.equal(h.refunds.length, 1);
  });

test("a payment captured after the program was disabled is refunded",
  async () => {
    const db = khaltiStore();
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    db.setDoc(`hostMembershipPrograms/${organizerId}`, {
      ...db.getDoc(`hostMembershipPrograms/${organizerId}`)!,
      state: "disabled"});
    h.pay();
    await refresh(h.deps, prepared.checkoutId);
    const {payment} = paymentOf(db, prepared.checkoutId);
    assert.deepEqual([payment.status, payment.unappliedReason],
      ["refunded", "programDisabled"]);
    assert.equal(chargeCount(db), 0);
  });

test("a refund made at Khalti after the period applied goes to review and " +
  "keeps the period", async () => {
  const db = khaltiStore();
  const h = khaltiDeps(db);
  const prepared = await prepare(h.deps);
  h.pay("KhaltiTxnKept");
  await refresh(h.deps, prepared.checkoutId);
  const end = membershipIn(db).currentPeriodEndMillis;
  h.setLookup({status: "refunded", refunded: true,
    transactionId: "KhaltiTxnKept"});
  const {paymentId} = paymentOf(db, prepared.checkoutId);
  await (await h.execution({db: h.deps.db(), paymentId})).reconcile();
  const {payment} = paymentOf(db, prepared.checkoutId);
  assert.equal(payment.status, "reviewRequired");
  assert.equal(payment.chargeId, paymentId);
  assert.equal(membershipIn(db).currentPeriodEndMillis, end);
  assert.equal(membershipIn(db).status, "active");
  assert.deepEqual(h.refunds, []);
});

test("an eSewa membership payment is refused until eSewa is built",
  async () => {
    const db = khaltiStore();
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    const {paymentId, payment} = paymentOf(db, prepared.checkoutId);
    db.setDoc(`${GUEST_PAYMENTS}/${paymentId}`, {...asDocs(payment),
      routing: {...payment.routing, provider: "esewa"}});
    await assert.rejects(h.execution({db: h.deps.db(), paymentId}),
      /not available for memberships yet/);
  });

test("prepaid plans offer no free trial", async () => {
  const db = khaltiStore();
  const deps = testDeps(db);
  const draft = {name: "Regulars", description: "",
    prices: {monthly: {amountPaise: 29900}}, memberCap: null, trialDays: 7,
    benefits: [{type: "eventDiscount", percentOff: 20}], perks: [],
    limits: {maxUpcomingMemberPricedBookings: null}, sortOrder: 0};
  await assert.rejects(manageHostMembershipPlansHandler(callable("host-1",
    {action: "save", organizerId, planId: null, plan: draft,
      expectedRevision: null}), deps), /Free trials/);
  const saved = await manageHostMembershipPlansHandler(callable("host-1",
    {action: "save", organizerId, planId: null,
      plan: {...draft, trialDays: 0}, expectedRevision: null}), deps);
  const created = saved.plans.find((one) => one.name === "Regulars")!;
  await manageHostMembershipPlansHandler(callable("host-1", {
    action: "publish", organizerId, planId: created.planId}), deps);
  // No provider price is made for a prepaid plan.
  assert.deepEqual((db.getDoc(`hostMembershipPlans/${created.planId}`)!
    .prices as {monthly: {providerPriceIds: unknown}}).monthly
    .providerPriceIds, {});
  // A trial stored before the program moved to prepaid cannot publish.
  db.setDoc(`hostMembershipPlans/${planId}`, {
    ...db.getDoc(`hostMembershipPlans/${planId}`)!, status: "draft",
    trialDays: 7});
  await assert.rejects(manageHostMembershipPlansHandler(callable("host-1", {
    action: "publish", organizerId, planId}), deps), /Free trials/);
});

test("recovery applies a payment the member never returned for, then " +
  "watches it for a provider refund", async () => {
  const db = khaltiStore();
  const h = khaltiDeps(db);
  const prepared = await prepare(h.deps);
  const {paymentId} = paymentOf(db, prepared.checkoutId);
  h.pay();
  // Not due yet: nothing happens.
  assert.deepEqual(await reconcilePrepaidMembershipPayments({db: h.deps.db(),
    nowMillis: now + 60_000}, {execution: h.execution,
    expire: expireMembershipPayment,
    clock: () => now}), {processed: 0, failed: 0, deferred: 0});
  h.at(now + 3 * 60_000);
  const summary = await reconcilePrepaidMembershipPayments({
    db: h.deps.db(), nowMillis: now + 3 * 60_000}, {execution: h.execution,
    expire: expireMembershipPayment,
    clock: () => now});
  assert.deepEqual(summary, {processed: 1, failed: 0, deferred: 0});
  const {payment} = paymentOf(db, prepared.checkoutId);
  assert.equal(payment.status, "applied");
  assert.equal(payment.recoveryDueAtMillis, now + 3 * 60_000 + dayMillis);
  assert.equal(membershipIn(db).prepaid?.lastPaymentId, paymentId);
});

test("recovery stops watching payments nothing can change", async () => {
  const {payment} = newMembershipPayment({organizerId, uid: "member-1",
    membershipId, checkoutId: "hmc_AbCdEfGhIjKlMnOpQrSt",
    plan: {name: "Sunday Runners"}, planId, interval: "monthly",
    kind: "join", renewsPeriodEndMillis: null,
    routing: await sampleRouting(), nowMillis: now});
  const at = (patch: Partial<MembershipPayment>, millis: number) =>
    nextRecoveryDueAtMillis({...payment, ...patch}, millis);
  assert.equal(at({}, now), now + 5 * 60_000);
  assert.equal(at({status: "refunded"}, now), null);
  assert.equal(at({status: "reviewRequired"}, now), null);
  assert.equal(at({status: "expired"}, now + 60_000), now + 6 * 60_000);
  assert.equal(at({status: "expired"}, now + dayMillis), null);
  const captured = Timestamp.fromMillis(now);
  assert.equal(at({status: "applied", capturedAt: captured}, now + dayMillis),
    now + 2 * dayMillis);
  assert.equal(at({status: "applied", capturedAt: captured},
    now + 45 * dayMillis), null);
});

/** A saved Nepal route, as a prepaid checkout stores it. */
function sampleRouting(): Promise<MembershipPayment["routing"]> {
  return preparePrepaidRouting({
    db: khaltiStore() as unknown as FirebaseFirestore.Firestore,
    organizerId, binding: khaltiPayment, amountMinor: price,
    currency: "NPR", nowMillis: now});
}

/**
 * An applied membership payment beside an offer payment, so only the
 * membership purpose keeps it out of each reader.
 */
async function ledgerSeed() {
  const checkoutId = "hmc_AbCdEfGhIjKlMnOpQrSt";
  const {paymentId, payment} = newMembershipPayment({organizerId,
    uid: "member-1", membershipId, checkoutId, plan: {name: "Sunday Runners"},
    planId, interval: "monthly", kind: "join", renewsPeriodEndMillis: null,
    routing: await sampleRouting(), nowMillis: now});
  const captured = Timestamp.fromMillis(now + 60_000);
  const applied = {...payment, status: "applied", capturedAt: captured,
    providerPaymentId: "KhaltiTxn0001", chargeId: paymentId,
    appliedPeriod: {startMillis: now, endMillis: now + 30 * dayMillis},
    appliedAt: captured, updatedAt: captured};
  const offerId = "ep_control";
  const offer = {purpose: "offer", organizerId, eventId: "event-sunrise-5k",
    contactId: "contact-asha", recipientUid: "guest-asha",
    amountPaise: 80_000, currency: "INR", refundedAmountPaise: 0,
    status: "captured", admissionReceiptId: null,
    providerPaymentId: "pay_control", lastErrorCode: null,
    capturedAt: captured, updatedAt: captured};
  return {paymentId, offerId, applied, seed: {
    [`${GUEST_PAYMENTS}/${paymentId}`]: applied as Record<string, unknown>,
    [`${GUEST_PAYMENTS}/${offerId}`]: offer,
  }};
}

test("the ledger keeps membership payments out of checkout projections",
  async () => {
    const {paymentId, offerId, applied, seed} = await ledgerSeed();
    assert.ok(parseMembershipPayment(applied, paymentId));
    assert.equal((GUEST_PAYMENT_PURPOSES as readonly string[])
      .includes(MEMBERSHIP_GUEST_PAYMENT_PURPOSE), false);
    assert.equal(salePurposes.has(MEMBERSHIP_GUEST_PAYMENT_PURPOSE), false);
    const db = khaltiStore({extra: seed});
    const fdb = db as unknown as FirebaseFirestore.Firestore;

    // Bills: the charge is the only billing source for memberships.
    const bills = await billablePaymentsByOrganizer(fdb,
      now - dayMillis, now + dayMillis);
    assert.deepEqual((bills.get(organizerId) ?? [])
      .map((line) => line.amountMinor), [80_000]);

    // Sales.
    const view = (id: string) => db.runTransaction((tx) =>
      readHostSaleView(fdb, tx as unknown as FirebaseFirestore.Transaction,
        id));
    assert.equal(await view(paymentId), null);
    assert.equal((await view(offerId))?.purpose, "offer");

    // Payment issues read checkout purposes only.
    const withGetAll = Object.assign(db, {getAll: (...refs: FakeDocRef[]) =>
      Promise.all(refs.map(async (ref) => {
        const snapshot = await ref.get();
        return Object.assign(snapshot,
          {get: (field: string) => snapshot.data()?.[field]});
      }))});
    const issues = await openIssues(withGetAll as unknown as
      FirebaseFirestore.Firestore, now + 2 * dayMillis);
    assert.equal(issues.some((issue) => issue.issueId.includes(paymentId)),
      false);

    // The Stripe ledger webhook never routes a membership receipt.
    assert.equal(stripeLedgerReference({id: "cs_test_1",
      client_reference_id: paymentId}), null);
  });

test("a live membership payment gets a receipt; a test one does not",
  async () => {
    const {paymentId, applied} = await ledgerSeed();
    assert.equal(guestPaymentReceiptInput(paymentId, applied), null);
    const live = {...applied, mode: "live", routing: {...applied.routing,
      selection: {...applied.routing.selection, mode: "live"}}};
    const input = guestPaymentReceiptInput(paymentId, live);
    assert.equal(input?.purpose, "membership");
    assert.equal(input?.paid, true);
    assert.equal(input?.amountMinor, price);
    assert.equal(input?.recipientUid, "member-1");
    assert.equal(input?.itemName, "Sunday Runners");
    assert.equal(input?.organizerId, organizerId);
  });

test("a prepaid charge bills zero commission and is never transferred",
  async () => {
    const db = khaltiStore();
    const h = khaltiDeps(db);
    const prepared = await prepare(h.deps);
    h.pay();
    await refresh(h.deps, prepared.checkoutId);
    const {paymentId} = paymentOf(db, prepared.checkoutId);
    const charge = db.getDoc(`hostMembershipCharges/${paymentId}`)!;
    assert.deepEqual([charge.currency, charge.moneyFlow,
      (charge.transfer as {state: string}).state],
    ["NPR", "hostCollected", "notRequired"]);
    const fdb = db as unknown as FirebaseFirestore.Firestore;
    const bill = (payments: Parameters<typeof computeBill>[0]["payments"]) =>
      computeBill({payments, terms: testCommercialTerms(),
        trialEndsAtMillis: null, gstRegistered: false,
        gstRateBasisPoints: 0});

    // Nepali organizers' NPR collections are fee-waived (#2719): the bill
    // builder leaves the charge out by that rule, so the bill is zero.
    assert.equal(membershipBillable(charge), null);
    const lines = (await billablePaymentsByOrganizer(fdb, now - dayMillis,
      now + 2 * dayMillis)).get(organizerId) ?? [];
    assert.deepEqual(lines, []);
    const figures = bill(lines);
    assert.equal(figures.commission.amountMinor, 0);
    assert.equal(figures.totalMinor, 0);

    // The waiver is the only reason: the same charge in a billed currency
    // is read as a hostCollected membership line, not dropped as unknown.
    const billed = membershipBillable({...charge, currency: "INR"});
    assert.deepEqual([billed?.organizerId, billed?.payment.purpose,
      billed?.payment.moneyFlow, billed?.payment.amountMinor],
    [organizerId, "hostMembership", "hostCollected", price]);
    assert.equal(bill([billed!.payment]).commission.amountMinor,
      Math.floor(price * 500 / 10_000));

    // The transfer reconciler never selects it or calls a provider, run
    // after run, and settling it directly is a no-op.
    const touches: string[] = [];
    const runtime = testDeps(db, undefined, {nowMillis: () => now,
      platformProvider: async () => {
        touches.push("platformProvider");
        throw new Error("No transfer applies to a prepaid charge.");
      }});
    assert.equal(await reconcileHostMembershipChargesOnce(runtime), 0);
    assert.equal(await reconcileHostMembershipChargesOnce(runtime), 0);
    assert.equal(await settleMembershipCharge({db: fdb,
      provider: {} as never, runtime, chargeId: paymentId,
      nowMillis: now}), null);
    assert.deepEqual(touches, []);
    assert.deepEqual(db.getDoc(`hostMembershipCharges/${paymentId}`),
      charge);
  });
