import {describe, expect, it, vi} from "vitest";
import {canPay, hostedPaymentPage, openHostedPaymentPage, openSdkCheckout, readNextAction,
  sdkCheckoutAction, validNextAction, type PaymentNextAction} from "./nextAction";

const razorpay = vi.hoisted(() => vi.fn());
vi.mock("./razorpayCheckout", () => ({openRazorpayCheckout: razorpay}));

describe("payment next action", () => {
  it("pairs Razorpay with a checkout block and provider pages with none", () => {
    expect(validNextAction({type: "razorpayCheckout"}, true)).toBe(true);
    expect(validNextAction({type: "razorpayCheckout"}, false)).toBe(false);
    const khalti = {type: "redirect", url: "https://pay.khalti.com/?pidx=abc"};
    expect(validNextAction(khalti, false)).toBe(true);
    expect(validNextAction(khalti, true)).toBe(false);
    expect(validNextAction({...khalti, url: "https://pay.khalti.com.evil.test/"}, false)).toBe(false);
  });

  it("reads both SDK spellings as one provider-keyed action", () => {
    const keyed = {type: "sdkCheckout", provider: "razorpay"} as const;
    expect(readNextAction({type: "razorpayCheckout"})).toEqual(keyed);
    expect(readNextAction(keyed)).toEqual(keyed);
    const checkout = {orderId: "order_1"};
    expect(sdkCheckoutAction({checkout, nextAction: {type: "razorpayCheckout"}})).toEqual(keyed);
    expect(sdkCheckoutAction({checkout, nextAction: keyed})).toEqual(keyed);
    // Older servers send no nextAction: a checkout block means Razorpay's.
    expect(sdkCheckoutAction({checkout})).toEqual(keyed);
    expect(sdkCheckoutAction({checkout: null, nextAction: keyed})).toBeNull();
    expect(sdkCheckoutAction({checkout: null, nextAction: {type: "redirect",
      url: "https://pay.khalti.com/?pidx=abc"}})).toBeNull();
    expect(validNextAction(keyed, true)).toBe(true);
    expect(validNextAction(keyed, false)).toBe(false);
    expect(validNextAction({...keyed, extra: 1}, true)).toBe(false);
    expect(validNextAction({type: "sdkCheckout"}, true)).toBe(false);
    expect(hostedPaymentPage({nextAction: keyed})).toBeNull();
  });

  it("opens Razorpay's checkout for its SDK step", async () => {
    const checkout = {publicToken: "rzp_test", orderId: "order_1", amountPaise: 100,
      currency: "INR", description: "", expiresAtMillis: Date.now() + 60_000};
    const signal = new AbortController().signal;
    razorpay.mockResolvedValueOnce({paymentId: "pay_1", signature: "a".repeat(64)});
    await expect(openSdkCheckout({type: "sdkCheckout", provider: "razorpay"}, checkout,
      "Moonlit Runners", signal)).resolves.toEqual({paymentId: "pay_1", signature: "a".repeat(64)});
    expect(razorpay).toHaveBeenCalledWith(checkout, "Moonlit Runners", signal);
  });

  it("refuses an SDK provider the website cannot open", async () => {
    razorpay.mockClear();
    for (const provider of ["futurepay", "khalti", "constructor", "__proto__"]) {
      const unknown = {type: "sdkCheckout", provider} as unknown as PaymentNextAction;
      expect(validNextAction(unknown, true)).toBe(false);
      await expect(openSdkCheckout({type: "sdkCheckout", provider}, {publicToken: "rzp_test",
        orderId: "order_1", amountPaise: 100, currency: "INR", description: "",
        expiresAtMillis: Date.now() + 60_000}, "Moonlit Runners",
      new AbortController().signal)).rejects.toThrow("Unsupported payment checkout.");
    }
    expect(razorpay).not.toHaveBeenCalled();
  });

  it("knows when a payment can be paid", () => {
    expect(canPay(null)).toBe(false);
    expect(canPay({checkout: null})).toBe(false);
    expect(canPay({checkout: {}})).toBe(true);
    const hosted = {checkout: null,
      nextAction: {type: "redirect" as const, url: "https://checkout.stripe.com/c/pay/cs_test_a"}};
    expect(canPay(hosted)).toBe(true);
    expect(hostedPaymentPage(hosted)).toEqual(hosted.nextAction);
    expect(hostedPaymentPage({nextAction: {type: "razorpayCheckout"}})).toBeNull();
  });

  it("redirects to a provider page", () => {
    const assign = vi.fn();
    openHostedPaymentPage({type: "redirect", url: "https://test-pay.khalti.com/?pidx=abc"},
      {location: {assign} as unknown as Location, document});
    expect(assign).toHaveBeenCalledWith("https://test-pay.khalti.com/?pidx=abc");
  });

  it("posts a provider form with only its fields", () => {
    const submit = vi.spyOn(HTMLFormElement.prototype, "submit").mockImplementation(() => {});
    openHostedPaymentPage({type: "formPost",
      url: "https://rc-epay.esewa.com.np/api/epay/main/v2/form",
      fields: {amount: "100", signature: "abc="}},
    {location: window.location, document});
    const form = document.body.querySelector("form")!;
    expect(form.method).toBe("post");
    expect(form.action).toBe("https://rc-epay.esewa.com.np/api/epay/main/v2/form");
    expect(Object.fromEntries(new FormData(form))).toEqual({amount: "100", signature: "abc="});
    expect(submit).toHaveBeenCalledOnce();
    form.remove();
    submit.mockRestore();
  });

  it("refuses a page off the provider hosts", () => {
    expect(() => openHostedPaymentPage({type: "redirect", url: "https://example.com/"},
      {location: window.location, document})).toThrow();
  });
});
