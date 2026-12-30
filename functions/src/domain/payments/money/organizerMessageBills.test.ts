import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {commercialTermsRecords} from "../commercialTerms/testFixture";
import type {
  OrganizerBillDocument,
  OrganizerBillingCycleDocument,
  OrganizerReferralDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {FakeFirestore, type FakeData} from "../../../platform/testing/programFirestore";
import {
  billOwnPaidMinor,
  billOwnTotalMinor,
  billPaidBeforeGst,
} from "./billComputation";
import {invoiceLineName} from "./billInvoices";
import {messageChargeLines} from "./billNotices";
import {buildFinanceMonth} from "./financeMonth";
import {dayMillis} from "./hostTrial";
import {messageChargeId, type Charge} from "./messageCharges";
import {prepareNominatorCredit} from "./nominatorCredits";
import {prepareReferralReward} from "./organizerReferrals";
import {readSettledCharges} from "./messageChargeTotals";
import {generateCycleBills, regenerateToSendCycleBills} from
  "./organizerCycleBills";
import {getOrganizerMessageChargesHandler, summarizeCharges} from
  "./organizerMessageCharges";
import {ownBillView} from "./organizerOwnBills";
import {seededRecord, seededRecords} from
  "../../../platform/testing/storedRecord";

const ist = (5 * 60 + 30) * 60 * 1000;
const firstEvent = Date.UTC(2026, 9, 10, 12) - ist;
const trialEnd = firstEvent + 30 * dayMillis;
const cycle = 30 * dayMillis;
const closed = trialEnd + cycle + dayMillis;

let next = 0;
/** Settled charges, each of 11.5 paise unless said otherwise. */
function charges(atMillis: number, count: number,
  extra: Partial<Charge> = {}): Record<string, FakeData> {
  return Object.fromEntries(Array.from({length: count}, () => {
    const chargeId = messageChargeId("200", `wamid.${next++}`);
    const charge: Charge = {schemaVersion: 1, chargeId, organizerId: "org",
      eventId: "ev1", messageType: "paymentRequest",
      deliveryMessageId: `delivery-${next}`, acceptedAtMillis: atMillis,
      country: "IN", pricing: {billable: true, category: "utility",
        type: "regular"}, deliveredAtMillis: atMillis, outcome: "priced",
      unpricedReason: null, category: "utility", amountMicros: 115_000,
      rateVersion: "2026-10-01", chargedAtMillis: atMillis,
      updatedAtMillis: atMillis, ...extra};
    return [`organizerMessageCharges/${chargeId}`,
      charge as unknown as FakeData];
  }));
}

function sale(atMillis: number, amountPaise: number): Record<string, FakeData> {
  return seededRecords({[`guestPayments/sale${next++}`]: {purpose: "publicEvent",
    organizerId: "org", eventId: "ev1", amountPaise, refundedAmountPaise: 0,
    capturedAt: Timestamp.fromMillis(atMillis),
    routing: {selection: {route: "razorpayOAuth"}}}});
}

function seed(...extra: Record<string, FakeData>[]): FakeFirestore {
  return new FakeFirestore({...commercialTermsRecords(),
    "organizers/org": {name: "Lantern Lane", ownerUserId: "owner",
      hostUserIds: ["owner", "manager"]},
    "events/ev1": {name: "River Walk Social", organizerId: "org"},
    "organizerGrowthFacts/org": {organizerId: "org", milestones: {
      firstEventAt: Timestamp.fromMillis(firstEvent),
      firstPaidBookingAt: null}}, ...Object.assign({}, ...extra)});
}

const asDb = (db: FakeFirestore) =>
  db as unknown as FirebaseFirestore.Firestore;
const deps = (db: FakeFirestore, nowMillis: number) =>
  ({db: () => asDb(db), now: () => nowMillis});
const bills = (db: FakeFirestore) =>
  [...(db as unknown as {docs: Map<string, FakeData>}).docs]
    .filter(([path]) => path.startsWith("organizerBills/"))
    .map(([, data]) => data as unknown as OrganizerBillDocument)
    .sort((a, b) => a.periodStartMillis - b.periodStartMillis);
const pointer = (db: FakeFirestore) =>
  db.getDoc("organizerBillingCycles/org") as unknown as
    OrganizerBillingCycleDocument;

test("the first bill carries the free trial's messages, over the plan",
  async () => {
    const db = seed(sale(trialEnd + dayMillis, 100_000),
      charges(firstEvent + dayMillis, 100),
      charges(trialEnd + dayMillis, 100),
      // Settled after the cycle closed: the next bill's.
      charges(trialEnd + cycle, 100),
      charges(firstEvent + dayMillis, 7, {organizerId: "other"}));
    await generateCycleBills(deps(db, closed), null);
    const [bill] = bills(db);
    // 200 at 11.5 paise is 23 rupees; 5% of 1,000 rupees is 50.
    assert.deepEqual([bill.messages?.count, bill.messages?.amountMinor,
      bill.commission.amountMinor, bill.totalMinor],
    [200, 2_300, 5_000, 7_300]);
    assert.equal(bill.commission.trialWaivedMinor, 0);
    assert.equal(pointer(db).messagesBilledThroughMillis, trialEnd + cycle);
    await generateCycleBills(deps(db, closed + cycle), null);
    // The rest, 11.5 rupees, waits: nothing else is due.
    assert.equal(bills(db).length, 1);
    assert.equal(pointer(db).messagesBilledThroughMillis, trialEnd + cycle);
  });

test("the cap covers the plan's fee, never the messages", async () => {
  const db = seed(sale(trialEnd + dayMillis, 30_000_000),
    charges(trialEnd + dayMillis, 100));
  await generateCycleBills(deps(db, closed), null);
  const [bill] = bills(db);
  assert.equal(bill.commission.amountMinor, 1_000_000);
  assert.equal(bill.totalMinor, 1_001_150);
});

test("messages alone are billed from 100 rupees, and wait below that",
  async () => {
    const one = {amountMicros: 1_000_000};
    const small = seed(charges(trialEnd + 1, 99, one));
    await generateCycleBills(deps(small, closed), null);
    assert.equal(bills(small).length, 0);
    assert.equal(pointer(small).nextCycleNumber, 2);
    assert.equal(pointer(small).messagesBilledThroughMillis, undefined);
    // One more in the next cycle makes 100 rupees, all on one bill.
    const [path, data] = Object.entries(
      charges(trialEnd + cycle + 1, 1, one))[0];
    small.setDoc(path, data);
    await generateCycleBills(deps(small, closed + cycle), null);
    const [bill] = bills(small);
    assert.deepEqual([bill.messages?.count, bill.totalMinor, bill.status],
      [100, 10_000, "toSend"]);
  });

test("a message charged moments ago waits for the next bill", async () => {
  const end = trialEnd + cycle;
  const db = seed(sale(trialEnd + dayMillis, 100_000),
    charges(end - 60_000, 100), charges(end - dayMillis, 100));
  await generateCycleBills(deps(db, end + 1), null);
  assert.equal(bills(db)[0].messages?.count, 100);
  assert.equal(pointer(db).messagesBilledThroughMillis,
    end + 1 - 10 * 60_000);
});

test("a recomputed bill keeps the messages it was made with", async () => {
  const db = seed(sale(trialEnd + dayMillis, 100_000),
    charges(trialEnd + dayMillis, 100));
  await generateCycleBills(deps(db, closed), null);
  const before = bills(db)[0];
  for (const [path, data] of Object.entries(
    charges(trialEnd + 2 * dayMillis, 50))) db.setDoc(path, data);
  const salePath = [...(db as unknown as {docs: Map<string, FakeData>}).docs
    .keys()].find((key) => key.startsWith("guestPayments/"))!;
  db.setDoc(salePath, {...db.getDoc(salePath)!, refundedAmountPaise: 100_000});
  await regenerateToSendCycleBills(deps(db, closed + 1), "staff");
  const [bill] = bills(db);
  assert.deepEqual(bill.messages, before.messages);
  assert.equal(bill.totalMinor, before.messages!.totalMinor);
});

function billed(extra: Partial<OrganizerBillDocument> = {}):
  OrganizerBillDocument {
  return {schemaVersion: 1, billId: "org_c2026-11-09", organizerId: "org",
    organizerName: "Lantern Lane", month: "2026-12",
    periodStartMillis: trialEnd, periodEndMillis: trialEnd + cycle,
    periodKind: "cycle", cycleNumber: 1, countFromMillis: trialEnd,
    plan: {kind: "ticketing", toolsOnlyFeeMinor: null}, revision: 1,
    status: "paid",
    sales: {paymentCount: 1, eventCount: 1, grossMinor: 100_000,
      refundedMinor: 0, baseMinor: 100_000, providerFeeMinor: 0,
      providerTaxMinor: 0, unsnapshottedCount: 0},
    commission: {rateBasisPoints: 500, uncappedMinor: 5_000,
      capMinor: 1_000_000, capped: false, trialWaivedMinor: 0,
      amountMinor: 5_000},
    trialEndsAtMillis: trialEnd,
    terms: {platformRevision: 1, organizerRevision: 0, ownTerms: false},
    gst: {registered: true, rateBasisPoints: 1_800, amountMinor: 1_314},
    totalMinor: 8_614,
    messages: {fromMillis: 0, toMillis: trialEnd + cycle, count: 200,
      amountMinor: 2_300, gstMinor: 414, totalMinor: 2_714, byCategory: []},
    invoiceNumber: null, dueAtMillis: null, paymentLink: null,
    sentAtMillis: null, reminders: [], paidAtMillis: 1, paidMinor: 8_614,
    paidVia: null, writtenOffAtMillis: null, history: [],
    generatedAtMillis: 1, updatedAtMillis: 1, ...extra};
}

test("message charges are never counted as what Catch earned", () => {
  const bill = billed();
  assert.equal(billOwnTotalMinor(bill), 5_900);
  assert.equal(billOwnPaidMinor(bill), 5_900);
  assert.equal(billPaidBeforeGst(bill), 5_000);
  assert.equal(billOwnPaidMinor({...bill, paidMinor: 4_307}), 2_950);
  const month = buildFinanceMonth({month: "2026-12", nowMillis: closed,
    billsByMonth: new Map([["2026-12", [bill]]]), seriesMonths: ["2026-12"],
    costs: {month: "2026-12", costs: [], whatsapp: {estimateMinor: 9_999,
      messageCount: 38, usesEstimate: false, recordedMinor: 2_300,
      recordedCount: 200}, totalMinor: 2_300,
    adSpend: {metaConnected: false, googleConnected: false}},
    creditsPaid: [], gstRegistered: true});
  assert.equal(month.earned.billedMinor, 5_900);
  assert.equal(month.earned.paidMinor, 5_900);
  assert.equal(month.series[0].earnedMinor, 5_000);
  assert.equal(month.messages?.billedMinor, 2_300);
  assert.deepEqual(month.costs.lines.map((line) => [line.category,
    line.amountMinor, line.source]), [["whatsapp", 2_300, "recorded"]]);
  // Passed on at cost, so they change nothing that is left over.
  assert.equal(month.leftOverMinor, 5_000);
});

test("paying for messages alone earns no nominator or referral reward",
  async () => {
    const db = seed();
    db.setDoc("organizerGrowthFacts/org", seededRecord("organizerGrowthFacts/org", {organizerId: "org",
      nominator: {uid: "neha", role: "partner",
        nominatedAt: Timestamp.fromMillis(firstEvent)},
      milestones: {claimedAt: Timestamp.fromMillis(firstEvent),
        firstEventAt: Timestamp.fromMillis(firstEvent),
        firstPaidBookingAt: null}}) as unknown as FakeData);
    const pending: OrganizerReferralDocument = {schemaVersion: 1,
      referredOrganizerId: "org", referredOrganizerName: "Lantern Lane",
      referrerOrganizerId: "other", referrerUid: "ravi",
      sourceIntentId: "lead-1", recordedAtMillis: firstEvent,
      attachedAtMillis: firstEvent, source: "ownershipTrigger",
      trialDays: 60, commercialTerms: null, reward: {status: "pending",
        earnedAtMillis: null, earnedByBillId: null, appliedAtMillis: null,
        appliedBillId: null}, updatedAtMillis: firstEvent};
    db.setDoc("organizerReferrals/org", pending as unknown as FakeData);
    const only = billed({totalMinor: 2_714, paidMinor: 2_714,
      gst: {registered: true, rateBasisPoints: 1_800, amountMinor: 414}});
    const paying = (bill: OrganizerBillDocument) =>
      asDb(db).runTransaction(async (tx) => {
        const credit = await prepareNominatorCredit(asDb(db), tx, bill, closed);
        const reward = await prepareReferralReward(asDb(db), tx, bill, closed);
        return [credit(), reward()];
      });
    assert.deepEqual(await paying(only), [null, null]);
    // The same bill with commission on it earns both.
    const [credit, reward] = await paying(billed());
    assert.ok(credit && reward);
  });

test("the notice, the invoice and the owner's list name the messages", () => {
  const bill = billed();
  assert.match(messageChargeLines(bill).join(), /₹23 for 200 delivered/u);
  assert.deepEqual(messageChargeLines(billed({messages: null})), []);
  assert.match(invoiceLineName(bill), /plus WhatsApp message charges$/u);
  assert.match(invoiceLineName(billed({totalMinor: 2_714})),
    /WhatsApp message charges, billing cycle 1$/u);
  assert.deepEqual(ownBillView(bill)?.messages, {fromMillis: 0,
    toMillis: trialEnd + cycle, count: 200, amountMinor: 2_300});
});

const ask = (db: FakeFirestore, data: Record<string, unknown>,
  nowMillis = closed, uid: string | null = "owner") =>
  getOrganizerMessageChargesHandler({data: {organizerId: "org", ...data},
    ...(uid ? {auth: {uid, token: {}}} : {})} as unknown as
    CallableRequest<unknown>, {...deps(db, nowMillis),
    checkRateLimit: async () => undefined});

test("the owner sees this cycle, the last one and any dates", async () => {
  const db = seed(sale(trialEnd + dayMillis, 100_000),
    charges(firstEvent, 100),
    charges(trialEnd + dayMillis, 10, {category: "marketing",
      amountMicros: 863_100, eventId: null}),
    charges(trialEnd + dayMillis, 5, {outcome: "free", amountMicros: 0,
      category: "service"}));
  const before = await ask(db, {period: "current"}, trialEnd + cycle - 1);
  assert.deepEqual([before.billing, before.count, before.freeCount,
    before.amountMinor, before.fromMillis],
  ["next", 115, 5, 2_013, firstEvent]);
  assert.deepEqual(before.byKind.map((row) => [row.category, row.count,
    row.chargedCount, row.rateMicros, row.amountMinor]),
  [["marketing", 10, 10, 863_100, 863], ["utility", 100, 100, 115_000, 1_150],
    ["service", 5, 0, null, 0]]);
  assert.deepEqual(before.byEvent.map((row) => [row.name, row.count]),
    [["River Walk Social", 105], [null, 10]]);
  assert.deepEqual(before.byDay.map((row) => [row.day, row.count]),
    [["2026-10-10", 100], ["2026-11-10", 15]]);
  assert.equal((await ask(db, {period: "last"}, trialEnd)).fromMillis, null);

  await generateCycleBills(deps(db, closed), null);
  const last = await ask(db, {period: "last"});
  // The same amount the bill has.
  assert.deepEqual([last.billing, last.amountMinor],
    ["billed", bills(db)[0].messages?.amountMinor]);
  assert.equal((await ask(db, {period: "current"})).count, 0);
  const dates = await ask(db, {period: "dates", fromMillis: trialEnd,
    toMillis: trialEnd + 2 * dayMillis});
  assert.deepEqual([dates.count, dates.billing], [15, null]);
});

test("only the owner sees them, for a year at most", async () => {
  const db = seed();
  await assert.rejects(ask(db, {period: "current"}, closed, null),
    {code: "unauthenticated"});
  await assert.rejects(ask(db, {period: "current"}, closed, "manager"),
    {code: "permission-denied"});
  await assert.rejects(ask(db, {period: "dates", fromMillis: 5,
    toMillis: 5}), {code: "invalid-argument"});
  await assert.rejects(ask(db, {period: "dates", fromMillis: 0,
    toMillis: 367 * dayMillis}), {code: "invalid-argument"});
  await assert.rejects(ask(db, {period: "dates"}),
    {code: "invalid-argument"});
});

test("a read past its limit is refused, never cut short", async () => {
  const db = seed(charges(trialEnd, 7));
  const window = {organizerId: "org", fromMillis: 0, toMillis: closed};
  assert.equal((await readSettledCharges(asDb(db), window,
    {read: 7, pageSize: 3})).length, 7);
  await assert.rejects(readSettledCharges(asDb(db), window,
    {read: 6, pageSize: 3}), {code: "resource-exhausted"});
});

test("events past the first 50 are added up together", () => {
  const rows = Array.from({length: 53}, (_, index) => ({eventId: `ev${index}`,
    outcome: "priced" as const, category: "utility" as const,
    amountMicros: 10_000 * (index + 1), chargedAtMillis: trialEnd}));
  const summary = summarizeCharges(rows);
  assert.equal(summary.byEvent.length, 50);
  assert.equal(summary.byEvent[0].eventId, "ev52");
  assert.deepEqual(summary.otherEvents, {count: 3, amountMinor: 6});
});
