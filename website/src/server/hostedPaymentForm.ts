import {hostedPaymentCopy as copy} from "@content/hostedPayment";
import {fieldName, providerPage} from "../shared/payments/nextAction";

/**
 * The page the app opens for a `formPost` next action (eSewa). A browser the
 * app opens can only be sent to an address, not told to POST, so the app
 * puts the action in this page's fragment as base64url JSON. The fragment
 * never reaches a server or a log. The script checks it against the same
 * rules as `validNextAction`, then posts the fields to the provider's page.
 * Anything else stops with a message: a link can never post anywhere but a
 * provider's own host.
 */
export function hostedPaymentFormResponse(nonce: string = crypto.randomUUID()): Response {
  return new Response(hostedPaymentFormHtml(nonce), {headers: {
    "Content-Type": "text/html; charset=utf-8",
    "Cache-Control": "private, no-store",
    "X-Robots-Tag": "noindex, nofollow",
    "Referrer-Policy": "no-referrer",
    "Content-Security-Policy":
      `default-src 'none'; script-src 'nonce-${nonce}'; style-src 'nonce-${nonce}'; base-uri 'none'; frame-ancestors 'none'`,
  }});
}

const escapeHtml = (value: string) => value.replace(/[&<>"]/gu, (character) =>
  ({"&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;"})[character]!);

export function hostedPaymentFormHtml(nonce: string): string {
  // JSON.stringify keeps the patterns and copy literal inside the script;
  // "<" is escaped so no value can close the script element.
  const literal = (value: unknown) => JSON.stringify(value).replace(/</gu, "\\u003c");
  const script = `(function () {
  var page = new RegExp(${literal(providerPage.source)}, "u");
  var name = new RegExp(${literal(fieldName.source)}, "u");
  var status = document.getElementById("status");
  function stop() { status.textContent = ${literal(copy.invalid)}; }
  try {
    var raw = location.hash.slice(1).replace(/-/g, "+").replace(/_/g, "/");
    while (raw.length % 4) raw += "=";
    var bytes = Uint8Array.from(atob(raw), function (c) { return c.charCodeAt(0); });
    var action = JSON.parse(new TextDecoder("utf-8", {fatal: true}).decode(bytes));
    var record = function (v) { return !!v && typeof v === "object" && !Array.isArray(v); };
    if (!record(action) || Object.keys(action).length !== 3 || action.type !== "formPost" ||
        typeof action.url !== "string" || action.url.length > 2048 || !page.test(action.url) ||
        !record(action.fields)) return stop();
    var names = Object.keys(action.fields);
    if (names.length > 30) return stop();
    var form = document.createElement("form");
    form.method = "POST";
    form.action = action.url;
    for (var i = 0; i < names.length; i++) {
      var value = action.fields[names[i]];
      if (!name.test(names[i]) || typeof value !== "string" || value.length > 2048) return stop();
      var input = document.createElement("input");
      input.type = "hidden";
      input.name = names[i];
      input.value = value;
      form.appendChild(input);
    }
    // Back from the provider must not post the same form again.
    history.replaceState(null, "", location.pathname);
    document.body.appendChild(form);
    form.submit();
  } catch (error) {
    stop();
  }
})();`;
  return `<!doctype html><html lang="en"><head><meta charset="utf-8">` +
    `<meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex">` +
    `<title>${escapeHtml(copy.title)}</title>` +
    `<style nonce="${nonce}">body{margin:0;padding:32px 24px;font:16px/1.5 system-ui,sans-serif;color:#16140f;background:#f5f1eb}</style>` +
    `</head><body><p id="status" role="status">${escapeHtml(copy.opening)}</p>` +
    `<script nonce="${nonce}">${script}</script></body></html>`;
}
