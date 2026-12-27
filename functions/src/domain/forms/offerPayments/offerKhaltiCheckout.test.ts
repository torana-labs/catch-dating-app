import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {eventId, offerId, org} from
  "../organizerFormAdmission/admissionTestFixture";
import {CHECKOUT_HOLD_MILLIS} from "../../payments/checkoutHold";
import {assertCollectionBindingReady} from "../../payments/collectionRouting";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {KhaltiCheckoutProvider} from "../../payments/khalti/khaltiCheckoutProvider";
import {KHALTI_CONFIGURATION_VERSION} from "../../payments/khalti/khaltiCollection";
import type {KhaltiLookup} from "../../payments/khalti/khaltiClient";
import {OfferPaymentProcessor} from "./offerPaymentProcessor";
import {projectOfferPayment} from "./offerPaymentProjection";
import {OFFER_PAYMENT_COLLECTION, parseOfferPayment} from
  "./offerPaymentReservation";
import {setup, uid, phone, now} from "./offerPaymentTestFixture";

const connectionId = `kpc_${"b".repeat(32)}`;
const pidx = "KhaltiOfferPidx00001";

/** An NPR offer whose organizer collects through one Khalti account. */
async function khaltiOfferFixture() {
  const h = await setup();
  Object.assign(h.store.get(`events/${eventId}`)!, {currency: "NPR"});
  Object.assign(h.store.get(`organizerEventOffers/${offerId}`)!
    .paymentSnapshot as object, {currency: "NPR"});
  const selection = {route: "nepalDirect" as const, mode: "test" as const,
    currency: "NPR", merchantCountry: "NP"};
  h.store.put("paymentRoutingPolicies/app", {scope: "app", organizerId: null,
    revision: 1, updatedAt: Timestamp.fromMillis(now), formFee: null,
    eventAdmission: selection});
  h.store.put(`organizerPaymentConnections/${connectionId}`, {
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
  });
  const routing: PaymentRoutingSnapshot = {version: 1, organizerId: org,
    purpose: "eventAdmission", amountMinor: 10000, selection,
    policySource: "app", appRevision: 1, organizerRevision: 0,
    bindingId: connectionId, merchantAccountId: connectionId,
    destinationAccountId: null, checkoutKey: null,
    configurationVersion: KHALTI_CONFIGURATION_VERSION,
    transferAmountMinor: null, settlementHold: null, provider: "khalti"};
  const {paymentId} = await h.reserve("checkout_request1", now, routing);
  let time = now + 10;
  let lookup: Partial<KhaltiLookup> = {status: "pending"};
  const db = h.store.db();
  const processor = () => new OfferPaymentProcessor({db, paymentId, routing,
    now: () => time,
    loadCurrentAuthUser: async () => ({uid, phoneNumber: phone}),
    authority: {
      resolve: async () => ({accountId: connectionId, mode: "test",
        authorizationHandle: "test_secret_key_0123456789", checkoutKey: "",
        expiresAtMillis: Number.MAX_SAFE_INTEGER}),
      assertReady: (tx) => assertCollectionBindingReady({db, tx,
        snapshot: routing, nowMillis: time}),
    },
    provider: new KhaltiCheckoutProvider({mode: "test", receipt: paymentId,
      page: {returnUrl: "https://example.test/offer", websiteUrl:
        "https://example.test/", title: "Event admission"},
      client: {
        initiate: async () => ({pidx, paymentUrl:
          `https://test-pay.khalti.com/?pidx=${pidx}`, expiresAtMillis: 1}),
        lookup: async (_key, id) => ({pidx: id, status: "pending",
          totalAmountPaisa: 10000, transactionId: null, feePaisa: null,
          refunded: false, ...lookup}),
        refundInFull: async () => undefined,
      }}),
  });
  const payment = () => parseOfferPayment(
    h.store.get(`${OFFER_PAYMENT_COLLECTION}/${paymentId}`), paymentId);
  return {...h, paymentId, processor, payment,
    setLookup: (next: Partial<KhaltiLookup>) => {
      lookup = next;
    },
    advance: (at: number) => {
      time = at;
    },
    project: () => projectOfferPayment({db, paymentId, payment: payment(),
      uid, nowMillis: time,
      loadCurrentAuthUser: async () => ({uid, phoneNumber: phone})})};
}

test("an offer paid on Khalti's page admits the guest once a lookup says " +
  "it completed", async () => {
  const h = await khaltiOfferFixture();
  await h.processor().ensureOrder();
  assert.equal(h.payment().status, "checkoutReady");
  assert.equal(h.payment().providerOrderId, pidx);
  const pending = await h.project();
  assert.equal(pending.checkout, null);
  assert.deepEqual(pending.nextAction, {type: "redirect",
    url: `https://test-pay.khalti.com/?pidx=${pidx}`});

  // Coming back from Khalti is no evidence: a pending lookup admits no one.
  await h.processor().reconcile();
  assert.equal(h.payment().status, "checkoutReady");
  assert.equal(h.payment().admissionReceiptId, null);

  h.setLookup({status: "completed", transactionId: "KhaltiTxn0002",
    feePaisa: 300});
  await h.processor().reconcile();
  assert.equal(h.payment().providerPaymentId, "KhaltiTxn0002");
  assert.ok(h.payment().admissionReceiptId);
  assert.equal(h.payment().status, "admitted");
});

test("a cancelled Khalti page leaves the offer unpayable until it expires",
  async () => {
    const h = await khaltiOfferFixture();
    await h.processor().ensureOrder();
    h.setLookup({status: "canceled"});
    await h.processor().reconcile();
    assert.equal(h.payment().status, "failed");
    assert.equal((await h.project()).nextAction, undefined);
    h.advance(now + CHECKOUT_HOLD_MILLIS + 1);
    await h.processor().reconcile();
    assert.equal(h.payment().status, "expired");
  });
