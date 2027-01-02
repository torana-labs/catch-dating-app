import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {createFormPaymentFixture} from "../../forms/formPayments/formPaymentTestStore";
import {assertCollectionBindingReady, eventAdmissionCollectionReady,
  prepareCollectionRouting, type CollectionRoutingDeps} from
  "../collectionRouting";
import {commercialTermsRecords, platformTermsDocument, testCommercialTerms} from
  "../commercialTerms/testFixture";
import {STRIPE_CONFIGURATION_VERSION, STRIPE_PLATFORM_MERCHANT,
  assertStripeBindingReady, resolveStripeMerchant, stripeApplicationFeeMinor}
  from "./stripeCollection";
import {organizerPaymentPolicyId, type PaymentRoutingSnapshot} from
  "../paymentRouting";

const now = Timestamp.fromMillis(1000);
const connectionPath = "organizerPaymentConnections/org_stripe_test";
const direct = {route: "stripeConnectDirect", mode: "test", currency: "USD",
  merchantCountry: "US"};
const destination = {...direct, route: "stripeConnectDestination"};

function stripeConnection(patch: Record<string, unknown> = {},
  onboarding: Record<string, unknown> = {}) {
  return {organizerId: "org", provider: "stripe",
    connection: "hostedOnboarding", mode: "test", status: "ready",
    accountId: "acct_1Lantern", publicToken: null,
    secretVersionResource: null, tokenExpiresAt: null, webhookId: null,
    webhookUrl: null, webhookVerifiedAt: null, connectedByUid: "host",
    revision: 1, refreshLeaseUntil: null, createdAt: now, updatedAt: now,
    disconnectedAt: null, lastErrorCode: null,
    onboarding: {country: "US", defaultCurrency: "USD", chargesEnabled: true,
      payoutsEnabled: true, detailsSubmitted: true, status: "complete",
      disabledReason: null, requirementsCurrentlyDue: [],
      requirementsPastDue: [], requirementsPendingVerification: [],
      razorpayProductId: null, lastProviderEventId: null, ...onboarding},
    ...patch};
}

/** One New York organizer whose market policy selects a Stripe route. */
function fixture(selection: Record<string, unknown>,
  connection: Record<string, unknown> | null = stripeConnection()) {
  const h = createFormPaymentFixture();
  h.store.records.set("organizers/org", {ownerUserId: "host",
    locationMarketId: "us-ny-new-york"});
  const terms = {...testCommercialTerms({formFee: 250, eventAdmission: 500}),
    currency: "USD"};
  for (const [path, value] of Object.entries(commercialTermsRecords({
    platform: platformTermsDocument(terms)}))) h.store.records.set(path, value);
  h.store.records.set("paymentRoutingPolicies/market_US", {
    scope: "market", organizerId: null, countryIsoCode: "US", revision: 1,
    updatedAt: now, formFee: selection, eventAdmission: selection});
  if (connection) h.store.records.set(connectionPath, connection);
  const deps = {now: () => 1000} as unknown as CollectionRoutingDeps;
  const prepare = (amountMinor = 10000) => prepareCollectionRouting({
    db: h.db, organizerId: "org", purpose: "eventAdmission",
    connectionId: null, amountMinor}, deps);
  const ready = () => eventAdmissionCollectionReady({db: h.db,
    organizerId: "org", nowMillis: 1000});
  return {...h, prepare, ready};
}

test("a direct charge binds the organizer's own Stripe account", async () => {
  const h = fixture(direct);
  assert.equal(await h.ready(), true);
  const snapshot = await h.prepare();
  assert.equal(snapshot.selection.route, "stripeConnectDirect");
  assert.equal(snapshot.bindingId, "org_stripe_test");
  assert.equal(snapshot.merchantAccountId, "acct_1Lantern");
  assert.equal(snapshot.destinationAccountId, null);
  assert.equal(snapshot.transferAmountMinor, null);
  assert.equal(snapshot.settlementHold, null);
  assert.equal(snapshot.checkoutKey, null);
  assert.equal(snapshot.configurationVersion, STRIPE_CONFIGURATION_VERSION);
  // One provider serves the route, so the snapshot names none.
  assert.equal(Object.hasOwn(snapshot, "provider"), false);
  // hostCollected: the commission is billed later, never withheld.
  assert.equal(stripeApplicationFeeMinor(snapshot), 0);
});

