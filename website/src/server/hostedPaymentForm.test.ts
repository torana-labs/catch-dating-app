import {afterEach, describe, expect, it, vi} from "vitest";
import {hostedPaymentCopy} from "@content/hostedPayment";
import {hostedPaymentFormHtml, hostedPaymentFormResponse} from "./hostedPaymentForm";

const esewa = "https://rc-epay.esewa.com.np/api/epay/main/v2/form";
const fragment = (value: unknown) => btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify(value))))
  .replace(/\+/gu, "-").replace(/\//gu, "_").replace(/=+$/u, "");

/** Runs the page's script in this test's document with [hash] as the fragment. */
function open(hash: string) {
  const html = hostedPaymentFormHtml("n0nce");
  const script = /<script nonce="n0nce">([\s\S]*)<\/script>/u.exec(html)![1];
  document.body.innerHTML = `<p id="status">${hostedPaymentCopy.opening}</p>`;
  window.history.replaceState(null, "", `/pay/continue#${hash}`);
  const submit = vi.spyOn(HTMLFormElement.prototype, "submit").mockImplementation(() => undefined);
  new Function(script)();
  return {submit, form: document.querySelector("form"), status: document.getElementById("status")!.textContent};
}

describe("hosted payment form page", () => {
  afterEach(() => {document.body.innerHTML = "";});

  it("posts the fields to the provider's page and drops the fragment", () => {
    const {submit, form} = open(fragment({type: "formPost", url: esewa,
      fields: {amount: "100", product_code: "EPAYTEST", signature: "s+/="}}));
    expect(submit).toHaveBeenCalledOnce();
    expect(form?.method).toBe("post");
    expect(form?.action).toBe(esewa);
    expect(Object.fromEntries(new FormData(form!))).toEqual({amount: "100", product_code: "EPAYTEST", signature: "s+/="});
    expect(window.location.hash).toBe("");
  });

  it.each([
    ["another host", {type: "formPost", url: "https://epay.esewa.com.np.evil.test/", fields: {}}],
    ["plain http", {type: "formPost", url: "http://epay.esewa.com.np/form", fields: {}}],
    ["a redirect", {type: "redirect", url: esewa}],
    ["a bad field name", {type: "formPost", url: esewa, fields: {"1amount": "100"}}],
    ["a non-string field", {type: "formPost", url: esewa, fields: {amount: 100}}],
    ["an extra key", {type: "formPost", url: esewa, fields: {}, next: "x"}],
  ])("refuses %s", (_, action) => {
    const {submit, form, status} = open(fragment(action));
    expect(submit).not.toHaveBeenCalled();
    expect(form).toBeNull();
    expect(status).toBe(hostedPaymentCopy.invalid);
  });

  it("refuses a fragment that is not an action", () => {
    expect(open("not-base64!").status).toBe(hostedPaymentCopy.invalid);
    expect(open("").status).toBe(hostedPaymentCopy.invalid);
  });

  it("is private, unindexed and runs only its own script", () => {
    const response = hostedPaymentFormResponse("abc");
    expect(response.headers.get("Cache-Control")).toBe("private, no-store");
    expect(response.headers.get("X-Robots-Tag")).toBe("noindex, nofollow");
    expect(response.headers.get("Referrer-Policy")).toBe("no-referrer");
    expect(response.headers.get("Content-Security-Policy")).toContain("script-src 'nonce-abc'");
  });
});
