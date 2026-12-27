import assert from "node:assert/strict";
import test from "node:test";
import {isRazorpayConnection} from "./razorpayConnections";

test("only Razorpay OAuth connections are Razorpay connections", () => {
  assert.equal(isRazorpayConnection({provider: "razorpay",
    connection: "oauth"}), true);
  // Khalti and eSewa keys, Stripe accounts and Razorpay Route linked
  // accounts share the collection and must never be signed with, refreshed
  // or picked by Razorpay OAuth code.
  for (const value of [{provider: "khalti", connection: "apiKeys"},
    {provider: "esewa", connection: "apiKeys"},
    {provider: "razorpay", connection: "linkedAccount"},
    {provider: "razorpay"}, {provider: "stripe",
      connection: "hostedOnboarding"}, {}, null, "razorpay"]) {
    assert.equal(isRazorpayConnection(value), false, JSON.stringify(value));
  }
});
