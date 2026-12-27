import assert from "node:assert/strict";
import * as crypto from "node:crypto";
import test from "node:test";
import type {GuestPaymentPurpose} from "../../payments/guestPayments";
import {stripeWebhookHandler} from "../../bookings/stripeWebhook";
import type {StripeClient} from "../../payments/stripe";
import {handleStripeLedgerEvent, type StripeLedgerWebhookDeps} from
  "./stripeLedgerWebhook";
import {stripeWebhookDeps} from "../../../entries/payments/wiring/stripeWebhook";

const PUBLIC_ID = `pp_${"a".repeat(32)}`;
const OFFER_ID = `ep_${"b".repeat(32)}`;
const FORM_ID = `fp_${"c".repeat(32)}`;
const FORM_RECEIPT = `cfp_${"d".repeat(32)}`;
const SESSION = "cs_test_ledger1";

const stripeRouting = (route = "stripeConnectDirect") => ({
  selection: {route, mode: "test", currency: "USD"},
  provider: "stripe",
  merchantAccountId: "acct_fictionalOrganizer",
});

function ledger(purpose: GuestPaymentPurpose, receipt: string,
  overrides: Record<string, unknown> = {}) {
  return {purpose, receipt, status: "checkoutReady",
    providerOrderId: SESSION, routing: stripeRouting(), ...overrides};
}

function harness(rows: Record<string, Record<string, unknown>>,
  outcome = {status: "fulfilled", providerOrderId: SESSION}) {
  const db = new FakeFirestore(rows);
  const calls: Array<[GuestPaymentPurpose, string]> = [];
  const reconcile = (purpose: GuestPaymentPurpose) =>
    async (_db: FirebaseFirestore.Firestore, paymentId: string) => {
      assert.equal(_db, db as unknown);
      calls.push([purpose, paymentId]);
      return outcome;
    };
  const deps: StripeLedgerWebhookDeps = {reconcile: {
    publicEvent: reconcile("publicEvent"), offer: reconcile("offer"),
    form: reconcile("form")}};
  const handle = (object: Record<string, unknown>,
    eventType = "checkout.session.completed") =>
    handleStripeLedgerEvent({db: db as unknown as FirebaseFirestore.Firestore,
      eventId: "evt_test_ledger", eventType, object}, deps);
  return {db, calls, deps, handle};
}

test("each ledger receipt reaches its own payment's reconcile", async () => {
  const h = harness({
    [`guestPayments/${PUBLIC_ID}`]: ledger("publicEvent", PUBLIC_ID),
    [`guestPayments/${OFFER_ID}`]: ledger("offer", OFFER_ID),
    [`guestPayments/${FORM_ID}`]: ledger("form", FORM_RECEIPT),
  });
  assert.equal(await h.handle({id: SESSION,
    client_reference_id: PUBLIC_ID}), true);
  // The metadata receipt stands in when the reference is missing.
  assert.equal(await h.handle({id: SESSION, client_reference_id: null,
    metadata: {receipt: OFFER_ID}},
  "checkout.session.async_payment_succeeded"), true);
  assert.equal(await h.handle({id: SESSION,
    client_reference_id: FORM_RECEIPT}, "checkout.session.expired"), true);
  assert.equal(await h.handle({id: SESSION,
    client_reference_id: PUBLIC_ID}, "checkout.session.async_payment_failed"),
  true);
  assert.deepEqual(h.calls, [["publicEvent", PUBLIC_ID], ["offer", OFFER_ID],
    ["form", FORM_ID], ["publicEvent", PUBLIC_ID]]);
});

test("a payment not yet bound to a session is reconciled", async () => {
  const h = harness({[`guestPayments/${PUBLIC_ID}`]:
    ledger("publicEvent", PUBLIC_ID, {providerOrderId: null,
      status: "orderUnknown"})});
  assert.equal(await h.handle({id: SESSION, client_reference_id: PUBLIC_ID}),
    true);
  assert.deepEqual(h.calls, [["publicEvent", PUBLIC_ID]]);
});

test("a session that does not match its payment is ignored", async () => {
  for (const change of [
    {providerOrderId: "cs_test_another"},
    {purpose: "offer"},
    {receipt: OFFER_ID},
  ]) {
    const h = harness({[`guestPayments/${PUBLIC_ID}`]:
      ledger("publicEvent", PUBLIC_ID, change)});
    assert.equal(await h.handle({id: SESSION,
      client_reference_id: PUBLIC_ID}), true);
    assert.deepEqual(h.calls, []);
  }
});

test("a payment routed to another provider is ignored", async () => {
  for (const routing of [
    {selection: {route: "razorpayRoute", mode: "test", currency: "INR"}},
    {selection: {route: "nepalDirect", mode: "test", currency: "NPR"},
      provider: "khalti"},
    {...stripeRouting(), provider: "razorpay"},
    undefined,
  ]) {
    const h = harness({
      [`guestPayments/${OFFER_ID}`]: ledger("offer", OFFER_ID, {routing}),
      [`guestPayments/${FORM_ID}`]: ledger("form", FORM_RECEIPT, {routing}),
    });
    assert.equal(await h.handle({id: SESSION,
      client_reference_id: OFFER_ID}), true);
    assert.equal(await h.handle({id: SESSION,
      client_reference_id: FORM_RECEIPT}), true);
    assert.deepEqual(h.calls, []);
  }
});

test("a session naming no stored payment is acknowledged", async () => {
  const h = harness({});
  assert.equal(await h.handle({id: SESSION, client_reference_id: PUBLIC_ID}),
    true);
  assert.equal(await h.handle({id: SESSION,
    client_reference_id: FORM_RECEIPT}), true);
  assert.deepEqual(h.calls, []);
});

