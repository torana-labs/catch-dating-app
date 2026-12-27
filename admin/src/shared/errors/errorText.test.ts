import {describe, expect, it} from "vitest";
import {errorText} from "./errorText";

const refused = (code: string, message: string) => Object.assign(new Error(message), {code});

describe("errorText", () => {
  it("says why the server refused, record words included", () => {
    expect(errorText(refused("functions/failed-precondition", "This revision changed. Load it again."), "Try again."))
      .toBe("This revision changed. Load it again.");
    expect(errorText(new Error("  Add a reason first. "), "Try again.")).toBe("Add a reason first.");
    expect(errorText({message: "The bill is already paid."}, "Try again.")).toBe("The bill is already paid.");
  });

  it("falls back for a crash, a code, a bare status word and anything without words", () => {
    for (const error of [refused("functions/internal", "It broke in two."), refused("functions/unknown", "who knows this"),
      refused("auth/network-request-failed", "Firebase: Error (auth/network-request-failed)."),
      refused("functions/unavailable", "unavailable"), new TypeError("Failed to fetch"),
      new TypeError("Cannot read properties of undefined"), new Error(""), new Error("internal"), {message: 4}, "odd words", null, undefined]) {
      expect(errorText(error, "Try again.")).toBe("Try again.");
    }
  });
});
