import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {CHECKOUT_HOLD_MILLIS} from "../../payments/checkoutHold";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
} from "../../payments/publicEventPayments";
import type {CollectionRoutingDeps} from "../../payments/collectionRouting";
import {eventPaymentProviderFor} from
  "../eventCheckout/eventPaymentRuntime";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {StripeCheckoutProvider} from
  "../../payments/stripe/stripeCheckoutProvider";
import {STRIPE_CONFIGURATION_VERSION, STRIPE_PLATFORM_MERCHANT} from
  "../../payments/stripe/stripeCollection";
import type {StripeFields, StripeObject} from
  "../../payments/stripe/stripeCheckoutClient";
import {PublicPaymentProcessor} from "./paymentProcessor";
import {projectPublicPayment} from "./projection";
import {publicFixture, now, uid, eventId, org} from "./testFixture";
import {seededRecord} from "../../../platform/testing/storedRecord";

const connectionId = `${org}_stripe_test`;
const accountId = "acct_1Lantern";
const sessionId = "cs_test_a1";
const pageUrl = "https://checkout.stripe.com/c/pay/cs_test_a1#fragment";
const selection = {mode: "test" as const, currency: "USD",
  merchantCountry: "US"};

interface Call {method: "GET" | "POST"; path: string; account: string | null;
  fields?: StripeFields}

/** A paid USD event in New York whose organizer collects through Stripe. */
async function stripeFixture(kind: "direct" | "destination") {
  const h = await publicFixture();
  Object.assign(h.event, {currency: "USD"});
  Object.assign(h.organizer, {locationMarketId: "us-ny-new-york"});
  const route = kind === "direct" ? "stripeConnectDirect" as const :
    "stripeConnectDestination" as const;
  h.store.put("paymentRoutingPolicies/market_US", seededRecord("paymentRoutingPolicies/market_US", {scope: "market",
    organizerId: null, countryIsoCode: "US", revision: 1,
    updatedAt: Timestamp.fromMillis(now), formFee: null,
    eventAdmission: {route, ...selection}}));
  h.store.put(`organizerPaymentConnections/${connectionId}`, seededRecord(`organizerPaymentConnections/${connectionId}`, {
    organizerId: org, provider: "stripe", connection: "hostedOnboarding",
    mode: "test", status: "ready", accountId, publicToken: null,
    secretVersionResource: null, tokenExpiresAt: null, webhookId: null,
    webhookUrl: null, webhookVerifiedAt: null, connectedByUid: "host",
    revision: 1, refreshLeaseUntil: null,
    createdAt: Timestamp.fromMillis(now),
    updatedAt: Timestamp.fromMillis(now), disconnectedAt: null,
    lastErrorCode: null,
    onboarding: {country: "US", defaultCurrency: "USD", chargesEnabled: true,
      payoutsEnabled: true, detailsSubmitted: true, status: "complete",
      disabledReason: null, requirementsCurrentlyDue: [],
      requirementsPastDue: [], requirementsPendingVerification: [],
      razorpayProductId: null, lastProviderEventId: null},
  }));
  const routing: PaymentRoutingSnapshot = {version: 1, organizerId: org,
    purpose: "eventAdmission", amountMinor: 10000,
    selection: {route, ...selection}, policySource: "market",
    appRevision: 1, organizerRevision: 0, bindingId: connectionId,
    checkoutKey: null, configurationVersion: STRIPE_CONFIGURATION_VERSION,
    ...(kind === "direct" ? {merchantAccountId: accountId,
      destinationAccountId: null, transferAmountMinor: null,
      settlementHold: null} : {merchantAccountId: STRIPE_PLATFORM_MERCHANT,
      destinationAccountId: accountId, transferAmountMinor: 9500,
      settlementHold: false})};
  const reserved = await h.reserve({routing});
  if (!("payment" in reserved)) throw new Error("Expected a payment");
  const {paymentId} = reserved;
  let time = now + 20;
  let intent: StripeObject | null = null;
  const calls: Call[] = [];
  const session = (): StripeObject => ({id: sessionId,
    client_reference_id: paymentId, amount_total: 10000, currency: "usd",
    status: "open", payment_status: intent ? "paid" : "unpaid",
    url: pageUrl, payment_intent: intent});
  const deps = {stripe: {secretKey: () => "sk_test_platform1",
    now: () => time, client: {
      post: async (path: string, fields: StripeFields, _key: string,
        account: string | null) => {
        calls.push({method: "POST", path, account, fields});
        return session();
      },
      get: async (path: string, account: string | null) => {
        calls.push({method: "GET", path, account});
        return session();
      },
    }}} as unknown as CollectionRoutingDeps;
  const payment = () => parsePublicPayment(
    h.store.get(`${PUBLIC_PAYMENT_COLLECTION}/${paymentId}`), paymentId);
  const db = h.store.db();
  // The page the public runtime builds: the booking page, naming the
  // payment, until the hold ends.
  const runtime = () => eventPaymentProviderFor({db, routing,
    organizerId: org, currency: "USD", amountPaise: 10000,
    receipt: paymentId, page: {
      returnUrl: `https://example.test/booking/${eventId}?payment=${paymentId}`,
      websiteUrl: "https://example.test/", title: "Sunday Run",
      expiresAtMillis: payment().checkoutExpiresAt.toMillis()}}, deps);
  const processor = async () => new PublicPaymentProcessor({
    ...await runtime(), paymentId, now: () => time,
    loadCurrentAuthUser: h.auth});
  const post = () => calls.find((call) => call.method === "POST")!;
  const field = (name: string) =>
    post().fields?.find(([key]) => key === name)?.[1];
  const hold = () => [...h.store.rows.entries()].find(([key, value]) =>
    key.startsWith("eventSeatReservations/") &&
    (value as {checkoutHold?: {paymentId: string}}).checkoutHold
      ?.paymentId === paymentId)?.[1] as
      {checkoutHold: {expiresAtMillis: number}} | undefined;
  return {...h, paymentId, routing, runtime, processor, payment, calls,
    post, field, hold,
    pay: () => {
      intent = {id: "pi_1", amount: 10000, currency: "usd",
        status: "succeeded", latest_charge: {amount_refunded: 0,
          balance_transaction: {fee: 320, currency: "usd"}}};
    },
    advance: (at: number) => {
      time = at;
    },
    project: () => projectPublicPayment({db, paymentId, uid,
      nowMillis: time, loadCurrentAuthUser: h.auth})};
}

