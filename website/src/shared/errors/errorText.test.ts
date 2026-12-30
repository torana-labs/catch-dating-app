import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {describe, expect, it} from "vitest";
import {errorText, INTERNAL_WORDS} from "./errorText";

const refused = (code: string, message: string) => Object.assign(new Error(message), {code});

describe("errorText", () => {
  it("says why the server refused", () => {
    expect(errorText(refused("functions/failed-precondition", "This form is closed."), "Try again.")).toBe("This form is closed.");
    expect(errorText(new Error("Add your phone number."), "Try again.")).toBe("Add your phone number.");
  });

  it("never shows a crash, a sign-in service's words or our own records", () => {
    for (const error of [refused("functions/internal", "internal"), refused("functions/internal", "It broke."),
      refused("auth/quota-exceeded", "Quota exceeded."), refused("functions/invalid-argument", "must have required property 'name'"),
      refused("functions/failed-precondition", "Guest seat identity needs reconciliation."),
      refused("functions/failed-precondition", "A valid formId is required."), new TypeError("Failed to fetch"), "odd", null]) {
      expect(errorText(error, "Try again.")).toBe("Try again.");
    }
  });

  it("leaves out the same words as the apps", () => {
    const dart = readFileSync(resolve(__dirname, "../../../../packages/platform/lib/errors/refusal_reason.dart"), "utf8");
    const [, list] = /_internalWords = RegExp\(([\s\S]*?)caseSensitive/u.exec(dart) ?? [];
    const words = [...(list ?? "").matchAll(/r'([^']*)'/gu)].map(([, part]) => part).join("");
    expect(words).toBe(`\\b(?:${INTERNAL_WORDS})\\b`);
  });
});
