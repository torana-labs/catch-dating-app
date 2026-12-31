import {describe, expect, it, vi} from "vitest";
import Ajv from "ajv";
import {readFileSync} from "node:fs";
import {captureOfferCredential} from "./offerCredential";
import {assertOfferResponse, paymentCopy} from "./offerCheckoutModel";
describe("private invitation contract", () => {
  it("strips the fragment and keeps a stable opaque page instance", () => {
    const replace = vi.fn();
    const location = {pathname: "/offer", hash: `#${"a".repeat(43)}`};
    const first = captureOfferCredential(location, replace);
    expect(first?.token).toBe("a".repeat(43));
    expect(first?.instance).not.toContain(first?.token);
    expect(captureOfferCredential(location, replace)).toBe(first);
    expect(replace).toHaveBeenCalledWith("/offer");
    expect(captureOfferCredential({...location, hash: "#invalid"}, replace)).toBeNull();
  });
  it("restores only a non-secret payment reference from the history entry", async () => {
    vi.resetModules();
    const {captureOfferCredential: capture, rememberOfferPayment} = await import("./offerCredential");
    const id = `ep_${"b".repeat(32)}`;
    window.history.replaceState({key: "router-key"}, "", "/offer");
    rememberOfferPayment(id);
    expect(window.history.state).toEqual({key: "router-key", catchOfferPaymentId: id});
    const recovered = capture({pathname: "/offer", hash: ""}, vi.fn(), window.history.state);
    expect(recovered?.paymentId).toBe(id);
    expect(recovered?.token).toBeUndefined();
    expect(capture({pathname: "/offer", hash: "#bad"}, vi.fn(), window.history.state)).toBeNull();
    window.history.replaceState(null, "", "/");
  });
  it("rejects unknown fields and mismatched checkout amounts", () => {
    const payment = {paymentId: `ep_${"a".repeat(32)}`, status: "checkoutReady",
      amountPaise: 10000, currency: "INR", mode: "test", refundedAmountPaise: 0, cancellationReason: null, cancellationPolicy: null, cancellationQuote: null,
      expiresAtMillis: 9e12, checkout: {publicToken: "rzp_test_key", orderId: "order_one",
        amountPaise: 10001, currency: "INR", description: "", expiresAtMillis: 9e12}};
    expect(() => assertOfferResponse({grant: null, payment, serverTimeMillis: 1000})).toThrow();
    expect(() => assertOfferResponse({grant: null, payment: null, serverTimeMillis: 1000, secret: "private"})).toThrow();
  });
  it("accepts who sent the offer and where it is, from servers that say so", () => {
    const grant = {grantId: "a".repeat(64), eventName: "Supper", eventId: "event-1", startTimeMillis: 9e12, amountPaise: 10000,
      currency: "INR", expiresAtMillis: 8e12, cancellationPolicy: {refundDeadlineMillis: 7e12, eventStartsAtMillis: 9e12}};
    const answer = (extra: object) => () => assertOfferResponse({grant: {...grant, ...extra}, payment: null, serverTimeMillis: 1000});
    expect(answer({})).not.toThrow();
    expect(answer({organizerName: "Lantern Lane Social", locationName: "The Courtyard"})).not.toThrow();
    expect(answer({organizerName: ""})).toThrow();
    expect(answer({locationName: 7})).toThrow();
  });
  it("only server admission uses confirmation language", () => {
    const payment = {paymentId: `ep_${"a".repeat(32)}`, status: "captured" as const,
      amountPaise: 10000, currency: "INR" as const, mode: "test" as const,
      refundedAmountPaise: 0, cancellationReason: null, cancellationPolicy: null, cancellationQuote: null, expiresAtMillis: 9e12, checkout: null};
    expect(paymentCopy(payment).title).toBe("Checking your payment");
    expect(paymentCopy({...payment, status: "admitted"}).title).toBe("You’re on the guest list");
    expect(paymentCopy({...payment, status: "refundPending", cancellationReason: "eventCancelled"}).title)
      .toBe("The event was cancelled");
    expect(paymentCopy({...payment, status: "refunded", cancellationReason: "eventCancelled"}).body)
      .toContain("event was cancelled");
    expect(() => assertOfferResponse({grant: null, serverTimeMillis: 1000,
      payment: {...payment, status: "admitted", cancellationReason: "eventCancelled"}})).toThrow();
  });
});

