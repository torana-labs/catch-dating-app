import assert from "node:assert/strict";
import test from "node:test";
import {type CheckoutProvider, holdsSettlement, isCurrencyCode,
  PROVIDER_CAPABILITIES} from "./providerPort";
import {PAYMENT_ROUTE_RULES} from "./paymentRoutes";

test("every provider a route can use declares its capabilities", () => {
  const providers = Object.keys(PROVIDER_CAPABILITIES).sort();
  assert.deepEqual(providers, ["esewa", "khalti", "razorpay", "stripe"]);
  for (const rule of Object.values(PAYMENT_ROUTE_RULES)) {
    for (const provider of rule.providerChoice ?? []) {
      assert.ok(PROVIDER_CAPABILITIES[provider], provider);
    }
  }
});

test("providers without webhooks or refund APIs say so", () => {
  // Reconciliation must poll lookup-only providers, and a manual refund
  // provider needs the organizer to confirm the refund themselves.
  assert.equal(PROVIDER_CAPABILITIES.khalti.confirmation, "lookupOnly");
  assert.equal(PROVIDER_CAPABILITIES.esewa.confirmation, "lookupOnly");
  assert.equal(PROVIDER_CAPABILITIES.esewa.refund, "manual");
  assert.equal(PROVIDER_CAPABILITIES.esewa.partialRefund, false);
  // Only Razorpay authorizes first; the processor captures only for it.
  assert.deepEqual(Object.entries(PROVIDER_CAPABILITIES)
    .filter(([, caps]) => caps.capture === "manual")
    .map(([provider]) => provider), ["razorpay"]);
});

test("currency codes are upper-case ISO 4217 letters", () => {
  for (const code of ["INR", "NPR", "USD", "AUD"]) {
    assert.equal(isCurrencyCode(code), true);
  }
  for (const code of ["inr", "IN", "INRR", "", null, 356]) {
    assert.equal(isCurrencyCode(code), false);
  }
});

test("held settlement is an ability, not a provider name", () => {
  const plain = {capabilities: PROVIDER_CAPABILITIES.razorpay} as
    unknown as CheckoutProvider;
  assert.equal(holdsSettlement(plain), false);
  const split = {...plain, inspectSettlement: async () => null,
    releaseSettlement: async () => null} as unknown as CheckoutProvider;
  assert.equal(holdsSettlement(split), true);
});
