import {brand} from "@catch/brand";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {eventInviteToken, openedEventInvite} from "./eventInviteAttribution";
import {eventInviteCaptureScript} from "./eventInviteCapture";

// Ad tags load only on the production site, so these pages are on it.
(globalThis as unknown as {jsdom: {reconfigure: (options: {url: string}) => void}}).jsdom.reconfigure({url: `${brand.web.origin}/`});

const token = "Ab3dEf6hIj9k";
const page = "/events/synthetic-run/";

/** Opens an address in this tab the way a browser does: the first script runs before anything else. */
function open(address: string) {
  delete window.catchEventInvite;
  window.history.replaceState(null, "", address);
  window.eval(eventInviteCaptureScript);
  return `${window.location.pathname}${window.location.search}${window.location.hash}`;
}

beforeEach(() => {
  vi.unstubAllGlobals();
  window.sessionStorage.clear();
  window.localStorage.clear();
  document.querySelectorAll("script").forEach((script) => script.remove());
});

describe("the first script on the page", () => {
  it("takes an invitation out of the address and keeps it for the page it opened", () => {
    expect(open(`${page}#i=${token}`)).toBe(page);
    expect(eventInviteToken()).toBe(token);
    // Reloading the clean address, or coming back to it, still has it.
    expect(open(page)).toBe(page);
    expect(eventInviteToken()).toBe(token);
    // Another event in the same tab doesn't.
    open("/events/another-run/");
    expect(eventInviteToken()).toBeNull();
    expect(openedEventInvite()).toBe(true);
  });

  it("still reads the older address, and leaves the rest of it alone", () => {
    expect(open(`${page}?invite=code-1&il=${token}#tickets`)).toBe(`${page}?invite=code-1#tickets`);
    expect(eventInviteToken()).toBe(token);
    expect(open("/join/runtime-1?il=v2_older_token")).toBe("/join/runtime-1");
    expect(eventInviteToken()).toBe("v2_older_token");
  });

  it("does nothing to an address with no invitation", () => {
    for (const address of [page, `${page}#tickets`, "/explore/?city=pune", "/offer/#i-am-not-an-invitation"]) {
      expect(open(address)).toBe(address);
    }
    expect(eventInviteToken()).toBeNull();
    expect(openedEventInvite()).toBe(false);
  });

  it("clears an address it cannot read, and keeps nothing from it", () => {
    for (const address of [`${page}#i=%E0%A4%A`, `${page}#i=`, `${page}?il=`, `${page}#i=${"a".repeat(181)}`]) {
      expect(open(address)).toBe(page);
      expect(eventInviteToken()).toBeNull();
    }
  });

  it("keeps the invitation until a reload where the browser refuses storage", () => {
    vi.stubGlobal("sessionStorage", {getItem: () => {throw new Error("denied");}, setItem: () => {throw new Error("denied");}});
    expect(open(`${page}#i=${token}`)).toBe(page);
    expect(eventInviteToken()).toBe(token);
    expect(openedEventInvite()).toBe(true);
  });

  it("reads an invitation pasted over the page it is for", () => {
    open(page);
    window.location.hash = `#i=${token}`;
    window.dispatchEvent(new Event("hashchange"));
    expect(window.location.hash).toBe("");
    expect(eventInviteToken()).toBe(token);
  });
});

describe("ad tags and invitations", () => {
  type TagGlobals = {catchTagLayer?: ArrayLike<unknown>[]; fbq?: {queue: ArrayLike<unknown>[]}; dataLayer?: unknown[]};
  const globals = window as unknown as TagGlobals;

  /** Everything a tag was asked to load or send, after a visitor who allowed marketing opens `address`. */
  async function tagTraffic(address: string) {
    expect(new URL(brand.web.origin).hostname).toBe(window.location.hostname);
    delete globals.catchTagLayer;
    delete globals.fbq;
    delete globals.dataLayer;
    document.querySelectorAll("script").forEach((script) => script.remove());
    open(address);
    vi.resetModules();
    const analytics = await import("./analytics/analytics");
    analytics.setMarketingConsent("accepted");
    analytics.trackPageView("event_detail");
    return {
      scripts: Array.from(document.querySelectorAll("script")).map((script) => script.src),
      everything: JSON.stringify([document.head.innerHTML, document.cookie, globals.dataLayer,
        (globals.catchTagLayer ?? []).map((entry) => Array.from(entry)), ((globals as TagGlobals).fbq?.queue ?? []).map((entry) => Array.from(entry)),
        {...window.localStorage}]),
    };
  }

  it("loads tags on an event page, but not when an invitation opened it", async () => {
    expect((await tagTraffic(page)).scripts.length).toBeGreaterThan(0);
    for (const address of [`${page}#i=${token}`, `${page}?il=${token}`, page]) {
      const {scripts, everything} = await tagTraffic(address);
      expect(scripts).toEqual([]);
      expect(everything).not.toContain(token);
    }
  });

  it("never puts the invitation in what a tag sends from the pages that follow", async () => {
    await tagTraffic(`${page}#i=${token}`);
    const {scripts, everything} = await tagTraffic("/explore/");
    expect(scripts.length).toBeGreaterThan(0);
    expect(everything).not.toContain(token);
  });
});
