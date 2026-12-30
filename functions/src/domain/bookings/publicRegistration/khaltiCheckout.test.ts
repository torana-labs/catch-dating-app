import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {CHECKOUT_HOLD_MILLIS} from "../../payments/checkoutHold";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
} from "../../payments/publicEventPayments";
import {assertCollectionBindingReady} from
  "../../payments/collectionRouting";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {KhaltiCheckoutProvider} from
  "../../payments/khalti/khaltiCheckoutProvider";
import {KHALTI_CONFIGURATION_VERSION} from
  "../../payments/khalti/khaltiCollection";
import type {KhaltiLookup} from "../../payments/khalti/khaltiClient";
import {PublicPaymentProcessor} from "./paymentProcessor";
import {projectPublicPayment} from "./projection";
import {publicFixture, now, uid, eventId, org} from "./testFixture";
import {seededRecord} from "../../../platform/testing/storedRecord";

const connectionId = `kpc_${"a".repeat(32)}`;
const pidx = "KhaltiTestPidx000001";

/** A paid NPR event whose organizer collects through one Khalti account. */
async function khaltiFixture() {
  const h = await publicFixture();
  Object.assign(h.event, {currency: "NPR"});
  const selection = {route: "nepalDirect" as const, mode: "test" as const,
    currency: "NPR", merchantCountry: "NP"};
  h.store.put("paymentRoutingPolicies/app", seededRecord("paymentRoutingPolicies/app", {scope: "app", organizerId: null,
    revision: 1, updatedAt: Timestamp.fromMillis(now), formFee: null,
    eventAdmission: selection}));
  h.store.put(`organizerPaymentConnections/${connectionId}`, seededRecord(`organizerPaymentConnections/${connectionId}`, {
    organizerId: org, provider: "khalti",
    connection: "apiKeys", mode: "test", status: "ready",
    accountId: null, publicToken: null,
    secretVersionResource:
      "projects/catch-test/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
    tokenExpiresAt: null, webhookId: null, webhookUrl: null,
    webhookVerifiedAt: null, connectedByUid: "host", revision: 1,
    refreshLeaseUntil: null, createdAt: Timestamp.fromMillis(now),
    updatedAt: Timestamp.fromMillis(now), disconnectedAt: null,
    lastErrorCode: null,
  }));
  const routing: PaymentRoutingSnapshot = {version: 1, organizerId: org,
    purpose: "eventAdmission", amountMinor: 10000, selection,
    policySource: "app", appRevision: 1, organizerRevision: 0,
    bindingId: connectionId, merchantAccountId: connectionId,
    destinationAccountId: null, checkoutKey: null,
    configurationVersion: KHALTI_CONFIGURATION_VERSION,
    transferAmountMinor: null, settlementHold: null, provider: "khalti"};
  const reserved = await h.reserve({routing});
  if (!("payment" in reserved)) throw new Error("Expected a payment");
  const {paymentId} = reserved;
  let time = now + 20;
  let lookup: Partial<KhaltiLookup> = {status: "pending"};
  const db = h.store.db();
  const processor = () => new PublicPaymentProcessor({db, paymentId,
    routing, now: () => time, loadCurrentAuthUser: h.auth,
    authority: {
      resolve: async () => ({accountId: connectionId, mode: "test",
        authorizationHandle: "test_secret_key_0123456789", checkoutKey: "",
        expiresAtMillis: Number.MAX_SAFE_INTEGER}),
      assertReady: (tx) => assertCollectionBindingReady({db, tx,
        snapshot: routing, nowMillis: time}),
    },
    provider: new KhaltiCheckoutProvider({mode: "test", receipt: paymentId,
      page: {returnUrl: "https://example.test/booking", websiteUrl:
        "https://example.test/", title: "Sunday Run"},
      client: {
        initiate: async () => ({pidx, paymentUrl:
          `https://test-pay.khalti.com/?pidx=${pidx}`, expiresAtMillis: 1}),
        lookup: async (_key, id) => ({pidx: id, status: "pending",
          totalAmountPaisa: 10000, transactionId: null, feePaisa: null,
          refunded: false, ...lookup}),
        refundInFull: async () => undefined,
      }}),
  });
  const payment = () => parsePublicPayment(
    h.store.get(`${PUBLIC_PAYMENT_COLLECTION}/${paymentId}`), paymentId);
  const seats = () => h.store.get(`eventSeatLedgers/${eventId}`)!;
  return {...h, paymentId, processor, payment, seats,
    setLookup: (next: Partial<KhaltiLookup>) => {
      lookup = next;
    },
    advance: (at: number) => {
      time = at;
    },
    project: () => projectPublicPayment({db, paymentId, uid,
      nowMillis: time, loadCurrentAuthUser: h.auth})};
}

test("a test-mode Khalti payment sends the guest to Khalti and admits them " +
  "once a lookup says it completed", async () => {
  const h = await khaltiFixture();
  await h.processor().ensureOrder();
  assert.equal(h.payment().status, "checkoutReady");
  assert.equal(h.payment().providerOrderId, pidx);
  const pending = (await h.project()).payment!;
  assert.equal(pending.checkout, null);
  assert.deepEqual(pending.nextAction, {type: "redirect",
    url: `https://test-pay.khalti.com/?pidx=${pidx}`});

  // A pending lookup admits no one.
  await h.processor().reconcile();
  assert.equal(h.payment().status, "checkoutReady");
  assert.equal(h.seats().occupied ?? 0, 0);

  h.setLookup({status: "completed", transactionId: "KhaltiTxn0001",
    feePaisa: 300});
  await h.processor().reconcile();
  assert.equal(h.payment().status, "admitted");
  assert.equal(h.payment().providerPaymentId, "KhaltiTxn0001");
  assert.equal(h.seats().occupied, 1);
  assert.equal(h.seats().checkoutHeld, 0);
  // With no page left to open, the payment still says who ran it.
  const paid = (await h.project()).payment!;
  assert.equal(paid.nextAction, undefined);
  assert.equal(paid.provider, "khalti");
});

test("an abandoned Khalti payment expires and releases the held place",
  async () => {
    const h = await khaltiFixture();
    await h.processor().ensureOrder();
    assert.equal(h.seats().checkoutHeld, 1);
    h.advance(now + CHECKOUT_HOLD_MILLIS + 1);
    await h.processor().reconcile();
    assert.equal(h.payment().status, "expired");
    assert.equal(h.seats().checkoutHeld, 0);
    assert.equal(h.seats().occupied ?? 0, 0);
    assert.equal((await h.project()).payment!.nextAction, undefined);
  });

test("a cancelled Khalti page cannot be paid again", async () => {
  const h = await khaltiFixture();
  await h.processor().ensureOrder();
  h.setLookup({status: "canceled"});
  await h.processor().reconcile();
  assert.equal(h.payment().status, "failed");
  assert.equal((await h.project()).payment!.nextAction, undefined);
});
