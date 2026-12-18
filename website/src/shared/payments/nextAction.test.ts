import {describe, expect, it, vi} from "vitest";
import {canPay, hostedPaymentPage, openHostedPaymentPage, validNextAction} from "./nextAction";

describe("payment next action", () => {
  it("pairs Razorpay with a checkout block and provider pages with none", () => {
    expect(validNextAction({type: "razorpayCheckout"}, true)).toBe(true);
    expect(validNextAction({type: "razorpayCheckout"}, false)).toBe(false);
    const khalti = {type: "redirect", url: "https://pay.khalti.com/?pidx=abc"};
    expect(validNextAction(khalti, false)).toBe(true);
    expect(validNextAction(khalti, true)).toBe(false);
    expect(validNextAction({...khalti, url: "https://pay.khalti.com.evil.test/"}, false)).toBe(false);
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
