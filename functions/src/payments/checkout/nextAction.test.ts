import assert from "node:assert/strict";
import test from "node:test";
import {checkoutNextAction} from "./nextAction";

test("an open Razorpay checkout names its next step", () => {
  assert.deepEqual(checkoutNextAction({orderId: "order_1"}),
    {nextAction: {type: "razorpayCheckout"}});
  // A payment that cannot be paid now has no next step at all.
  assert.deepEqual(checkoutNextAction(null), {});
});
