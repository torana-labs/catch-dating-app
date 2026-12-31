import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {describe, expect, it} from "vitest";
import {guestErrorText, INTERNAL_WORDS, phoneCodeProblem, publicErrorText, staffErrorText} from "./errors";

const refused = (code: string, message = "internal") => Object.assign(new Error(message), {code});

describe("publicErrorText", () => {
  it("says why the server refused", () => {
    expect(publicErrorText(refused("functions/failed-precondition", "This form is closed."), "Try again.")).toBe("This form is closed.");
    expect(publicErrorText(new Error("Add your phone number."), "Try again.")).toBe("Add your phone number.");
  });

  it("never shows a crash, a sign-in service's words or our own records", () => {
    for (const error of [refused("functions/internal", "internal"), refused("functions/internal", "It broke."),
      refused("auth/quota-exceeded", "Quota exceeded."), refused("functions/invalid-argument", "must have required property 'name'"),
      refused("functions/failed-precondition", "Guest seat identity needs reconciliation."),
      refused("functions/failed-precondition", "A valid formId is required."), new TypeError("Failed to fetch"), "odd", null]) {
      expect(publicErrorText(error, "Try again.")).toBe("Try again.");
    }
  });

  it("leaves out the same words as the apps", () => {
    const dart = readFileSync(resolve(__dirname, "../../../packages/platform/lib/errors/refusal_reason.dart"), "utf8");
    const [, list] = /_internalWords = RegExp\(([\s\S]*?)caseSensitive/u.exec(dart) ?? [];
    const words = [...(list ?? "").matchAll(/r'([^']*)'/gu)].map(([, part]) => part).join("");
    expect(words).toBe(`\\b(?:${INTERNAL_WORDS})\\b`);
  });
});

describe("staffErrorText", () => {
  it("says why the server refused, record words included", () => {
    expect(staffErrorText(refused("functions/failed-precondition", "This revision changed. Load it again."), "Try again."))
      .toBe("This revision changed. Load it again.");
    expect(staffErrorText(new Error("  Add a reason first. "), "Try again.")).toBe("Add a reason first.");
    expect(staffErrorText({message: "The bill is already paid."}, "Try again.")).toBe("The bill is already paid.");
  });

  it("falls back for a crash, a code, a bare status word and anything without words", () => {
    for (const error of [refused("functions/internal", "It broke in two."), refused("functions/unknown", "who knows this"),
      refused("auth/network-request-failed", "Firebase: Error (auth/network-request-failed)."),
      refused("functions/unavailable", "unavailable"), new TypeError("Failed to fetch"),
      new TypeError("Cannot read properties of undefined"), new Error(""), new Error("internal"), {message: 4}, "odd words", null, undefined]) {
      expect(staffErrorText(error, "Try again.")).toBe("Try again.");
    }
  });
});

const copy = {invalidPhone: "phone", invalidCode: "code", verificationExpired: "expired",
  tooManyRequests: "wait", unavailable: "unavailable", generic: "generic"};

it("gives the server's own reason when it was written for people", () => {
  for (const [code, message] of [
    ["functions/failed-precondition", "Finish or cancel the current checkout before registering."],
    ["functions/permission-denied", "We could not match this verified number to the host's guest list."],
    ["functions/not-found", "Event not found."],
  ] as const) expect(guestErrorText(refused(code, message), copy)).toBe(message);
});

it("keeps the page's words when the server's are for engineers", () => {
  expect(guestErrorText(refused("functions/failed-precondition", "Guest roster and seat authority disagree."), copy))
    .toBe("unavailable");
  expect(guestErrorText(refused("functions/internal", "The server fell over."), copy)).toBe("generic");
  expect(guestErrorText(new TypeError("Failed to fetch"), copy)).toBe("generic");
});

it("tells the ways a phone code fails apart", () => {
  expect(guestErrorText(refused("auth/invalid-phone-number"), copy)).toBe("phone");
  expect(guestErrorText(refused("auth/invalid-verification-code"), copy)).toBe("code");
  expect(guestErrorText(refused("auth/code-expired"), copy)).toBe("expired");
  expect(guestErrorText(refused("auth/too-many-requests"), copy)).toBe("wait");
  expect(guestErrorText(refused("functions/resource-exhausted", "Slow down."), copy)).toBe("wait");
});

it("names a phone-code problem only for the refusals that are one", () => {
  expect(phoneCodeProblem(refused("auth/session-expired"))).toBe("verificationExpired");
  expect(phoneCodeProblem(refused("auth/internal-error"))).toBeNull();
  expect(phoneCodeProblem(null)).toBeNull();
});
