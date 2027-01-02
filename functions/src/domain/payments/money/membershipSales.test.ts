import assert from "node:assert/strict";
import test from "node:test";
import Ajv from "ajv";
import type {CallableRequest} from "firebase-functions/v2/https";
import {contractFile} from "../../../platform/testing/contractFixtures";
import {FakeFirestore, type FakeData} from "../../../platform/testing/fakeFirestore";
import {getHostMembershipSalesHandler, readMembershipSales} from
  "./membershipSales";
import {readMonthSalesByCurrency} from "./organizerSalesReport";
import {membershipCharge as charge} from "./membershipSalesFixture";

const december = {organizerId: "org-one", fromMonth: "2026-12",
  toMonth: "2026-12"};

function store(charges: FakeData[]) {
  return new FakeFirestore({
    "organizers/org-one": {hostUserId: "owner-uid", ownerUserId: "owner-uid",
      hostUserIds: ["owner-uid", "manager-uid"], hostProfiles: []},
    ...Object.fromEntries(charges.map((data, i) =>
      [`hostMembershipCharges/pay_Member${i}`, data])),
  });
}

const ask = (db: FakeFirestore, uid: string | null, month = "2026-12") =>
  getHostMembershipSalesHandler({
    data: {organizerId: "org-one", month},
    ...(uid ? {auth: {uid, token: {}}} : {}),
  } as unknown as CallableRequest<unknown>, {
    firestore: () => db.asFirestore(), checkRateLimit: async () => undefined});

test("adds a month up by currency, in India time", async () => {
  const db = store([charge(), charge(),
    charge({currency: "NPR", amountPaise: 100_000}),
    // Half past midnight on 1 December in India, and on 1 January.
    charge({createdAtMillis: Date.UTC(2026, 10, 30, 19)}),
    charge({createdAtMillis: Date.UTC(2026, 11, 31, 19)}),
    charge({organizerId: "org-two"})]);
  assert.deepEqual(await readMembershipSales(db.asFirestore(), december), [
    {currency: "INR", chargeCount: 3, paidMinor: 149_700,
      receivedMinor: 149_700},
    {currency: "NPR", chargeCount: 1, paidMinor: 100_000,
      receivedMinor: 100_000}]);
});

test("a charge we split shows what reached the organizer", async () => {
  const split = {feePaise: 4_990, transferAmountPaise: 44_910,
    transfer: {state: "created", transferId: "trf_Member1", attempts: 1,
      lastError: null}};
  const old = charge(split);
  // Charges from before moneyFlow existed were all split.
  delete old.moneyFlow;
  const db = store([charge({...split, moneyFlow: "platformSplit"}), old]);
  assert.deepEqual(await readMembershipSales(db.asFirestore(), december), [
    {currency: "INR", chargeCount: 2, paidMinor: 99_800,
      receivedMinor: 89_820}]);
});

test("test payments are not money", async () => {
  assert.deepEqual(await readMembershipSales(
    store([charge({mode: "test"})]).asFirestore(), december), []);
});

test("payments made at the same moment all count across pages", async () => {
  const db = store(Array.from({length: 5}, () => charge()));
  const [total] = await readMembershipSales(db.asFirestore(), december,
    {cap: 5, pageSize: 2});
  assert.equal(total.chargeCount, 5);
  await assert.rejects(readMembershipSales(db.asFirestore(), december,
    {cap: 4, pageSize: 2}), /more than 4 membership payments/u);
});

test("a payment it cannot read stops the total", async () => {
  await assert.rejects(readMembershipSales(
    store([charge(), charge({amountPaise: "lots"})]).asFirestore(), december),
  /could not be read/u);
});

test("only the owner and hosts given sales may ask, and no member is named", async () => {
  const db = store([charge()]);
  const answer = await ask(db, "owner-uid");
  const matches = new Ajv({strict: false, validateSchema: false})
    .addSchema(contractFile("shared/event_common.schema.json"))
    .compile(contractFile(
      "callable_responses/get_host_membership_sales_response.schema.json"));
  assert.equal(matches(answer), true);
  assert.deepEqual(Object.keys(answer.totals[0]).sort(),
    ["chargeCount", "currency", "paidMinor", "receivedMinor"]);
  await assert.rejects(ask(db, "manager-uid"), /let you see sales/u);
  await assert.rejects(ask(db, "stranger"), /let you see sales/u);
  await assert.rejects(ask(db, null));
  await assert.rejects(ask(db, "owner-uid", "2026-13"));
});

test("a month's sales never add two currencies together", async () => {
  const sale = (currency: string, amountMinor: number, changes = {}) => ({
    organizerId: "org-one", month: "2026-12", capturedAtMillis: 1, currency,
    amountMinor, refundedMinor: 0, providerFeeMinor: 10, placeCount: 1,
    eventId: "event-1", itemName: "Quiz night", ...changes});
  const db = new FakeFirestore({
    "organizers/org-one": {hostUserId: "owner-uid", ownerUserId: "owner-uid",
      hostUserIds: ["owner-uid"], hostProfiles: []},
    "hostSaleViews/a": sale("INR", 50_000, {placeCount: 2}),
    "hostSaleViews/b": sale("NPR", 90_000),
    "hostSaleViews/c": sale("INR", 30_000, {refundedMinor: 30_000}),
    "hostSaleViews/d": sale("INR", 1, {month: "2026-11"}),
    "hostSaleViews/e": sale("INR", 1, {organizerId: "org-two"}),
  });
  const answer = await ask(db, "owner-uid");
  assert.deepEqual(answer.sales, [
    {currency: "INR", paymentCount: 2, placeCount: 3, amountMinor: 80_000,
      refundedMinor: 30_000, providerFeeMinor: 20},
    {currency: "NPR", paymentCount: 1, placeCount: 1, amountMinor: 90_000,
      refundedMinor: 0, providerFeeMinor: 10}]);
  assert.deepEqual(answer.totals, []);
  const matches = new Ajv({strict: false, validateSchema: false})
    .addSchema(contractFile("shared/event_common.schema.json"))
    .compile(contractFile(
      "callable_responses/get_host_membership_sales_response.schema.json"));
  assert.equal(matches(answer), true);
  await assert.rejects(readMonthSalesByCurrency(db.asFirestore(),
    {organizerId: "org-one", month: "2026-12"}, {cap: 2, pageSize: 2}),
  /more than 2 sales/u);
});
