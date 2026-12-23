import {afterEach, describe, expect, it, vi} from "vitest";
import {eventInviteSessionId} from "./eventInviteAttribution";

afterEach(() => {
  window.sessionStorage.clear();
  vi.unstubAllGlobals();
});

describe("eventInviteSessionId", () => {
  it("makes one random id per browser session, within the 8 to 128 characters the server takes", () => {
    const first = eventInviteSessionId();
    expect(first).toMatch(/^[0-9a-f]{32}$/u);
    expect(eventInviteSessionId()).toBe(first);
    window.sessionStorage.clear();
    expect(eventInviteSessionId()).not.toBe(first);
  });

  it("keeps an id the session already has, whatever its shape", () => {
    window.sessionStorage.setItem("catch:event-invite-session:v1", "0b7c1a52-2f0e-4c1f-9a51-0d5f6f1f7c11");
    expect(eventInviteSessionId()).toBe("0b7c1a52-2f0e-4c1f-9a51-0d5f6f1f7c11");
  });

  it("sends none when the browser cannot make random values", () => {
    vi.stubGlobal("crypto", {});
    expect(eventInviteSessionId()).toBeNull();
  });
});
