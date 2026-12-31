import {expect, it} from "vitest";
import {guestErrorText} from "./guestErrorText";

const copy = {invalidPhone: "phone", invalidCode: "code", verificationExpired: "expired",
  tooManyRequests: "wait", unavailable: "unavailable", generic: "generic"};
const failed = (code: string, message = "internal") => Object.assign(new Error(message), {code});

it("gives the server's own reason when it was written for people", () => {
  for (const [code, message] of [
    ["functions/failed-precondition", "Finish or cancel the current checkout before registering."],
    ["functions/permission-denied", "We could not match this verified number to the host's guest list."],
    ["functions/not-found", "Event not found."],
  ] as const) expect(guestErrorText(failed(code, message), copy)).toBe(message);
});

it("keeps the page's words when the server's are for engineers", () => {
  expect(guestErrorText(failed("functions/failed-precondition", "Guest roster and seat authority disagree."), copy))
    .toBe("unavailable");
  expect(guestErrorText(failed("functions/internal", "The server fell over."), copy)).toBe("generic");
  expect(guestErrorText(new TypeError("Failed to fetch"), copy)).toBe("generic");
});

it("tells the ways a phone code fails apart", () => {
  expect(guestErrorText(failed("auth/invalid-phone-number"), copy)).toBe("phone");
  expect(guestErrorText(failed("auth/invalid-verification-code"), copy)).toBe("code");
  expect(guestErrorText(failed("auth/code-expired"), copy)).toBe("expired");
  expect(guestErrorText(failed("auth/too-many-requests"), copy)).toBe("wait");
  expect(guestErrorText(failed("functions/resource-exhausted", "Slow down."), copy)).toBe("wait");
});
