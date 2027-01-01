import {brand} from "@catch/brand";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {renderToString} from "react-dom/server";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {PublicSiteFooter, PublicSiteHeader} from "../../../shared/site";
import {publicSiteCopy} from "../../../content/site";
import {claimedOrganizerPage, emptyCalendarOrganizerPage, generatedOrganizerPage, organizerPageReadAt} from
  "../../../stories/fixtures/organizerPages";
import type {OrganizerPageRecord} from "../../organizers/model/organizerPage";
import {mainSiteHref} from "../model/mainSite";
import {OwnDomainShell} from "./OwnDomainChrome";
import {OwnDomainNotice} from "./OwnDomainNotice";
import {OwnDomainPage} from "./OwnDomainPage";

const origin = "https://www.example-events.test";
const network = {fetch: vi.fn(), beacon: vi.fn(), xhr: vi.fn()};

beforeEach(() => {
  vi.stubGlobal("fetch", network.fetch);
  vi.stubGlobal("XMLHttpRequest", network.xhr);
  Object.defineProperty(navigator, "sendBeacon", {configurable: true, value: network.beacon});
});
afterEach(() => {cleanup(); vi.unstubAllGlobals();});

const page = (record: OrganizerPageRecord, open = vi.fn()) =>
  <OwnDomainPage open={open} origin={origin} page={record} readAt={organizerPageReadAt} />;
const hrefs = (container: HTMLElement) => [...container.querySelectorAll("a")].map((link) => link.getAttribute("href") ?? "");
/** Each link's words and where it leads. */
const linkList = (container: HTMLElement) => [...container.querySelectorAll("a")]
  .map((link) => [link.textContent, mainSiteHref(link.getAttribute("href") ?? "")]);

describe("the organizer page on the organizer's own address", () => {
  it.each([["claimed", claimedOrganizerPage], ["unclaimed", generatedOrganizerPage], ["empty", emptyCalendarOrganizerPage]])(
    "makes every link on a %s page whole, on the page and in its chrome", (_, record) => {
      const {container} = render(page(record));
      const links = hrefs(container);
      expect(links.length).toBeGreaterThan(20);
      for (const href of links) expect(href).toMatch(/^https:\/\//u);
      // Nothing else on the page can post or load from this address's own paths.
      expect(container.querySelector("form, iframe")).toBeNull();
    }, 20_000);

  it("opens events and the claim on the main site and leaves the organizer's links as written", () => {
    const {container} = render(page(claimedOrganizerPage));
    expect(screen.getByRole("link", {name: /Next up/u}).getAttribute("href")).toBe(`${brand.web.origin}/events/lantern-sun-1/`);
    const events = [...container.querySelectorAll("#events a")].map((link) => link.getAttribute("href"));
    expect(events).toContain("https://luma.com/lantern-lantern-night-14");
    const written = claimedOrganizerPage.links.map((link) => link.url);
    expect(hrefs(container).filter((href) => written.includes(href)).length).toBeGreaterThan(0);
    cleanup();
    render(page(generatedOrganizerPage));
    for (const claim of screen.getAllByRole("link", {name: "Claim this page"})) {
      expect(claim.getAttribute("href")).toBe(`${brand.web.origin}/claim/harbour-line-run-club/`);
    }
  }, 20_000);

  it("offers one report link at the foot, to the main site's form with this organizer filled in", () => {
    render(page(claimedOrganizerPage));
    const report = within(screen.getByRole("main")).getAllByRole("link").filter((link) =>
      link.getAttribute("href")?.includes("/listings/request/"));
    expect(report.map((link) => [link.textContent, link.getAttribute("href")])).toEqual([
      ["Report this page", `${brand.web.origin}/listings/request/?organizer=${claimedOrganizerPage.organizerId}`]]);
  });

  it("hands Follow and Write a review to the organizer's page on the main site", () => {
    const open = vi.fn();
    const writable = {...claimedOrganizerPage, capabilities: {...claimedOrganizerPage.capabilities,
      supply: generatedOrganizerPage.capabilities.supply}};
    render(page(writable, open));
    fireEvent.click(screen.getByRole("button", {name: "Follow"}));
    fireEvent.click(screen.getByRole("button", {name: "Write a review"}));
    const main = `${brand.web.origin}${claimedOrganizerPage.path}`;
    expect(open.mock.calls).toEqual([[`${main}#follow`], [`${main}#reviews`]]);
    expect(screen.queryByLabelText(/Mobile number/u)).toBeNull();
  });

  it("shares this address, in place", async () => {
    const writeText = vi.fn(async () => undefined);
    Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText}});
    render(page(claimedOrganizerPage));
    fireEvent.click(screen.getByRole("button", {name: "Share"}));
    expect(screen.getByText("www.example-events.test")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Copy link"}));
    await waitFor(() => expect(screen.getByRole("button", {name: "Copied"})).toBeTruthy());
    expect(writeText).toHaveBeenCalledWith(`${origin}/`);
  });

  it("draws the same page in the browser as on the server, and calls nothing", async () => {
    const errors = vi.spyOn(console, "error").mockImplementation(() => undefined);
    const container = document.createElement("div");
    document.body.append(container);
    const scripts = document.querySelectorAll("script").length;
    // The server knows it as /site/<hostname>; the browser is at another address altogether.
    window.history.replaceState(null, "", "/");
    container.innerHTML = renderToString(page(claimedOrganizerPage));
    const drawn = hrefs(container);
    render(page(claimedOrganizerPage), {container, hydrate: true});
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(errors).not.toHaveBeenCalled();
    expect(hrefs(container)).toEqual(drawn);
    for (const call of Object.values(network)) expect(call).not.toHaveBeenCalled();
    expect(document.querySelectorAll("script")).toHaveLength(scripts);
    expect(container.querySelectorAll("script")).toHaveLength(0);
    container.remove();
  }, 20_000);
});

describe("the header and footer", () => {
  it("carry the public site's links and words, less Privacy choices", () => {
    const site = render(<><PublicSiteHeader /><PublicSiteFooter /></>);
    const expected = linkList(site.container);
    expect(site.getByRole("button", {name: publicSiteCopy.privacyChoices})).toBeTruthy();
    cleanup();
    const own = render(<OwnDomainShell id="top" />);
    // The public site draws Sign in from its account provider, which this header links to instead.
    const signIn = ["Sign in", `${brand.web.origin}/account/`];
    expect(linkList(own.container).filter(([label]) => label !== "Sign in")).toEqual(expected);
    expect(linkList(own.container)).toContainEqual(signIn);
    expect(own.queryByRole("button", {name: publicSiteCopy.privacyChoices})).toBeNull();
  }, 20_000);
});

describe("an address with no page", () => {
  it.each(["missing", "failed"] as const)("says so with whole links only (%s)", (kind) => {
    const {container} = render(<OwnDomainNotice kind={kind} />);
    expect(screen.getByRole("heading", {level: 1})).toBeTruthy();
    for (const href of hrefs(container)) expect(href).toMatch(/^https:\/\//u);
    expect(network.fetch).not.toHaveBeenCalled();
  });
});