test("recovery that is still pending is retried by Stripe", async () => {
  const h = harness({[`guestPayments/${PUBLIC_ID}`]:
    ledger("publicEvent", PUBLIC_ID)},
  {status: "orderUnknown", providerOrderId: null as unknown as string});
  await assert.rejects(h.handle({id: SESSION,
    client_reference_id: PUBLIC_ID}), /recovery is pending/u);
});

test("other sessions and events are not the ledger's", async () => {
  const h = harness({[`guestPayments/${PUBLIC_ID}`]:
    ledger("publicEvent", PUBLIC_ID)});
  assert.equal(await h.handle({id: SESSION, client_reference_id: "payment_1",
    metadata: {paymentId: "payment_1"}}), false);
  assert.equal(await h.handle({id: SESSION}), false);
  // A form payment's id is never its receipt.
  assert.equal(await h.handle({id: SESSION, client_reference_id: FORM_ID}),
    false);
  assert.equal(await h.handle({id: "acct_fictionalOrganizer",
    client_reference_id: PUBLIC_ID}, "account.updated"), false);
  assert.deepEqual(h.calls, []);
});

test("the webhook routes ledger sessions before the booking path",
  async () => {
    const h = harness({[`guestPayments/${OFFER_ID}`]:
      ledger("offer", OFFER_ID)});
    const payload = eventPayload("checkout.session.completed",
      {id: SESSION, client_reference_id: OFFER_ID});
    await stripeWebhookHandler(payload, stripeSignature(payload), "whsec_test",
      {...stripeWebhookDeps,
        firestore: () => h.db as unknown as FirebaseFirestore.Firestore,
        stripe: () => noStripe(),
        serverTimestamp: () => "server-now",
        signUpForEvent: async () => {
          throw new Error("signUpForEvent should not be called.");
        },
        ledgerEvent: (input) => handleStripeLedgerEvent(input, h.deps)});
    assert.deepEqual(h.calls, [["offer", OFFER_ID]]);
  });

test("a booking session still takes the booking path", async () => {
  const booking = {purpose: "booking", status: "pending",
    checkoutSessionId: SESSION, provider: "stripe"};
  const h = harness({"guestPayments/payment_1": booking});
  const payload = eventPayload("checkout.session.expired",
    {id: SESSION, client_reference_id: "payment_1"});
  await stripeWebhookHandler(payload, stripeSignature(payload), "whsec_test",
    {...stripeWebhookDeps,
      firestore: () => h.db as unknown as FirebaseFirestore.Firestore,
      stripe: () => noStripe(),
      serverTimestamp: () => "server-now",
      signUpForEvent: async () => undefined,
      ledgerEvent: (input) => handleStripeLedgerEvent(input, h.deps)});
  assert.deepEqual(h.calls, []);
  assert.deepEqual(h.db.rows["guestPayments/payment_1"],
    {...booking, status: "failed", updatedAt: "server-now"});
});

function eventPayload(type: string, object: Record<string, unknown>) {
  return Buffer.from(JSON.stringify({id: "evt_test_ledger", type,
    data: {object}}));
}

function stripeSignature(payload: Buffer): string {
  const timestamp = Math.floor(Date.now() / 1000);
  const digest = crypto.createHmac("sha256", "whsec_test")
    .update(`${timestamp}.`).update(payload).digest("hex");
  return `t=${timestamp},v1=${digest}`;
}

function noStripe(): StripeClient {
  const fail = async (): Promise<never> => {
    throw new Error("The legacy Stripe client should not be called.");
  };
  return {createConnectedAccount: fail, retrieveConnectedAccount: fail,
    createAccountLink: fail, createCheckoutSession: fail,
    retrieveCheckoutSession: fail, createRefund: fail};
}

type Row = Record<string, unknown>;

/** Document reads, equality queries and merge writes over one map. */
class FakeFirestore {
  constructor(readonly rows: Record<string, Row>) {}

  collection(name: string) {
    const rows = this.rows;
    const ref = (id: string) => ({
      id, path: `${name}/${id}`,
      get: async () => snapshot(id, rows[`${name}/${id}`]),
      set: async (data: Row, options?: {merge?: boolean}) => {
        rows[`${name}/${id}`] = options?.merge ?
          {...rows[`${name}/${id}`], ...data} : data;
      },
    });
    const query = (filters: Array<[string, unknown]>, max = Infinity) => ({
      where: (field: string, _op: string, value: unknown) =>
        query([...filters, [field, value]], max),
      limit: (count: number) => query(filters, count),
      get: async () => {
        const docs = Object.entries(rows)
          .filter(([path, row]) => path.startsWith(`${name}/`) &&
            filters.every(([field, value]) => row[field] === value))
          .slice(0, max)
          .map(([path, row]) => ({...snapshot(path.slice(name.length + 1),
            row), ref: ref(path.slice(name.length + 1))}));
        return {docs, empty: docs.length === 0};
      },
    });
    return {doc: ref, where: (field: string, op: string, value: unknown) =>
      query([], Infinity).where(field, op, value)};
  }

  async runTransaction<T>(callback: (tx: {
    get: (ref: {get: () => Promise<unknown>}) => Promise<unknown>;
    set: (ref: {set: (data: Row, options?: {merge?: boolean}) =>
      Promise<void>}, data: Row, options?: {merge?: boolean}) => Promise<void>;
  }) => Promise<T>): Promise<T> {
    return callback({get: (ref) => ref.get(),
      set: (ref, data, options) => ref.set(data, options)});
  }
}

function snapshot(id: string, row: Row | undefined) {
  return {id, exists: row !== undefined, data: () => row};
}
