import assert from "node:assert/strict";
import test from "node:test";
import {isOrganizerPaymentLink, organizerPaymentLink} from "./paymentLink";

test("a canonical public HTTPS payment page is accepted", () => {
  for (const link of ["https://pay.example.com/riverside-club",
    "https://example.org/p/abc?amount=500",
    "https://pages.example.co.in/"]) {
    assert.equal(organizerPaymentLink(link), link);
  }
});

test("anything else is refused, never fetched", () => {
  for (const link of [null, 42, "", "http://pay.example.com/a",
    "https://user:pw@pay.example.com/a", "https://pay.example.com/a#x",
    "https://pay.example.com:8443/a", "https://203.0.113.7/a",
    "https://[2001:db8::1]/a", "https://localhost/a",
    "https://pay.localhost/a", "https://intranet/a",
    "https://PAY.example.com/a", "https://pay.example.com",
    "upi://pay?pa=someone@bank", `https://e.com/${"a".repeat(2048)}`]) {
    assert.equal(isOrganizerPaymentLink(link), false, String(link));
  }
});
