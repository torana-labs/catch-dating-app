import assert from "node:assert/strict";
import {test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {planLegacyCancellationRefund} from "../legacyRefunds/intent";
import type {PaymentDocument} from "../../../platform/generated/firestoreAdminTypes";
import {FakeFirestore, type FakeData} from "../../../platform/testing/fakeFirestore";
import {readHostSaleView} from "../../../surfaces/host/hostReadModels/saleViewStore";
import {eventSalesTotals, readOrganizerEventPayments,
  readOrganizerMonthSales} from
  "./organizerSalesReport";

const DECEMBER = Date.UTC(2026, 11, 10);

/** A sale view, as the projection writes it for a website ticket. */
function sale(changes: FakeData = {}): FakeData {
  return {organizerId: "org-one", purpose: "publicEvent", month: "2026-12",
    capturedAtMillis: DECEMBER, currency: "INR", amountMinor: 100_000,
    refundedMinor: 0, providerFeeMinor: 2_360, eventId: "event-one",
    itemName: "Harbor Lane Run", ...changes};
}
const views = (...sales: FakeData[]) => new FakeFirestore(Object.fromEntries(
  sales.map((data, i) => [`hostSaleViews/sale-${i}`, data])));
const monthsOf = (db: FakeFirestore, fromMonth = "2026-12",
  toMonth = "2026-12", limits?: {cap: number; pageSize: number}) =>
  readOrganizerMonthSales(db.asFirestore(),
    {organizerId: "org-one", fromMonth, toMonth}, limits);
const eventOf = async (db: FakeFirestore,
  limits?: {cap: number; pageSize: number}) =>
  eventSalesTotals(await readOrganizerEventPayments(db.asFirestore(),
    {organizerId: "org-one", eventId: "event-one"}, limits));

test("partial and full refunds come off, and a kept fee can go below zero",
  async () => {
    const {totals} = await monthsOf(views(sale(),
      sale({refundedMinor: 40_000}), sale({refundedMinor: 100_000})));
    assert.deepEqual(totals, [{currency: "INR", salesCount: 3,
      grossMinor: 300_000, refundedMinor: 140_000, feesMinor: 7_080,
      netMinor: 152_920}]);
    const refunded = await monthsOf(views(sale({refundedMinor: 100_000})));
    assert.equal(refunded.totals[0].netMinor, -2_360);
  });

test("two currencies are never added together, in all or in one event",
  async () => {
    const {totals, byEvent} = await monthsOf(views(sale(),
      sale({currency: "NPR", amountMinor: 5_000, providerFeeMinor: 0}),
      sale({purpose: "form", eventId: null, itemName: "Joining fee"})));
    assert.deepEqual(totals.map((row) =>
      [row.currency, row.salesCount, row.grossMinor]),
    [["INR", 2, 200_000], ["NPR", 1, 5_000]]);
    assert.deepEqual(byEvent.map((row) =>
      [row.eventId, row.name, row.totals.length]),
    [["event-one", "Harbor Lane Run", 2], [null, null, 1]]);
  });

test("a sale belongs to its India-time month", async () => {
  // Half past midnight on 1 December in India is still November in UTC.
  const payment = (capturedAt: number) => ({purpose: "publicEvent",
    organizerId: "org-one", currency: "INR", amountPaise: 50_000,
    capturedAt: Timestamp.fromMillis(capturedAt), eventId: "event-one"});
  const db = new FakeFirestore({
    "guestPayments/pp_late": payment(Date.UTC(2026, 10, 30, 18, 29)),
    "guestPayments/pp_early": payment(Date.UTC(2026, 10, 30, 19, 0))});
  for (const id of ["pp_late", "pp_early"]) {
    const view = await db.runTransaction((tx) => readHostSaleView(
      db.asFirestore(), tx as unknown as FirebaseFirestore.Transaction, id));
    db.put(`hostSaleViews/${id}`, view as unknown as FakeData);
  }
  const count = async (from: string, to: string) =>
    (await monthsOf(db, from, to)).totals[0]?.salesCount ?? 0;
  assert.equal(await count("2026-11", "2026-11"), 1);
  assert.equal(await count("2026-12", "2026-12"), 1);
  assert.equal(await count("2026-11", "2026-12"), 2);
  assert.equal(await count("2027-01", "2027-01"), 0);
});

test("pages add up every sale once, and past the cap it refuses", async () => {
  // Equal capture times would lose rows between pages without an id order.
  const db = views(...Array.from({length: 7}, () => sale()),
    sale({organizerId: "org-two"}));
  const limits = {cap: 7, pageSize: 2};
  assert.equal((await monthsOf(db, "2026-12", "2026-12", limits))
    .totals[0].salesCount, 7);
  assert.equal((await eventOf(db, limits)).totals[0].salesCount, 7);
  db.put("hostSaleViews/one-more", sale());
  await assert.rejects(monthsOf(db, "2026-11", "2026-12", limits),
    {code: "resource-exhausted", message: /more than 7 sales.*fewer months/u});
  await assert.rejects(eventOf(db, limits), {code: "resource-exhausted"});
});

function booking(changes: Partial<PaymentDocument> = {}): PaymentDocument {
  return {purpose: "booking", userId: "guest-one", eventId: "event-one",
    orderId: "order_one", paymentId: "pay_one", amount: 1000,
    currency: "INR", provider: "stripe", providerPaymentId: "pi_one",
    stripeAccountId: "acct_one", status: "completed", signUpFailed: false,
    createdAt: Timestamp.fromMillis(DECEMBER), ...changes} as PaymentDocument;
}
function refundedBooking(amountMinor: number): PaymentDocument {
  const payment = booking();
  const intent = planLegacyCancellationRefund({payment,
    reason: "guestCancelled", targetAmountMinor: amountMinor,
    nowMillis: DECEMBER});
  return {...payment, status: amountMinor === 1000 ? "refunded" : "completed",
    cancellationRefund: {...intent, state: "complete",
      confirmedAmountMinor: amountMinor, attempts: [{amountMinor,
        idempotencyKey: "stable_refund_key", providerRefundId: "rfnd_one",
        state: "processed", startedAtMillis: DECEMBER}]}};
}

test("in-app bookings stay apart, and an unknown refund is left out",
  async () => {
    const db = views(sale());
    const payments: PaymentDocument[] = [booking(), refundedBooking(300),
      refundedBooking(1000), booking({currency: "USD"}),
      // Not sales: never paid, or paid without getting a place.
      booking({status: "pending"}), booking({status: "refundFailed",
        signUpFailed: true}),
      // No record of how much came back.
      booking({status: "refunded"}),
      booking({eventId: "event-two"})];
    payments.forEach((payment, i) => db.put(`guestPayments/pay-${i}`,
      payment as unknown as FakeData));
    const {totals, inApp} = await eventOf(db);
    assert.equal(totals[0].grossMinor, 100_000);
    assert.deepEqual(inApp, {unclearCount: 1, totals: [
      {currency: "INR", salesCount: 3, grossMinor: 3000, refundedMinor: 1300},
      {currency: "USD", salesCount: 1, grossMinor: 1000, refundedMinor: 0}]});
  });
