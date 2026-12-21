import assert from "node:assert/strict";
import test from "node:test";
import {checkoutNextAction, hostedCheckoutNextAction, paysOnHostedPage} from
  "./nextAction";
import type {PaymentRoutingSnapshot} from "../paymentRouting";

test("an open Razorpay checkout names its next step", () => {
  assert.deepEqual(checkoutNextAction({orderId: "order_1"}),
    {nextAction: {type: "razorpayCheckout"}});
  // A payment that cannot be paid now has no next step at all.
  assert.deepEqual(checkoutNextAction(null), {});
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