describe("offer response and authored schema", () => {
  const schema = JSON.parse(readFileSync(
    "../contracts/callable_responses/manage_event_offer_checkout_response.schema.json",
    "utf8",
  ));
  const ajv = new Ajv();
  // The response shares the checkout currency with the payment routing contract.
  ajv.addSchema(JSON.parse(readFileSync(
    "../contracts/shared/payment_routing.schema.json", "utf8")));
  ajv.addSchema(JSON.parse(readFileSync(
    "../contracts/shared/payment_next_action.schema.json", "utf8")));
  const schemaAccepts = ajv.compile(schema);
  const payment = {
    paymentId: `ep_${"a".repeat(32)}`, status: "captured", amountPaise: 10000,
    currency: "INR", mode: "test", refundedAmountPaise: 0,
    expiresAtMillis: 9e12, checkout: null, cancellationReason: null,
    cancellationPolicy: null, cancellationQuote: null,
  };
  const grant = {
    grantId: "a".repeat(64), eventName: "Event", eventId: "event1",
    startTimeMillis: 9e12, amountPaise: 10000, currency: "INR",
    expiresAtMillis: 9e12,
    cancellationPolicy: {refundDeadlineMillis: 0, eventStartsAtMillis: 9e12},
  };
  const transfer = {
    method: "UPI", payee: {label: "L".repeat(6), value: "lanternlane@okbank"},
    payeeName: "Lantern Lane", qrText: "upi://pay?pa=lanternlane%40okbank",
    reference: {label: "R".repeat(3), hint: "ID from your UPI app"}, instructions: null,
  };
  const response = (fields: Record<string, unknown>) =>
    ({grant: null, payment: null, serverTimeMillis: 1000, ...fields});
  const description = "A".repeat(1);
  const mixedAtLimit = `${"a".repeat(199)}😀`;
  const mixedOverLimit = `${"a".repeat(200)}😀`;
  const checkout = {
    publicToken: "rzp_test_key", orderId: "order_one", amountPaise: 10000,
    currency: "INR", description, expiresAtMillis: 9e12,
  };

  it.each([
    ["ordinary payment", response({payment}), true],
    ["ordinary grant", response({grant}), true],
    ["grant paid by transfer", response({grant: {...grant, transfer}}), true],
    ["transfer with an unknown field", response({grant: {...grant,
      transfer: {...transfer, paid: true}}}), false],
    ["transfer without a payee name", response({grant: {...grant,
      transfer: {...transfer, payeeName: ""}}}), false],
    ["singleton array test mode", response({payment: {...payment, mode: ["test"]}}), false],
    ["singleton array live mode", response({payment: {...payment, mode: ["live"]}}), false],
    ["array mode with checkout", response({payment: {...payment, mode: ["test"],
      status: "checkoutReady", checkout}}), false],
    ["numeric mode", response({payment: {...payment, mode: 1}}), false],
    ["null mode", response({payment: {...payment, mode: null}}), false],
    ["200 supplementary event-name code points", response({grant: {...grant,
      eventName: "😀".repeat(200)}}), true],
    ["201 supplementary event-name code points", response({grant: {...grant,
      eventName: "😀".repeat(201)}}), false],
    ["mixed 200-point event name", response({grant: {...grant,
      eventName: mixedAtLimit}}), true],
    ["mixed 201-point event name", response({grant: {...grant,
      eventName: mixedOverLimit}}), false],
    ["200 supplementary checkout-description code points", response({payment: {
      ...payment, status: "checkoutReady", checkout: {...checkout,
        description: "😀".repeat(200)}}}), true],
    ["201 supplementary checkout-description code points", response({payment: {
      ...payment, status: "checkoutReady", checkout: {...checkout,
        description: "😀".repeat(201)}}}), false],
    ["mixed 200-point checkout description", response({payment: {
      ...payment, status: "checkoutReady", checkout: {...checkout,
        description: mixedAtLimit}}}), true],
    ["mixed 201-point checkout description", response({payment: {
      ...payment, status: "checkoutReady", checkout: {...checkout,
        description: mixedOverLimit}}}), false],
    ["the retired Razorpay step", response({payment: {...payment, status: "checkoutReady",
      checkout, nextAction: {type: "razorpayCheckout"}}}), false],
    ["provider-keyed Razorpay SDK checkout", response({payment: {...payment, status: "checkoutReady",
      checkout, nextAction: {type: "sdkCheckout", provider: "razorpay"}}}), true],
    ["SDK checkout of a provider the site cannot open", response({payment: {...payment,
      status: "checkoutReady", checkout, nextAction: {type: "sdkCheckout", provider: "futurepay"}}}), false],
    ["SDK checkout without a provider", response({payment: {...payment, status: "checkoutReady",
      checkout, nextAction: {type: "sdkCheckout"}}}), false],
    ["Khalti redirect", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "redirect", url: "https://test-pay.khalti.com/?pidx=abc"}}}), true],
    ["Stripe Checkout redirect", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "redirect", url: "https://checkout.stripe.com/c/pay/cs_test_a"}}}), true],
    ["eSewa form post", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "formPost", url: "https://rc-epay.esewa.com.np/api/epay/main/v2/form",
        fields: {amount: "100", signature: "abc="}}}}), true],
    ["redirect off a provider host", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "redirect", url: "https://example.com/pay"}}}), false],
    ["plain-http provider page", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "redirect", url: "http://pay.khalti.com/"}}}), false],
    ["unknown next action", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "qrCode"}}}), false],
    ["form field with a bad name", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "formPost", url: "https://epay.esewa.com.np/api/epay/main/v2/form",
        fields: {"bad name": "1"}}}}), false],
  ] as const)("agrees with the schema for %s", (_name, payload, accepted) => {
    // The callable boundary receives JSON, not JavaScript objects with custom coercion.
    const wireValue: unknown = JSON.parse(JSON.stringify(payload));
    expect(schemaAccepts(wireValue)).toBe(accepted);
    if (accepted) expect(() => assertOfferResponse(wireValue)).not.toThrow();
    else expect(() => assertOfferResponse(wireValue)).toThrow();
  });

  it.each([
    ["simultaneous grant and payment", response({grant, payment})],
    ["checkout amount mismatch", response({payment: {...payment,
      status: "checkoutReady", checkout: {...checkout, amountPaise: 10001}}})],
    ["cancellation reason on a captured payment", response({payment: {...payment,
      cancellationReason: "eventCancelled"}})],
    ["cancelled payment without guest cancellation", response({payment: {...payment,
      status: "cancelled", cancellationReason: "eventCancelled"}})],
    ["SDK checkout without checkout", response({payment: {...payment, status: "checkoutReady",
      nextAction: {type: "sdkCheckout", provider: "razorpay"}}})],
    ["provider page alongside a Razorpay checkout", response({payment: {...payment, status: "checkoutReady",
      checkout, nextAction: {type: "redirect", url: "https://pay.khalti.com/?pidx=abc"}}})],
    ["next action on a captured payment", response({payment: {...payment,
      nextAction: {type: "redirect", url: "https://pay.khalti.com/?pidx=abc"}}})],
  ] as const)("preserves the stronger %s check", (_name, payload) => {
    const wireValue: unknown = JSON.parse(JSON.stringify(payload));
    expect(schemaAccepts(wireValue)).toBe(true);
    expect(() => assertOfferResponse(wireValue)).toThrow();
  });
});
