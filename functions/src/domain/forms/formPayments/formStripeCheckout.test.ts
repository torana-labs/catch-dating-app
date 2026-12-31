import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {createFormPaymentFixture} from "./formPaymentTestStore";
import {prepareFormPaymentRouting, formPaymentCollectionSetup,
  formPaymentExecutionFor} from "./formPaymentRoutingRuntime";
import {reserveFormPayment} from "./formPaymentSubmission";
import {formPaymentId} from "../../payments/formPayments/formPaymentIdentity";
import {projectFormPayment} from "./formPaymentProjection";
import {FormPaymentProcessor} from "./formPaymentProcessor";
import {StripeFormAuthority} from "../../payments/formPayments/stripeFormAuthority";
import {stripeCheckoutFor, type StripeMerchantDeps} from
  "../../payments/stripe/stripeCollection";
import type {StripeObject} from "../../payments/stripe/stripeCheckoutClient";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import type {GetOrganizerFormPaymentCallableResponse} from
  "../../../platform/generated/getOrganizerFormPaymentCallableResponse";
import {contractValidator} from "../../../platform/testing/contractTestValidators";

const validateResponse =
  contractValidator<GetOrganizerFormPaymentCallableResponse>(
    "GetOrganizerFormPaymentCallableResponse");

const now = Timestamp.fromMillis(1000);
const connectionId = "org_stripe_test";
const pageUrl = "https://checkout.stripe.com/c/pay/cs_test_f1#fragment";

type Stored = Awaited<ReturnType<typeof reserveFormPayment>>["payment"];

/** A USD form fee whose New York organizer collects through Stripe. */
function fixture() {
  const h = createFormPaymentFixture();
  const paymentId = formPaymentId(h.data.draftId);
  Object.assign(h.version.definition.payment!, {connectionId: null,
    currency: "USD"});
  h.store.records.delete("organizerPaymentConnections/connection");
  h.store.records.set("organizers/org", {ownerUserId: "host",
    locationMarketId: "us-ny-new-york"});
  h.store.records.set("paymentRoutingPolicies/market_US", {
    scope: "market", organizerId: null, countryIsoCode: "US", revision: 1,
    updatedAt: now, eventAdmission: null,
    formFee: {route: "stripeConnectDirect", mode: "test", currency: "USD",
      merchantCountry: "US"}});
  h.store.records.set(`organizerPaymentConnections/${connectionId}`, {
    organizerId: "org", provider: "stripe", connection: "hostedOnboarding",
    mode: "test", status: "ready", accountId: "acct_1Lantern",
    publicToken: null, secretVersionResource: null, tokenExpiresAt: null,
    webhookId: null, webhookUrl: null, webhookVerifiedAt: null,
    connectedByUid: "host", revision: 1, refreshLeaseUntil: null,
    createdAt: now, updatedAt: now, disconnectedAt: null,
    lastErrorCode: null,
    onboarding: {country: "US", defaultCurrency: "USD", chargesEnabled: true,
      payoutsEnabled: true, detailsSubmitted: true, status: "complete",
      disabledReason: null, requirementsCurrentlyDue: [],
      requirementsPastDue: [], requirementsPendingVerification: [],
      razorpayProductId: null, lastProviderEventId: null},
  });
  const session = (receipt: string): StripeObject => ({id: "cs_test_f1",
    client_reference_id: receipt, amount_total: 10000, currency: "usd",
    status: "open", payment_status: "unpaid", url: pageUrl,
    payment_intent: null});
  const stripe = (receipt: string): StripeMerchantDeps => ({
    secretKey: () => "sk_test_platform1", now: () => 2000,
    client: {post: async () => session(receipt),
      get: async () => session(receipt)}});
  const deps = {
    oauth: async () => {
      throw new Error("Razorpay OAuth must not be loaded");
    },
    platformVersion: () => {
      throw new Error("The platform profile must not be loaded");
    },
    platform: async () => {
      throw new Error("The platform profile must not be loaded");
    },
    verifyDestination: async () => {
      throw new Error("No Razorpay destination applies");
    },
    stripe: stripe(""),
  } as NonNullable<Parameters<typeof prepareFormPaymentRouting>[1]>;
  const reserve = async () => {
    const prepared = await prepareFormPaymentRouting({db: h.db, paymentId,
      organizerId: "org", connectionId: null, amountPaise: 10000}, deps);
    return reserveFormPayment({db: h.db, request: h.request, data: h.data,
      now, routing: prepared.snapshot, authority: prepared.runtime.authority});
  };
  const stored = () =>
    h.store.records.get(`guestPayments/${paymentId}`) as unknown as Stored;
  const processor = (receipt: string) => {
    const routing = stored().routing as PaymentRoutingSnapshot;
    const {provider, resolve} = stripeCheckoutFor(routing, {receipt,
      page: {successUrl: "https://example.test/f/form/",
        cancelUrl: "https://example.test/f/form/", title: "Application fee",
        expiresAtMillis: stored().checkoutExpiresAt.toMillis()}},
    stripe(receipt));
    const authority = new StripeFormAuthority(h.db, routing, resolve);
    return new FormPaymentProcessor({db: h.db, authority, now: () => 2000,
      boundPaymentId: paymentId, expectedRouting: routing, provider});
  };
  return {...h, paymentId, deps, reserve, processor, stored};
}

test("a Stripe form fee is bound to the organizer's Stripe account and " +
  "holds its slot as long as Stripe's page", async () => {
  const h = fixture();
  assert.deepEqual(await formPaymentCollectionSetup({db: h.db,
    organizerId: "org"}, h.deps),
  {route: "stripeConnectDirect", mode: "test", currency: "USD", ready: true});
  const {payment} = await h.reserve();
  assert.equal(payment.connectionId, connectionId);
  assert.equal(payment.accountId, "acct_1Lantern");
  assert.equal(payment.checkoutExpiresAt.toMillis() - now.toMillis(),
    32 * 60_000);
  const execution = await formPaymentExecutionFor({db: h.db,
    paymentId: h.paymentId, payment}, h.deps);
  assert.ok(execution.authority instanceof StripeFormAuthority);

  await h.processor(payment.receipt).ensureOrder(h.paymentId);
  const ready = h.stored();
  assert.equal(ready.status, "checkoutReady");
  assert.equal(ready.providerPageUrl, pageUrl);
  const output = await projectFormPayment({db: h.db, paymentId: h.paymentId,
    payment: ready, respondentUid: "person", now: 1000});
  assert.equal(output.checkout, null);
  assert.deepEqual(output.nextAction, {type: "redirect", url: pageUrl});
  assert.ok(validateResponse(output));
});

test("a Stripe form fee cannot reserve once the account stops taking " +
  "payments", async () => {
  const h = fixture();
  const path = `organizerPaymentConnections/${connectionId}`;
  const connection = h.store.records.get(path) as Record<string, unknown>;
  h.store.records.set(path, {...connection, status: "needsAttention"});
  await assert.rejects(h.reserve(), /not ready/u);
  assert.equal((await formPaymentCollectionSetup({db: h.db,
    organizerId: "org"}, h.deps))?.ready, false);
});
