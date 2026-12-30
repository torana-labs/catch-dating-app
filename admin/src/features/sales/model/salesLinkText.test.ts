import {expect, it} from "vitest";
import {salesLinkOpensText, salesLinkText} from "./salesLinkText";

const none = {person: 0, automatic: 0, unclear: 0, beforeSent: 0, lastPersonAt: null, capped: false};

it("says whether a message carries a tracked link, and why not", () => {
  expect(salesLinkText("https://example.com/go/Ab3dEf6hIj9k", null)).toBe("At the end of the message. Opens are recorded once it's approved.");
  expect(salesLinkText(null, null)).toBe("None. Opens aren't recorded for this message.");
  expect(salesLinkText(null, "untracked_link_in_text")).toBe("None. The words already link to our site, so opens can't be recorded.");
  expect(salesLinkText(null, "too_long")).toBe("None. The message is too long to add one.");
  // A server that doesn't report links yet is not a message without one.
  expect(salesLinkText(undefined, undefined)).toBeUndefined();
});

it("never reads an automatic check as a person", () => {
  expect(salesLinkOpensText(none)).toBe("No opens recorded");
  expect(salesLinkOpensText({...none, automatic: 1})).toBe("No likely person yet · 1 likely automatic check");
  expect(salesLinkOpensText({...none, unclear: 2, beforeSent: 1})).toBe(
    "No likely person yet · 2 opens that may be automatic checks · 1 open before it was marked sent");
});

it("says someone likely opened it, never who, and when recording stopped", () => {
  const person = {...none, person: 1, lastPersonAt: "2026-12-20T09:00:00.000Z"};
  expect(salesLinkOpensText(person)).toBe("Someone likely opened it once, last on 20 Dec");
  expect(salesLinkOpensText({...person, person: 97, automatic: 3, capped: true})).toBe(
    "Someone likely opened it 97 times, last on 20 Dec · 3 likely automatic checks. Later opens weren't recorded.");
});
