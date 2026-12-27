import assert from "node:assert/strict";
import test from "node:test";
import type {HostMembershipPlanDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateHostMembershipPlanDocument} from
  "../../../platform/generated/validators/hostMembershipPlanDocument";
import {manageHostMembershipPlansHandler} from "./plans";
import {manageHostMembershipProgramHandler} from "./program";
import {planTermsFor, syncPlanTerms} from "./planTerms";
import {
  callable,
  hostCollectedPayment,
  legacyPlatformPayment,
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

const khaltiTerms = {currency: "NPR", billing: "prepaid", provider: "khalti"};
const razorpayTerms = {currency: "INR", billing: "subscription",
  provider: "razorpay"};

const secondPlanId = "hmp_SecondPlanAbCdEfGhIj";
const draftPlanId = "hmp_DraftPlanAbCdEfGhIjK";
const archivedPlanId = "hmp_ArchivedPlanAbCdEfG";
const otherPlanId = "hmp_OtherHostPlanAbCdEf";

const asDoc = (value: HostMembershipPlanDocument) =>
  value as unknown as Record<string, unknown>;

function storedPlan(db: ReturnType<typeof seedStore>, id: string):
  HostMembershipPlanDocument {
  const stored = db.getDoc(`hostMembershipPlans/${id}`);
  assert.ok(validateHostMembershipPlanDocument(stored), id);
  return stored;
}

const draft = {name: "Regulars", description: "",
  prices: {monthly: {amountPaise: 29900}}, memberCap: null, trialDays: 0,
  benefits: [{type: "eventDiscount", percentOff: 20}], perks: [],
  limits: {maxUpcomingMemberPricedBookings: null}, sortOrder: 1};

test("terms come from the program's payment binding", () => {
  // A Nepal prepaid program names its own wallet, not "the payment page".
  assert.deepEqual(planTermsFor(program({payment: khaltiPayment})),
    khaltiTerms);
  // A Razorpay subscription on the organizer's own account.
  assert.deepEqual(planTermsFor(program({payment: {...hostCollectedPayment,
    webhookId: "wh_membership"}})), razorpayTerms);
  // platformSplit, recorded or from before money flows were recorded, still
  // charges through Razorpay in its market's currency.
  assert.deepEqual(planTermsFor(program({payment: {...legacyPlatformPayment,
    moneyFlow: "platformSplit"}})), razorpayTerms);
  assert.deepEqual(planTermsFor(program({payment: legacyPlatformPayment})),
    razorpayTerms);
  // A provider serving several markets cannot name one currency.
  assert.equal(planTermsFor(program({payment: {...hostCollectedPayment,
    provider: "stripe"}})), null);
});

test("saving a published plan writes terms; a draft gets them on publish",
  async () => {
    const db = seedStore();
    const deps = testDeps(db);
    const existing = storedPlan(db, planId);
    assert.equal(existing.terms, undefined);

    await manageHostMembershipPlansHandler(callable("host-1", {
      action: "save", organizerId, planId, expectedRevision:
        existing.revision, plan: {...draft, sortOrder: 0}}), deps);
    assert.deepEqual(storedPlan(db, planId).terms, razorpayTerms);

    // Drafts carry no terms: guests cannot read them, a host may draft
    // before any program is bound, and publishing writes current terms.
    const saved = await manageHostMembershipPlansHandler(callable("host-1", {
      action: "save", organizerId, planId: null, expectedRevision: null,
      plan: draft}), deps);
    const created = saved.plans.find((entry) => entry.status === "draft")!;
    assert.equal(storedPlan(db, created.planId).terms, undefined);
    await manageHostMembershipPlansHandler(callable("host-1", {
      action: "publish", organizerId, planId: created.planId}), deps);
    const published = storedPlan(db, created.planId);
    assert.equal(published.status, "published");
    assert.deepEqual(published.terms, razorpayTerms);
    // The managers' callable response is unchanged.
    assert.equal("terms" in saved.plans[0], false);
  });

test("publishing again refreshes stale terms without a new revision",
  async () => {
    const db = seedStore({[`hostMembershipPlans/${planId}`]: asDoc(plan({
      terms: {currency: "NPR", billing: "prepaid", provider: "khalti"}}))});
    await manageHostMembershipPlansHandler(callable("host-1", {
      action: "publish", organizerId, planId}), testDeps(db));
    const refreshed = storedPlan(db, planId);
    assert.deepEqual([refreshed.terms, refreshed.revision],
      [razorpayTerms, 1]);
  });

test("a rebind rewrites every published plan of the organizer", async () => {
  const db = seedStore({
    [`hostMembershipPrograms/${organizerId}`]: program({
      payment: khaltiPayment}) as unknown as Record<string, unknown>,
    [`hostMembershipPlans/${planId}`]: asDoc(plan({
      terms: {currency: "NPR", billing: "prepaid", provider: "khalti"}})),
    [`hostMembershipPlans/${secondPlanId}`]: asDoc(plan({sortOrder: 1})),
    [`hostMembershipPlans/${draftPlanId}`]: asDoc(plan({status: "draft",
      publishedAtMillis: null, sortOrder: 2})),
    [`hostMembershipPlans/${archivedPlanId}`]: asDoc(plan({
      status: "archived", sortOrder: 3})),
    [`hostMembershipPlans/${otherPlanId}`]: asDoc(plan({
      organizerId: "organizer-2"})),
  });
  const enabled = await manageHostMembershipProgramHandler(callable("host-1",
    {action: "enable", organizerId}), testDeps(db));
  assert.equal(enabled.program?.provider, "razorpay");

  for (const id of [planId, secondPlanId]) {
    const rewritten = storedPlan(db, id);
    assert.deepEqual([rewritten.terms, rewritten.revision],
      [razorpayTerms, 1], id);
  }
  assert.equal(storedPlan(db, draftPlanId).terms, undefined);
  assert.equal(storedPlan(db, archivedPlanId).terms, undefined);
  assert.equal(storedPlan(db, otherPlanId).terms, undefined);
  // Current plans are not written again.
  assert.equal(await syncPlanTerms(
    db as unknown as FirebaseFirestore.Firestore, organizerId), 0);
});

test("a program read repairs published plans that predate terms",
  async () => {
    const db = seedStore({
      [`hostMembershipPrograms/${organizerId}`]: program({
        payment: khaltiPayment}) as unknown as Record<string, unknown>,
    });
    await manageHostMembershipProgramHandler(callable("host-1",
      {action: "get", organizerId}), testDeps(db));
    assert.deepEqual(storedPlan(db, planId).terms, khaltiTerms);

    // Without a program there is nothing to describe.
    const none = seedStore();
    none.deleteDoc(`hostMembershipPrograms/${organizerId}`);
    await manageHostMembershipProgramHandler(callable("host-1",
      {action: "get", organizerId}), testDeps(none));
    assert.equal(storedPlan(none, planId).terms, undefined);
  });
