import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";
import {manageOrganizerRefundsHandler, organizerRefundsPolicy,
  type OrganizerRefundDeps} from "./manageOrganizerRefunds";
import {seededRecord} from "../../../platform/testing/storedRecord";

const organizerId = "organizer_riverside";
const owner = "owner_riverside";
const manager = "manager_riverside";
const id = (prefix: string, n: number) =>
  `${prefix}_${String(n).padStart(32, "0")}`;

// eSewa has no refund API; Khalti refunds through its own.
const esewa = {selection: {route: "nepalDirect", currency: "NPR",
  mode: "live"}, provider: "esewa"};
const khalti = {...esewa, provider: "khalti"};

function payment(purpose: string, patch: Record<string, unknown> = {}) {
  return {purpose, organizerId, status: "refundPending", routing: esewa,
    amountPaise: 150000, currency: "NPR", refunds: [],
    refundedAmountPaise: 0, updatedAt: Timestamp.fromMillis(5_000),
    ...patch};
}

function harness() {
  const db = new FakeFirestore({
    [`organizers/${organizerId}`]: {ownerUserId: owner,
      hostUserIds: [owner, manager]},
    [`hostSaleViews/${id("pp", 1)}`]: {organizerId,
      guestName: "Asha Verma", itemName: "Long Table Supper"},
    // A view that belongs to someone else never names this refund.
    [`hostSaleViews/${id("ep", 1)}`]: {organizerId: "organizer_hillside",
      guestName: "Dev Patel", itemName: "Tuesday Trivia"},
    "organizers/organizer_hillside": {ownerUserId: "owner_hillside",
      hostUserIds: ["owner_hillside"]},
    [`${GUEST_PAYMENTS}/${id("pp", 1)}`]: payment("publicEvent", {
      cancellation: {reason: "eventCancelled", requestedAtMillis: 3_000}}),
    [`${GUEST_PAYMENTS}/${id("ep", 1)}`]: payment("offer", {
      amountPaise: 90000}),
    [`${GUEST_PAYMENTS}/${id("fp", 1)}`]: payment("form", {
      updatedAt: Timestamp.fromMillis(4_000)}),
    // Not the organizer's to make by hand: the provider refunds it.
    [`${GUEST_PAYMENTS}/${id("pp", 2)}`]: payment("publicEvent",
      {routing: khalti}),
    // Already refunded.
    [`${GUEST_PAYMENTS}/${id("pp", 3)}`]: payment("publicEvent",
      {status: "refunded"}),
    // Another organizer's refund.
    [`${GUEST_PAYMENTS}/${id("pp", 4)}`]: payment("publicEvent",
      {organizerId: "organizer_hillside"}),
  });
  const recorded: Array<[string, string, string]> = [];
  const deps: OrganizerRefundDeps = {
    db: () => db as unknown as FirebaseFirestore.Firestore,
    rateLimit: async () => undefined,
    recordRefund: async (_db, source, paymentId, byUid) => {
      recorded.push([source, paymentId, byUid]);
      db.put(`${GUEST_PAYMENTS}/${paymentId}`, {
        ...db.get(`${GUEST_PAYMENTS}/${paymentId}`), status: "refunded"});
      return "refunded";
    },
  };
  const policy = organizerRefundsPolicy(
    () => db as unknown as FirebaseFirestore.Firestore);
  const call = (data: Record<string, unknown>, uid = owner) =>
    manageOrganizerRefundsHandler({auth: {uid},
      data: {organizerId, action: "list", source: null, paymentId: null,
        ...data},
    } as unknown as CallableRequest<unknown>, deps, policy);
  return {db, recorded, call};
}

test("list holds only the organizer's refunds on providers with no refund " +
  "API, oldest due first", async () => {
  const h = harness();
  const result = await h.call({});
  assert.deepEqual(result, {confirmedStatus: null, refunds: [
    {source: "publicEvent", paymentId: id("pp", 1), amountMinor: 150000,
      currency: "NPR", dueSinceMillis: 3_000, guestName: "Asha Verma",
      itemName: "Long Table Supper"},
    {source: "form", paymentId: id("fp", 1), amountMinor: 150000,
      currency: "NPR", dueSinceMillis: 4_000, guestName: null, itemName: null},
    {source: "offer", paymentId: id("ep", 1), amountMinor: 90000,
      currency: "NPR", dueSinceMillis: 5_000, guestName: null, itemName: null},
  ]});
});

test("the owner confirms a refund they made, and it leaves the list",
  async () => {
    const h = harness();
    const result = await h.call({action: "confirm", source: "offer",
      paymentId: id("ep", 1)});
    assert.deepEqual(h.recorded, [["offer", id("ep", 1), owner]]);
    assert.equal(result.confirmedStatus, "refunded");
    assert.deepEqual(result.refunds.map((refund) => refund.paymentId),
      [id("pp", 1), id("fp", 1)]);
  });

test("confirm is refused for a refund that is not the organizer's to make " +
  "by hand", async () => {
  const h = harness();
  for (const [source, paymentId] of [
    // Another organizer's payment.
    ["publicEvent", id("pp", 4)],
    // A provider that refunds through its API.
    ["publicEvent", id("pp", 2)],
    // No longer waiting for a refund.
    ["publicEvent", id("pp", 3)],
    // Named under the wrong ledger, or missing.
    ["form", id("fp", 9)],
  ]) {
    await assert.rejects(h.call({action: "confirm", source, paymentId}),
      {code: "failed-precondition"});
  }
  assert.deepEqual(h.recorded, []);
});

test("confirm needs its payment; list sends none", async () => {
  const h = harness();
  await assert.rejects(h.call({action: "confirm"}),
    {code: "invalid-argument"});
  await assert.rejects(h.call({source: "offer", paymentId: id("ep", 1)}),
    {code: "invalid-argument"});
  await assert.rejects(h.call({action: "confirm", source: "offer",
    paymentId: id("pp", 1)}), {code: "invalid-argument"});
});

test("a host who may see sales lists refunds but never confirms one",
  async () => {
    const h = harness();
    h.db.put(`organizers/${organizerId}`, seededRecord(`organizers/${organizerId}`, {ownerUserId: owner,
      hostUserIds: [owner, manager],
      hostPermissions: {[manager]: ["sales"]}}));
    const listed = await h.call({}, manager);
    assert.equal(listed.refunds.length, 3);
    await assert.rejects(h.call({action: "confirm", source: "offer",
      paymentId: id("ep", 1)}, manager), {code: "permission-denied"});
    assert.deepEqual(h.recorded, []);
  });

test("a host without sales can neither list nor confirm", async () => {
  const h = harness();
  await assert.rejects(h.call({}, manager), {code: "permission-denied"});
  await assert.rejects(h.call({action: "confirm", source: "offer",
    paymentId: id("ep", 1)}, manager), {code: "permission-denied"});
  await assert.rejects(h.call({}, "owner_hillside"),
    {code: "permission-denied"});
  await assert.rejects(manageOrganizerRefundsHandler({data: {organizerId,
    action: "list", source: null, paymentId: null}} as unknown as
    CallableRequest<unknown>), {code: "unauthenticated"});
  assert.deepEqual(h.recorded, []);
});
