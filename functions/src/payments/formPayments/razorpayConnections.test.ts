import assert from "node:assert/strict";
import test from "node:test";
import {isRazorpayConnection} from "./razorpayConnections";

test("only Razorpay connections are Razorpay connections", () => {
  assert.equal(isRazorpayConnection({provider: "razorpay"}), true);
  // Khalti and eSewa keys share the collection and must never be signed
  // with, refreshed or picked by Razorpay code.
  for (const value of [{provider: "khalti"}, {provider: "esewa"}, {}, null,
    "razorpay"]) {
    assert.equal(isRazorpayConnection(value), false, JSON.stringify(value));
  }
});
