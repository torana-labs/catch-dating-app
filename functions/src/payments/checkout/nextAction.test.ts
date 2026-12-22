import assert from "node:assert/strict";
import test from "node:test";
import {readFileSync} from "node:fs";
import path from "node:path";
import Ajv from "ajv";
import {checkoutNextAction, hostedCheckoutNextAction, paysOnHostedPage,
  sdkCheckoutNextAction} from "./nextAction";
import type {PaymentRoutingSnapshot} from "../paymentRouting";
import {PROVIDER_CAPABILITIES} from "../providerPort";

test("an open Razorpay checkout names its next step", () => {
  assert.deepEqual(checkoutNextAction({orderId: "order_1"}),
    {nextAction: {type: "razorpayCheckout"}});
  // A payment that cannot be paid now has no next step at all.
  assert.deepEqual(checkoutNextAction(null), {});
});

test("the provider-keyed SDK step is built but not yet emitted", () => {
  assert.deepEqual(sdkCheckoutNextAction("razorpay"),
    {type: "sdkCheckout", provider: "razorpay"});
  // Installed apps older than the sdkCheckout reader still need this.
  assert.deepEqual(checkoutNextAction({orderId: "order_1"}).nextAction,
    {type: "razorpayCheckout"});
});

const nextActionSchema = JSON.parse(readFileSync(path.resolve(__dirname,
  "../../../../contracts/shared/payment_next_action.schema.json"),
"utf8")) as {definitions: {sdkCheckoutProvider: {enum: string[]}}};

test("the contract accepts the legacy and provider-keyed SDK steps", () => {
  const validate = new Ajv({strict: false}).compile({
    ...nextActionSchema, $ref: "#/definitions/paymentNextAction"});
  assert.equal(validate({type: "razorpayCheckout"}), true);
  assert.equal(validate(sdkCheckoutNextAction("razorpay")), true);
  assert.equal(validate({type: "sdkCheckout", provider: "khalti"}), false);
  assert.equal(validate({type: "sdkCheckout"}), false);
  assert.equal(validate({type: "sdkCheckout", provider: "razorpay",
    extra: 1}), false);
});

test("sdkCheckout names exactly the catalog's SDK providers", () => {
  const sdkProviders = Object.entries(PROVIDER_CAPABILITIES)
    .filter(([, abilities]) => abilities.guestAction === "sdk")
    .map(([id]) => id).sort();
  const schemaProviders = nextActionSchema.definitions.sdkCheckoutProvider.enum;
  assert.deepEqual([...schemaProviders].sort(), sdkProviders);
});

const routing = (route: string, provider?: "khalti") => ({
  selection: {route, mode: "test", currency: "USD", merchantCountry: "US"},
  ...(provider ? {provider} : {}),
}) as unknown as PaymentRoutingSnapshot;

test("a Stripe checkout sends the guest to the page it saved", () => {
  const pageUrl = "https://checkout.stripe.com/c/pay/cs_test_a1#fragment";
  for (const route of ["stripeConnectDirect", "stripeConnectDestination"]) {
    assert.equal(paysOnHostedPage(routing(route)), true);
    assert.deepEqual(hostedCheckoutNextAction(routing(route), "cs_test_a1",
      pageUrl), {type: "redirect", url: pageUrl});
    // A session id alone does not name Stripe's page.
    assert.equal(hostedCheckoutNextAction(routing(route), "cs_test_a1"),
      null);
  }
});

test("a Khalti checkout's page still follows from its pidx", () => {
  const khalti = routing("nepalDirect", "khalti");
  const page = hostedCheckoutNextAction(khalti, "Pidx1Moonlit", null);
  assert.equal(page?.type, "redirect");
  assert.match((page as {url: string}).url, /pidx=Pidx1Moonlit/u);
  // An SDK checkout opens over Catch's page, never a hosted one.
  assert.equal(hostedCheckoutNextAction(routing("razorpayRoute"), "order_1",
    "https://example.test/page"), null);
});
