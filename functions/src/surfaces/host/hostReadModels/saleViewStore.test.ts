import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {AudienceTestStore} from "../../../domain/audience/organizerAudienceTestStore";
import {reconcileSaleView} from "./saleViewStore";

const at = (millis: number) => Timestamp.fromMillis(millis);
const paymentId = "pay-1";
const view = `hostSaleViews/${paymentId}`;
// 2026-11-10T06:30:00Z, 2026-11-10 12:00 in India.
const captured = Date.UTC(2026, 10, 10, 6, 30);

function publicEvent(overrides: Record<string, unknown> = {}) {
  return {purpose: "publicEvent", organizerId: "org", eventId: "event-1",
    recipientUid: "guest-1", phoneE164: "+15555550100",
    displayName: "  Asha Rao ", eventName: "Lakeside 10K", placeCount: 3,
    amountPaise: 150_000, currency: "INR", refundedAmountPaise: 0,
    providerFees: {feePaise: 3_540, taxPaise: 540},
    routing: {selection: {route: "oauth"}, accountId: "acc_private"},
    providerOrderId: "order_private", providerPaymentId: "pay_ABC",
    refunds: [], receipt: `pp_${"a".repeat(32)}`,
    status: "admitted", createdAt: at(captured - 60_000),
    capturedAt: at(captured), ...overrides};
}

function offer(overrides: Record<string, unknown> = {}) {
  return {purpose: "offer", organizerId: "org", eventId: "event-1",
    offerId: "offer-1", contactId: "contact-1", recipientUid: "guest-2",
    amountPaise: 80_000, currency: "INR", refundedAmountPaise: 0,
    providerOrderId: "order_private", providerPaymentId: "pay_OFF",
    status: "admitted", capturedAt: at(captured), ...overrides};
}

function form(overrides: Record<string, unknown> = {}) {
  return {purpose: "form", organizerId: "org", formId: "form-1",
    connectionId: "connection-1", accountId: "acc_private",
    answersHash: "b".repeat(64),
    identity: {displayName: "Meera Iyer", email: "meera@example.com",
      phoneE164: "+15555550101", searchName: "meera iyer",
      origin: "respondentGranted"},
    amountPaise: 50_000, currency: "INR", description: "Trail day fee",
    refundedAmountPaise: 0, providerOrderId: "order_private",
    providerPaymentId: "pay_FORM", status: "submitted",
    capturedAt: at(captured), ...overrides};
}

const event = {organizerId: "org", name: "Hill Sprint Social"};
const contact = {organizerId: "org", displayName: "Kiran Shah",
  displayNameOverride: null, phoneE164: "+15555550102",
  email: "kiran@example.com", deletedAt: null};

async function reconciled(docs: Record<string, Record<string, unknown>>) {
  const db = new AudienceTestStore(docs);
  await reconcileSaleView(db.asFirestore(), paymentId);
  return {db, sale: db.docs[view]};
}

test("a website ticket is a sale with its places, name and net",
  async () => {
    const {sale} = await reconciled({
      [`guestPayments/${paymentId}`]: publicEvent()});
    assert.deepEqual(sale, {organizerId: "org", paymentId,
      purpose: "publicEvent", month: "2026-11", capturedAtMillis: captured,
      currency: "INR", amountMinor: 150_000, refundedMinor: 0,
      providerFeeMinor: 3_540, netMinor: 146_460, placeCount: 3,
      status: "paid", eventId: "event-1", itemName: "Lakeside 10K",
      guestName: "Asha Rao", providerPaymentId: "pay_ABC", version: 1});
    const text = JSON.stringify(sale);
    for (const secret of ["+1555", "order_private", "acc_private", "oauth",
      "guest-1", "pp_"]) {
      assert.equal(text.includes(secret), false, secret);
    }
  });

test("a website ticket without a place count is one place", async () => {
  const payment = publicEvent({providerFees: undefined});
  delete (payment as Record<string, unknown>).placeCount;
  const {sale} = await reconciled({[`guestPayments/${paymentId}`]: payment});
  assert.equal(sale.placeCount, 1);
  assert.equal(sale.providerFeeMinor, 0);
  assert.equal(sale.netMinor, 150_000);
});

test("an offer names its event and the organizer's own contact",
  async () => {
    const {sale} = await reconciled({
      [`guestPayments/${paymentId}`]: offer(),
      "events/event-1": event,
      "organizerContacts/contact-1": {...contact,
        displayNameOverride: "Kiran S."},
    });
    assert.deepEqual(sale, {organizerId: "org", paymentId, purpose: "offer",
      month: "2026-11", capturedAtMillis: captured, currency: "INR",
      amountMinor: 80_000, refundedMinor: 0, providerFeeMinor: 0,
      netMinor: 80_000, placeCount: 1, status: "paid", eventId: "event-1",
      itemName: "Hill Sprint Social", guestName: "Kiran S.",
      providerPaymentId: "pay_OFF", version: 1});
    assert.equal(JSON.stringify(sale).includes("kiran@"), false);
  });

