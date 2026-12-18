import {describe, expect, it} from "vitest";
import {identityKey, identityKeys} from "./identity";

describe("identityKey", () => {
  it("normalises endpoints", () => {
    expect(identityKey("instagram", "@Example.Club"))
      .toBe("instagram:example.club");
    expect(identityKey("email", "Hello@Example.com"))
      .toBe("email:hello@example.com");
    expect(identityKey(
      "website", "https://www.example.com/events"))
      .toBe("website:example.com");
    expect(identityKey("phone", "98765 43210"))
      .toBe("phone:+919876543210");
    expect(identityKey("email", "not-an-email")).toBeNull();
  });

  it("dedupes keys", () => {
    expect(identityKeys([
      {
        kind: "instagram",
        value: "@example.club",
        verificationStatus: "unverified",
      },
      {
        kind: "instagram",
        value: "example.club",
        verificationStatus: "verified",
      },
    ])).toEqual(["instagram:example.club"]);
  });
});
