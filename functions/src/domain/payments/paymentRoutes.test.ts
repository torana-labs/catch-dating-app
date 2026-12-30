import {strict as assert} from "node:assert";
import {test} from "node:test";
import {moneyFlowForRoute} from "./commercialTerms/terms";
import {isPaymentRoute, PAYMENT_ROUTE_RULES} from "../../platform/payments/paymentRoutes";

test("every route has one money flow, read through the shared table", () => {
  assert.deepEqual(Object.fromEntries(Object.keys(PAYMENT_ROUTE_RULES)
    .map((route) => [route, moneyFlowForRoute(route)])), {
    razorpayOAuth: "hostCollected",
    razorpayRoute: "platformSplit",
    nepalDirect: "hostCollected",
    stripeConnectDirect: "hostCollected",
    stripeConnectDestination: "platformSplit",
  });
  for (const notARoute of ["disabled", "toString", "", "RAZORPAYOAUTH"]) {
    assert.equal(isPaymentRoute(notARoute), false);
    assert.equal(moneyFlowForRoute(notARoute), null);
  }
});