test("an offer whose event or contact is missing names nothing",
  async () => {
    const {sale} = await reconciled({
      [`guestPayments/${paymentId}`]: offer()});
    assert.equal(sale.itemName, null);
    assert.equal(sale.guestName, null);
    assert.equal(sale.eventId, "event-1");
    const foreign = await reconciled({
      [`guestPayments/${paymentId}`]: offer(),
      "events/event-1": event,
      "organizerContacts/contact-1": {...contact, organizerId: "other"},
    });
    assert.equal(foreign.sale.guestName, null);
    const deleted = await reconciled({
      [`guestPayments/${paymentId}`]: offer(),
      "organizerContacts/contact-1": {...contact, deletedAt: at(1)},
    });
    assert.equal(deleted.sale.guestName, null);
  });

test("a form fee names its description and the respondent", async () => {
  const {sale} = await reconciled({
    [`guestPayments/${paymentId}`]: form()});
  assert.deepEqual(sale, {organizerId: "org", paymentId, purpose: "form",
    month: "2026-11", capturedAtMillis: captured, currency: "INR",
    amountMinor: 50_000, refundedMinor: 0, providerFeeMinor: 0,
    netMinor: 50_000, placeCount: 1, status: "paid", eventId: null,
    itemName: "Trail day fee", guestName: "Meera Iyer",
    providerPaymentId: "pay_FORM", version: 1});
  const text = JSON.stringify(sale);
  for (const secret of ["meera@", "+1555", "acc_private", "connection-1",
    "bbbb", "order_private"]) {
    assert.equal(text.includes(secret), false, secret);
  }
});

test("an anonymous form fee has no guest name", async () => {
  const {sale} = await reconciled({[`guestPayments/${paymentId}`]: form({
    identity: {displayName: "Meera Iyer", email: null, phoneE164: null,
      searchName: null, origin: "anonymous"}})});
  assert.equal(sale.guestName, null);
});

test("uncaptured payments, native bookings and unowned payments are no sale",
  async () => {
    for (const payment of [publicEvent({capturedAt: null}),
      form({capturedAt: null}), offer({organizerId: ""}),
      {purpose: "booking", userId: "guest-1", amount: 50_000,
        currency: "INR", capturedAt: at(captured)}]) {
      const {sale} = await reconciled({
        [`guestPayments/${paymentId}`]: payment});
      assert.equal(sale, undefined, String(payment.purpose));
    }
  });

test("refunds set the status and net, and the view goes with the payment",
  async () => {
    const {db} = await reconciled({
      [`guestPayments/${paymentId}`]: publicEvent()});
    const first = db.docs[view];
    await reconcileSaleView(db.asFirestore(), paymentId);
    assert.equal(db.docs[view], first, "an unchanged sale is not rewritten");
    db.docs[`guestPayments/${paymentId}`] = publicEvent({
      refundedAmountPaise: 50_000});
    await reconcileSaleView(db.asFirestore(), paymentId);
    assert.equal(db.docs[view].status, "partRefunded");
    assert.equal(db.docs[view].refundedMinor, 50_000);
    assert.equal(db.docs[view].netMinor, 96_460);
    db.docs[`guestPayments/${paymentId}`] = publicEvent({
      refundedAmountPaise: 150_000});
    await reconcileSaleView(db.asFirestore(), paymentId);
    assert.equal(db.docs[view].status, "refunded");
    assert.equal(db.docs[view].netMinor, -3_540);
    delete db.docs[`guestPayments/${paymentId}`];
    await reconcileSaleView(db.asFirestore(), paymentId);
    assert.equal(db.docs[view], undefined);
  });

test("a payment failing its contract keeps its previous view", async () => {
  const {db} = await reconciled({
    [`guestPayments/${paymentId}`]: publicEvent()});
  const first = db.docs[view];
  db.docs[`guestPayments/${paymentId}`] = publicEvent({amountPaise: "lots"});
  await reconcileSaleView(db.asFirestore(), paymentId);
  assert.equal(db.docs[view], first);
});

test("the month is the India-time month of capture", async () => {
  // 2026-11-30T19:00Z is 1 Dec 00:30 in India.
  const lateNovember = Date.UTC(2026, 10, 30, 19, 0);
  const {sale} = await reconciled({[`guestPayments/${paymentId}`]:
    form({capturedAt: at(lateNovember)})});
  assert.equal(sale.month, "2026-12");
  const earlier = await reconciled({[`guestPayments/${paymentId}`]:
    form({capturedAt: at(Date.UTC(2026, 10, 30, 18, 29))})});
  assert.equal(earlier.sale.month, "2026-11");
});

test("a sale says what is still owed back until it is returned", async () => {
  const canceled = {cancellation: {refundAmountPaise: 150_000}};
  const {sale: waiting} = await reconciled({[`guestPayments/${paymentId}`]:
    publicEvent({...canceled, status: "refundPending"})});
  assert.equal(waiting.refundPendingMinor, 150_000);
  // Nothing has gone back yet, so the amounts are still the sale's.
  assert.deepEqual([waiting.status, waiting.refundedMinor], ["paid", 0]);
  const {sale: returned} = await reconciled({[`guestPayments/${paymentId}`]:
    publicEvent({...canceled, status: "refunded",
      refundedAmountPaise: 150_000})});
  assert.equal("refundPendingMinor" in returned, false);
  assert.equal(returned.status, "refunded");
  const {sale: paid} = await reconciled({
    [`guestPayments/${paymentId}`]: publicEvent()});
  assert.equal("refundPendingMinor" in paid, false);
});