test("a Stripe seat is held as long as Stripe's page stays open", async () => {
  const h = await stripeFixture("destination");
  const payment = h.payment();
  const holdMillis = payment.checkoutExpiresAt.toMillis() -
    payment.createdAt.toMillis();
  assert.equal(holdMillis, 32 * 60_000);
  assert.ok(holdMillis > CHECKOUT_HOLD_MILLIS);
  // The seat and the payment end together.
  assert.equal(h.hold()?.checkoutHold.expiresAtMillis,
    payment.checkoutExpiresAt.toMillis());
});

test("a destination checkout takes Catch's fee at source and pays the " +
  "organizer's account", async () => {
  const h = await stripeFixture("destination");
  const {provider} = await h.runtime();
  assert.ok(provider instanceof StripeCheckoutProvider);
  await (await h.processor()).ensureOrder();
  assert.equal(h.payment().status, "checkoutReady");
  assert.equal(h.payment().providerOrderId, sessionId);
  assert.equal(h.payment().providerPageUrl, pageUrl);
  // Charged on Catch's account, transferred to the organizer's.
  assert.equal(h.post().account, null);
  assert.equal(h.field("payment_intent_data[transfer_data][destination]"),
    accountId);
  assert.equal(h.field("payment_intent_data[application_fee_amount]"), "500");
  assert.equal(h.field("client_reference_id"), h.paymentId);
  assert.match(h.field("success_url")!,
    new RegExp(`\\?payment=${h.paymentId}$`, "u"));
  // Stripe's session ends with the hold, never after it.
  const expiresAt = Number(h.field("expires_at")) * 1000;
  const holdEnds = h.payment().checkoutExpiresAt.toMillis();
  assert.ok(expiresAt >= holdEnds - 1000 && expiresAt <= holdEnds);

  const pending = (await h.project()).payment!;
  assert.deepEqual(pending.nextAction, {type: "redirect", url: pageUrl});
  assert.equal(pending.provider, "stripe");

  // Coming back from Stripe proves nothing: an unpaid lookup admits no one.
  await (await h.processor()).reconcile();
  assert.equal(h.payment().status, "checkoutReady");
  h.pay();
  await (await h.processor()).reconcile();
  assert.equal(h.payment().status, "admitted");
  assert.equal(h.payment().providerPaymentId, "pi_1");
  assert.equal((await h.project()).payment!.nextAction, undefined);
});

test("a direct checkout runs on the organizer's own account and withholds " +
  "nothing", async () => {
  const h = await stripeFixture("direct");
  await (await h.processor()).ensureOrder();
  assert.equal(h.post().account, accountId);
  assert.equal(h.field("payment_intent_data[transfer_data][destination]"),
    undefined);
  assert.equal(h.field("payment_intent_data[application_fee_amount]"),
    undefined);
  // Every later lookup is made on the organizer's account too.
  h.pay();
  await (await h.processor()).reconcile();
  assert.ok(h.calls.filter((call) => call.method === "GET")
    .every((call) => call.account === accountId));
  assert.equal(h.payment().status, "admitted");
});

test("an abandoned Stripe checkout releases its seat when the hold ends",
  async () => {
    const h = await stripeFixture("direct");
    await (await h.processor()).ensureOrder();
    h.advance(h.payment().checkoutExpiresAt.toMillis() + 1);
    await (await h.processor()).reconcile();
    assert.equal(h.payment().status, "expired");
    assert.equal(h.hold(), undefined);
    assert.equal((await h.project()).payment!.nextAction, undefined);
  });

test("a platform key in the other mode never opens a checkout", async () => {
  const h = await stripeFixture("destination");
  await assert.rejects(eventPaymentProviderFor({db: h.store.db(),
    routing: h.routing, organizerId: org, currency: "USD",
    amountPaise: 10000, receipt: h.paymentId},
  {stripe: {secretKey: () => "sk_live_platform1"}} as unknown as
    CollectionRoutingDeps), /Stripe account is not ready/u);
});
