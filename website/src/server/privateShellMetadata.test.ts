import {expect, it} from "vitest";
import {isPrivateShellPath, privateShellFamily, privateShellHead, privateShellSurface} from "./privateShellMetadata";
import {brand} from "@catch/brand";

const origin = brand.web.origin.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&");

it("treats only the shell route itself as the terminal rewrite target", () => {
  expect(isPrivateShellPath("/private-shell")).toBe(true);
  expect(isPrivateShellPath("/private-shell/")).toBe(true);
  for (const path of ["/", "/f/token/", "/private-shell-x/", "/private-shell/f/", "/host/"]) {
    expect(isPrivateShellPath(path)).toBe(false);
  }
});

it("maps credential routes to a public family enum only", () => {
  expect(privateShellFamily("/f/secret-token/")).toBe("f");
  expect(privateShellFamily("/rsvp/abc/")).toBe("rsvp");
  for (const family of ["itinerary", "ids", "hotel", "trip", "runsheet", "hampers", "family"]) {
    expect(privateShellFamily(`/${family}/signed.token/`)).toBe(family);
  }
  expect(privateShellFamily("/offer/")).toBe("offer");
  expect(privateShellFamily("/offer/abc/")).toBeNull();
  expect(privateShellFamily("/account/")).toBe("account");
  expect(privateShellFamily("/account")).toBe("account");
  expect(privateShellFamily("/account/plans/")).toBeNull();
  expect(privateShellFamily("/private-shell/")).toBeNull();
  // The billing portal is the private shell's; the host landing and its pages stay public.
  expect(privateShellFamily("/host/billing/")).toBe("host");
  expect(privateShellFamily("/host/billing")).toBe("host");
  for (const path of ["/host/", "/host", "/host/run-clubs/", "/host/billing/plans/"]) expect(privateShellFamily(path)).toBeNull();
  // So are the connected agents, as their own family, and the agent consent page.
  expect(privateShellFamily("/host/agents/")).toBe("host-agents");
  expect(privateShellFamily("/host/agents")).toBe("host-agents");
  for (const path of ["/host/events/review/", "/host/events/review"]) expect(privateShellFamily(path)).toBe("event-review");
  for (const path of ["/host/events/", "/event-review/", "/host/events/review/x/"]) expect(privateShellFamily(path)).toBeNull();
  expect(privateShellFamily("/agents/connect")).toBe("agents");
  expect(privateShellFamily("/agents/connect/")).toBe("agents");
  for (const path of ["/host-agents/", "/host/agents/x/", "/agents/", "/agents/connect/x/"]) expect(privateShellFamily(path)).toBeNull();
  // The walkthrough manage link is the shell's; nothing else under /start/ is.
  expect(privateShellFamily("/start/walkthrough/manage")).toBe("start");
  expect(privateShellFamily("/start/walkthrough/manage/")).toBe("start");
  for (const path of ["/start/", "/start/walkthrough/", "/start/walkthrough/manage/x/"]) expect(privateShellFamily(path)).toBeNull();
});

it("writes family metadata and falls back to the bare title for unknown families", () => {
  const form = privateShellHead("f");
  expect(form.startsWith(`<title>Organizer form | ${brand.name}</title><meta name="description" content="Complete a secure organizer form in your browser without downloading an app."><link rel="canonical" href="${brand.web.origin}/f/">`)).toBe(true);
  expect(form).toMatch(new RegExp(`<meta property="og:image" content="${origin}/assets/og/form\\.png\\?v=[0-9a-f]{12}">`));
  expect(form).toContain('<meta name="twitter:card" content="summary_large_image">');
  expect(privateShellHead("rsvp")).toMatch(new RegExp(`og:image" content="${origin}/assets/og/default\\.png`));
  // Every programme link shares one family title; no token or guest detail enters it.
  expect(privateShellHead("hotel")).toBe(privateShellHead("trip"));
  expect(privateShellHead("hotel").startsWith(`<title>Your wedding link | ${brand.name}</title>`)).toBe(true);
  expect(privateShellHead("host").startsWith(`<title>Billing | ${brand.name}</title>`)).toBe(true);
  expect(privateShellHead("host-agents").startsWith(`<title>Connected agents | ${brand.name}</title>`)).toBe(true);
  expect(privateShellHead("agents").startsWith(`<title>Connect an agent | ${brand.name}</title>`)).toBe(true);
  expect(privateShellHead(null)).toBe(`<title>${brand.name}</title>`);
  expect(privateShellHead("constructor")).toBe(`<title>${brand.name}</title>`);
});

it("finds the family whether Next proxies the shell rewrite or performs it internally", () => {
  const surface = (url: string) => privateShellSurface(new URL(url, brand.web.origin));
  // Self-proxied rewrite: the shell URL carries the family enum.
  expect(surface("/private-shell/?surface=f")).toBe("f");
  expect(surface("/private-shell?surface=offer")).toBe("offer");
  // Internal rewrite (Cloud Run): the handler sees the visitor's original URL.
  expect(surface("/f/__catch_public_form_route_probe__/")).toBe("f");
  expect(surface("/booking/event/?razorpay_payment_id=pay_x")).toBe("booking");
  expect(surface("/agents/connect?connect=synthetic-request")).toBe("agents");
  expect(surface("/private-shell?surface=host-agents")).toBe("host-agents");
  expect(surface("/host/events/review?eventId=synthetic-event")).toBe("event-review");
  // Unknown hosts on public paths, and forged values, keep the bare shell.
  expect(surface("/organizers/club/")).toBeNull();
  expect(surface("/private-shell/")).toBeNull();
  expect(surface("/f/token/?surface=constructor")).toBeNull();
  expect(surface("/f/token/?surface=")).toBeNull();
});