test("a destination charge runs on Catch's account and pays the organizer " +
  "their share", async () => {
  const h = fixture(destination);
  const snapshot = await h.prepare();
  assert.equal(snapshot.bindingId, "org_stripe_test");
  assert.equal(snapshot.merchantAccountId, STRIPE_PLATFORM_MERCHANT);
  assert.equal(snapshot.destinationAccountId, "acct_1Lantern");
  // 5% of 100.00 is Catch's fee, taken at source like every platformSplit
  // route.
  assert.equal(snapshot.transferAmountMinor, 9500);
  assert.equal(snapshot.settlementHold, false);
  assert.equal(stripeApplicationFeeMinor(snapshot), 500);
});

test("a Stripe account that cannot take payments is refused", async () => {
  const cases: Array<[string, Record<string, unknown> | null]> = [
    ["missing", null],
    ["still onboarding", stripeConnection({status: "connecting"},
      {status: "pending", chargesEnabled: false})],
    ["payouts off", stripeConnection({}, {payoutsEnabled: false})],
    ["requirements due", stripeConnection({},
      {requirementsCurrentlyDue: ["external_account"]})],
    ["disabled", stripeConnection({}, {disabledReason: "under_review"})],
    ["needs attention", stripeConnection({status: "needsAttention"})],
    ["another provider's linked account", stripeConnection({
      provider: "razorpay", connection: "linkedAccount"})],
    ["other mode", stripeConnection({mode: "live"})],
    ["other organizer", stripeConnection({organizerId: "elsewhere"})],
    ["account in another country", stripeConnection({},
      {country: "AU", defaultCurrency: "AUD"})],
  ];
  for (const [name, connection] of cases) {
    const h = fixture(direct, connection);
    assert.equal(await h.ready(), false, name);
    await assert.rejects(h.prepare(), /Stripe account is not ready/u, name);
  }
});

test("Stripe collects only in a market it serves, in its currency",
  async () => {
    // The organizer is in a market Stripe does not serve.
    const mumbai = fixture(direct);
    mumbai.store.records.set("organizers/org", {ownerUserId: "host",
      locationMarketId: "in-mh-mumbai"});
    const override = {scope: "organizer", organizerId: "org", revision: 1,
      updatedAt: now, formFee: null, eventAdmission: direct};
    mumbai.store.records.set(
      `paymentRoutingPolicies/${organizerPaymentPolicyId("org")}`, override);
    await assert.rejects(mumbai.prepare(), /Stripe account is not ready/u);
    assert.equal(await mumbai.ready(), false);
    // A selection pairing a country with another's currency never runs.
    const mismatched = fixture({...direct, currency: "AUD"});
    await assert.rejects(mismatched.prepare());
    assert.equal(await mismatched.ready(), false);
  });

test("a saved binding is refused once its account changed", async () => {
  const h = fixture(direct);
  const snapshot = await h.prepare();
  await h.db.runTransaction((tx) => assertCollectionBindingReady({db: h.db,
    tx, snapshot, nowMillis: 1000}));
  h.store.records.set(connectionPath,
    stripeConnection({accountId: "acct_2Harbor"}));
  await assert.rejects(h.db.runTransaction((tx) => assertStripeBindingReady({
    db: h.db, tx, snapshot})), /Stripe account is not ready/u);
  h.store.records.set(connectionPath,
    stripeConnection({}, {chargesEnabled: false}));
  await assert.rejects(h.db.runTransaction((tx) => assertStripeBindingReady({
    db: h.db, tx, snapshot})), /Stripe account is not ready/u);
});

test("the platform key resolves only in the payment's mode and is never " +
  "the handle", async () => {
  const h = fixture(destination);
  const snapshot: PaymentRoutingSnapshot = await h.prepare();
  const merchant = resolveStripeMerchant(snapshot,
    {secretKey: () => "sk_test_platform1"});
  assert.equal(merchant.mode, "test");
  assert.equal(merchant.accountId, STRIPE_PLATFORM_MERCHANT);
  assert.deepEqual(merchant.terms, {accountId: "acct_1Lantern",
    kind: "destination"});
  assert.notEqual(merchant.authorizationHandle, merchant.secretKey);
  assert.throws(() => resolveStripeMerchant(snapshot,
    {secretKey: () => "sk_live_platform1"}), /Stripe account is not ready/u);
  assert.throws(() => resolveStripeMerchant(snapshot,
    {secretKey: () => ""}), /Stripe payments aren’t available yet/u);
  // A snapshot whose account was edited after preparation is refused.
  assert.throws(() => resolveStripeMerchant({...snapshot,
    destinationAccountId: "acc_other"}, {secretKey: () => "sk_test_p1"}));
});
