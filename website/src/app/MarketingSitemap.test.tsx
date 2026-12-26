import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {HostPage} from "../features/host/ui/HostPage";
import {appLinkCopy} from "@content/appDownload";
import {hostLandingCopy} from "@content/hostLanding";
import {marketingCaptures} from "./marketingCaptures";
import {retiredMarketingDestination} from "./retiredMarketingRoutes";
import {getPageKey, pageMeta, pageMetaForWeddingsPath} from "./pageMeta";
import {brand} from "@catch/brand";
import {isPrivateEventUpdatePath} from "../shared/analytics/privateRoutes";
import {publicAdPage} from "../shared/analytics/catchMeasurement";

const redirects = [
  ["overview", "/"], ["platform", "/host/#features"], ["workflows", "/host/#how-it-works"],
  ["planners", "/host/#use-cases"], ["mixers", "/host/#use-cases"], ["clubs", "/host/#use-cases"],
  ["stack", "/host/#existing-tools"], ["directory", "/organizers/"], ["claim", "/claim/"], ["preview", "/host/"],
  ["apply", "/host/#start"],
];

afterEach(cleanup);
const renderPage = (page: React.ReactNode) => render(<QueryClientProvider client={new QueryClient()}>{page}</QueryClientProvider>);

describe("consolidated public sitemap", () => {
  it("provides every replacement section and sends hosts to the self-serve start band", () => {
    const {container} = renderPage(<HostPage captures={marketingCaptures} />);
    for (const id of ["features", "how-it-works", "use-cases", "existing-tools", "pricing", "apply", "start"]) expect(container.querySelector(`#${id}`)).toBeTruthy();
    // The retired pilot application stays gone: the page's one form is "Text me the link" in the start band.
    expect([...container.querySelectorAll("form")].map((form) => [form.closest("#start") !== null, form.getAttribute("aria-label")]))
      .toEqual([[true, appLinkCopy.submit]]);
    const starts = screen.getAllByRole("link", {name: hostLandingCopy.sections.start});
    expect(starts.length).toBeGreaterThan(0);
    // The page's own buttons stay on the page; the host footer's link opens the start page.
    for (const link of starts) expect(["#start", "/host/start/"]).toContain(link.getAttribute("href"));
    expect(starts.filter((link) => link.getAttribute("href") === "#start").length).toBeGreaterThan(0);
  });
  it("retires the pilot application: Catch Host's trial starts in the app, from the start band", () => {
    for (const pathname of ["/host/apply", "/host/apply/"]) expect(getPageKey(pathname)).toBe("not_found");
    expect(retiredMarketingDestination({pathname: "/host/apply/", search: "?utm_source=partner", hash: ""})).toBe("/host/?utm_source=partner#start");
  });
  it("routes Catch for weddings and its application under one page key; the landing is indexed, the application is not", () => {
    for (const pathname of ["/weddings", "/weddings/", "/weddings/apply", "/weddings/apply/"]) expect(getPageKey(pathname)).toBe("weddings");
    expect(pageMeta.weddings.canonicalPath).toBe("/weddings/");
    expect(pageMeta.weddings.robots).toBeUndefined();
    expect(pageMetaForWeddingsPath("/weddings/apply")?.canonicalPath).toBe("/weddings/apply/");
    expect(pageMetaForWeddingsPath("/weddings/apply/")?.robots).toBe("noindex, follow");
    expect(pageMetaForWeddingsPath("/weddings/")).toBeNull();
    expect(getPageKey("/weddings/unknown/")).toBe("not_found");
  });
  it("matches every Hosting retirement redirect and preserves attribution and claim lookup", () => {
    for (const [slug, destination] of redirects) {
      for (const suffix of ["", "/", "/old-section"]) {
        const result = retiredMarketingDestination({pathname: `/host/${slug}${suffix}`, search: "?listing=real-id&utm_source=partner", hash: "#obsolete"});
        const target = new URL(destination, brand.web.origin);
        expect(result).toBe(`${target.pathname}?listing=real-id&utm_source=partner${target.hash}`);
      }
    }
    expect(retiredMarketingDestination({pathname: "/host/", search: "?utm_source=old", hash: "#founding-hosts"})).toBe("/host/?utm_source=old#start");
    expect(retiredMarketingDestination({pathname: "/delhi/", search: "?utm_source=old", hash: ""})).toBe("/delhi-ncr/?utm_source=old");
    expect(retiredMarketingDestination({pathname: "/bangalore", search: "", hash: ""})).toBe("/bengaluru/");
    expect(retiredMarketingDestination({pathname: "/mumbai/", search: "", hash: ""})).toBeNull();
    expect(retiredMarketingDestination({pathname: "/host/", search: "", hash: "#features?utm_source=partner&listing=real-id"}))
      .toBe("/host/?utm_source=partner&listing=real-id#features");
    expect(retiredMarketingDestination({pathname: "/host/", search: "?utm_source=partner", hash: "#features"})).toBeNull();
    expect(getPageKey("/host/unknown/")).toBe("not_found");
  });
  it("sends the #1983 product paths straight to their final pages, as Hosting does, keeping the query", () => {
    for (const [slug, destination] of [
      ["night", "/product/the-room/"], ["door", "/product/running-the-event/"], ["bookings", "/product/bookings-and-memberships/"],
      ["messages", "/product/messages-and-growth/"], ["guests", "/product/guest-records/"], ["reports", "/product/reports-and-payouts/"],
    ]) {
      for (const suffix of ["", "/", "/old-section"]) {
        expect(retiredMarketingDestination({pathname: `/product/${slug}${suffix}`, search: "?utm_source=partner", hash: "#rehearsal"}))
          .toBe(`${destination}?utm_source=partner`);
      }
    }
    for (const pathname of ["/product/the-room/", "/product/running-the-event/", "/product/bookings-and-memberships/", "/product/messages-and-growth/",
      "/product/guest-records/", "/product/reports-and-payouts/", "/product/your-page/", "/product/forms/", "/product/constructor/"]) {
      expect(retiredMarketingDestination({pathname, search: "", hash: ""}), pathname).toBeNull();
    }
  });
  it("routes the programme's token links under one noindex page key", () => {
    for (const pathname of ["/itinerary/t.s/", "/ids/t.s/", "/hotel/t.s/", "/trip/t.s/", "/runsheet/t.s/", "/hampers/t.s/", "/family/t.s/"]) {
      expect(getPageKey(pathname)).toBe("programme_link");
      expect(retiredMarketingDestination({pathname, search: "", hash: ""})).toBeNull();
    }
    expect(pageMeta.programme_link.robots).toBe("noindex, follow");
    expect(getPageKey("/hotels/")).toBe("not_found");
  });
  it("routes the city-by-format and new-to-the-city pages under their own page key, before the playbook pages", () => {
    expect(getPageKey("/mumbai/run-clubs/")).toBe("discovery");
    expect(getPageKey("/new-to-mumbai/")).toBe("discovery");
    expect(getPageKey("/mumbai/")).toBe("visitor_discovery");
    expect(getPageKey("/mumbai/not-a-format/")).toBe("not_found");
    expect(getPageKey("/new-to-atlantis/")).toBe("not_found");
  });
  it("serves the signed-in account page under its own noindex page key", () => {
    expect(getPageKey("/account/")).toBe("account");
    expect(getPageKey("/account")).toBe("account");
    expect(retiredMarketingDestination({pathname: "/account/", search: "", hash: "#following"})).toBeNull();
    expect(pageMeta.account.robots).toBe("noindex, follow");
    expect(getPageKey("/accounts/")).toBe("not_found");
  });
  it("serves the host billing portal under its own private page key, not the host landing", () => {
    expect(getPageKey("/host/billing/")).toBe("host_billing");
    expect(getPageKey("/host/billing")).toBe("host_billing");
    expect(getPageKey("/host/")).toBe("host");
    expect(pageMeta.host_billing.robots).toBe("noindex, follow");
  });
  it("serves the agent consent page and the connected agents under their own private page keys", () => {
    for (const path of ["/agents/connect/", "/agents/connect"]) expect(getPageKey(path)).toBe("agent_connect");
    for (const path of ["/host/agents/", "/host/agents"]) expect(getPageKey(path)).toBe("host_agents");
    for (const path of ["/agents/", "/agents/connect/x/", "/host/agents/x/"]) expect(getPageKey(path)).toBe("not_found");
    expect(pageMeta.agent_connect.robots).toBe("noindex, follow");
    expect(pageMeta.host_agents.robots).toBe("noindex, follow");
    for (const path of ["/host/events/review/", "/host/events/review"]) expect(getPageKey(path)).toBe("event_review");
    for (const path of ["/host/events/", "/host/events/review/x/"]) expect(getPageKey(path)).toBe("not_found");
    expect(pageMeta.event_review.robots).toBe("noindex, follow");
    expect(retiredMarketingDestination({pathname: "/host/events/review", search: "?eventId=synthetic-event", hash: ""})).toBeNull();
    expect(retiredMarketingDestination({pathname: "/agents/connect", search: "?connect=synthetic-request", hash: ""})).toBeNull();
    expect(retiredMarketingDestination({pathname: "/host/agents/", search: "", hash: ""})).toBeNull();
  });
  it("serves the walkthrough manage link under its own private page key", () => {
    expect(getPageKey("/start/walkthrough/manage/")).toBe("walkthrough_manage");
    expect(getPageKey("/start/walkthrough/manage")).toBe("walkthrough_manage");
    expect(getPageKey("/start/")).toBe("not_found");
    expect(pageMeta.walkthrough_manage.robots).toBe("noindex, follow");
    expect(retiredMarketingDestination({pathname: "/start/walkthrough/manage", search: "?booking=wt-x", hash: "#t=private"})).toBeNull();
    // The link names the booking and carries its token: no analytics, error reports or ad tags.
    for (const path of ["/start/walkthrough/manage", "/start/walkthrough/manage/"]) {
      expect(isPrivateEventUpdatePath(path)).toBe(true);
      expect(publicAdPage(path)).toBeNull();
    }
  });
  it("serves a renewal reminder's app link under its own private page key", () => {
    expect(getPageKey("/app/memberships")).toBe("app_memberships");
    expect(getPageKey("/app/memberships/")).toBe("app_memberships");
    // The app page (/app/) is its own playbook page; nothing deeper is a page.
    expect(getPageKey("/app/")).toBe("playbook");
    expect(getPageKey("/app/memberships/hm_x/")).toBe("not_found");
    expect(pageMeta.app_memberships.robots).toBe("noindex, follow");
    expect(retiredMarketingDestination({pathname: "/app/memberships", search: "?m=hm_x", hash: ""})).toBeNull();
    // The link names the membership: no analytics, error reports or ad tags.
    for (const path of ["/app/memberships", "/app/memberships/"]) {
      expect(isPrivateEventUpdatePath(path)).toBe(true);
      expect(publicAdPage(path)).toBeNull();
    }
  });
  it("serves the page for a link that didn't open, kept out of search and analytics", () => {
    for (const path of ["/link-unavailable/", "/link-unavailable"]) {
      expect(getPageKey(path)).toBe("link_unavailable");
      expect(isPrivateEventUpdatePath(path)).toBe(true);
      expect(publicAdPage(path)).toBeNull();
    }
    expect(getPageKey("/link-unavailable/x/")).toBe("not_found");
    expect(pageMeta.link_unavailable.robots).toBe("noindex, follow");
  });
  it("leaves credential-bearing transactional paths and canonical profiles untouched", () => {
    for (const pathname of ["/booking/event", "/offer", "/invite/token", "/f/form", "/rsvp/token", "/join/runtime", "/event-update/link", "/demo/invitation", "/rehearse/id", "/organizers/moonmoth/", "/events/id", "/claim/real-id"]) {
      expect(retiredMarketingDestination({pathname, search: "?token=private", hash: "#credential"})).toBeNull();
    }
  });
});
