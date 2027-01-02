import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {brand} from "@catch/brand";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {
  claimedOrganizerPage,
  emptyCalendarOrganizerPage,
  generatedOrganizerPage,
  noReviewsOrganizerPage,
  organizerPageReadAt,
  organizerStoryListing,
} from "../../../../stories/fixtures/organizerPages";
import {ownerViewFixture, ownerViewStoryBackends} from "../../../../stories/fixtures/ownerView";
import {HostListingPage} from "../HostListingPage";
import type {OrganizerPageRecord} from "../../model/organizerPage";
import type {HostListing} from "../../model/types";
import {guestAppActionLabel} from "../../../../content/site";

vi.mock("../../../../shared/analytics/analytics", () => ({holdAdTagsForPrivateSurface: () => () => undefined, trackMarketingEvent: vi.fn(), getMarketingConsent: () => null, openMarketingConsentPreferences: vi.fn(),
  marketingConsentChangedEvent: "catch:marketing-consent-changed"}));
vi.mock("../../model/analytics", () => ({trackOrganizerAnalytics: vi.fn(), observeOrganizerPageView: vi.fn(() => () => undefined)}));
vi.mock("../../model/observeOrganizerProviders", () => ({observeOrganizerProviders: vi.fn(() => () => undefined)}));

afterEach(cleanup);
// jsdom does no layout, so it has no scrollIntoView.
const scrolled = vi.fn();
HTMLElement.prototype.scrollIntoView = scrolled;

function renderPage(page: OrganizerPageRecord, listing: HostListing = organizerStoryListing(page),
  props: Partial<Parameters<typeof HostListingPage>[0]> = {}) {
  return render(
    <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
      <HostListingPage listing={listing} page={page} readAt={organizerPageReadAt} {...props} />
    </QueryClientProvider>,
  );
}

const follows = (first: Element, second: Element) =>
  Boolean(first.compareDocumentPosition(second) & Node.DOCUMENT_POSITION_FOLLOWING);

describe("HostListingSections", () => {
  // The whole page and its many role queries: a loaded machine needs more than the default 5s.
  it("draws the sections in the shared order, then the site footer", () => {
    const {container} = renderPage(claimedOrganizerPage);
    const name = screen.getByRole("heading", {level: 1, name: /^Lantern Lane Runners/u});
    const follow = screen.getByRole("button", {name: "Follow"});
    const nextUp = screen.getByRole("link", {name: /Next up · in 2 days/u});
    const links = screen.getByRole("navigation", {name: "Links"});
    // The page's own action ends its line: small, and light on the dark block.
    expect(nextUp.querySelector<HTMLElement>("[data-recipe]")?.dataset).toMatchObject({size: "sm", variant: "light"});
    const order = [name, follow, nextUp, links, ...["More dates", "Notes", "What it’s like", "What people say", "About"]
      .map((heading) => screen.getByRole("heading", {name: heading})), container.querySelector("footer")!];
    for (let index = 1; index < order.length; index += 1) expect(follows(order[index - 1], order[index])).toBe(true);
    expect(within(links).getAllByRole("link")[0].textContent).toContain("Lantern Night · Sat 14 Nov");
    expect(screen.getByRole("img", {name: "Verified organizer"})).toBeTruthy();
    // Every organizer page carries the one site header, with the main site's links.
    const primary = screen.getByRole("navigation", {name: "Primary"});
    expect(within(primary).getAllByRole("link").map((link) => link.textContent)).toEqual(["What’s on", "Safety", "For hosts"]);
    expect(within(screen.getByRole("banner")).getByRole("link", {name: guestAppActionLabel}).getAttribute("href")).toBe("/app/");
    // ...and the one site footer: Explore, Hosts and Help and legal.
    const footer = within(screen.getByRole("contentinfo"));
    expect(footer.getByRole("link", {name: "What’s on"}).getAttribute("href")).toBe("/explore/");
    expect(footer.getByRole("link", {name: "Weddings"})).toBeTruthy();
    expect(footer.getByRole("button", {name: "Privacy choices"})).toBeTruthy();
    // The help band ends every organizer page with the WhatsApp line.
    expect(footer.getByText("We reply on WhatsApp, usually within an hour.")).toBeTruthy();
    expect(screen.getByRole("link", {name: "Make a page like this"}).getAttribute("href")).toBe("/host/");
  }, 20_000);

  it("shows the team's notes with their dates, and no heading when there are none", () => {
    renderPage(claimedOrganizerPage);
    expect(screen.getByText("Bring a light on Wednesdays: the jetty path is dark after seven.")).toBeTruthy();
    expect(screen.getByText("Pinned")).toBeTruthy();
    cleanup();
    renderPage({...claimedOrganizerPage, notes: []});
    expect(screen.queryByRole("heading", {name: "Notes"})).toBeNull();
  });

  it("says each fact once", () => {
    renderPage(claimedOrganizerPage);
    const main = within(screen.getByRole("main"));
    for (const fact of [/^Lantern Lane Runners/u, "Verified organizer"]) {
      expect(main.getAllByRole(fact === "Verified organizer" ? "img" : "heading", {name: fact})).toHaveLength(1);
    }
    // The rating, the followers and the events hosted share one line under the name.
    const line = "4.8 from 120 reviews · 2,140 followers · 12 events hosted";
    expect(main.getAllByText((_, element) => element?.children.length === 0 &&
      element.textContent?.replaceAll("\u00a0", " ") === line)).toHaveLength(1);
    const text = screen.getByRole("main").textContent!.replaceAll("\u00a0", " ");
    for (const fact of ["4.8", "2,140", "events hosted", "Bandra West, Mumbai", "Sun 1 Nov"]) {
      expect(text.split(fact), fact).toHaveLength(2);
    }
  });

  it("links Catch events to their page and imported events to where they are sold", () => {
    const {container} = renderPage(claimedOrganizerPage);
    expect(screen.getByRole("link", {name: /Next up/u}).getAttribute("href")).toBe("/events/lantern-sun-1/");
    const events = within(container.querySelector("#events") as HTMLElement);
    expect(events.getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual([
      "/events/lantern-wed-4/", "https://luma.com/lantern-lantern-night-14", "/events/lantern-15k-22/", "/events/lantern-sun-29/",
    ]);
    expect(events.getAllByText(/on Luma$/u)).toHaveLength(1);
    // What each row says to do is drawn inside the one link, never a second control.
    expect(events.getAllByRole("link").map((link) => link.textContent?.match(/Book|Get tickets|Details/u)?.[0])).toEqual(["Book", "Get tickets", "Book", "Details"]);
    expect(events.queryAllByRole("button")).toHaveLength(0);
  });

  it("labels each review Booked on Catch or Unverified and explains Unverified", () => {
    const {container} = renderPage(claimedOrganizerPage);
    const reviews = within(container.querySelector("#reviews") as HTMLElement);
    expect(reviews.getAllByText(`Booked on ${brand.name}`)).toHaveLength(2);
    expect(reviews.getAllByText("Unverified")).toHaveLength(1);
    expect(reviews.getByText(`Reviews marked Unverified weren’t booked on ${brand.name}.`)).toBeTruthy();
    expect(reviews.getByText(/^Kabir replied: /u)).toBeTruthy();
    expect(reviews.getByRole("img", {name: "Reviews by stars: 5 stars 142; 4 stars 32; 3 stars 8; 2 stars 3; 1 star 1"})).toBeTruthy();
    expect(reviews.getByText(`All 186 published reviews. The score above counts only people who booked on ${brand.name}.`)).toBeTruthy();
  });

  it("ends a generated page with the claim, and never shows intake notes", () => {
    const {container} = renderPage(generatedOrganizerPage);
    const claim = container.querySelector("#claim") as HTMLElement;
    expect(follows(container.querySelector("#about")!, claim)).toBe(true);
    expect(within(claim).getByRole("heading", {name: "Run this club?"})).toBeTruthy();
    expect(claim.textContent).toContain("Claim this page to edit it, add events and take bookings.");
    expect(within(claim).getByRole("link", {name: "Claim this page"}).getAttribute("href")).toBe("/claim/harbour-line-run-club/");
    expect(container.textContent).not.toMatch(/already working for you|Meta Pixel|asked to hear about your next event/u);
    expect(screen.queryByText("Seeded by an operator")).toBeNull();
    expect(screen.queryByText(/Claim state|Unclaimed seed listing/u)).toBeNull();
    expect(screen.queryByRole("img", {name: "Verified organizer"})).toBeNull();
    // No verified review yet, so no rating anywhere on the page.
    expect(container.textContent).not.toMatch(/from\s\d+\sreview/u);
  });

  it("labels an unclaimed page in words beside the name, with Claim and Report or remove, and a claimed page with neither", () => {
    renderPage(generatedOrganizerPage);
    const name = screen.getByRole("heading", {level: 1, name: "Harbour Line Run Club"});
    const tag = screen.getByText(`Unclaimed · Not affiliated with ${brand.name}. Built from public pages.`);
    const claim = screen.getAllByRole("link", {name: "Claim this page"})[0];
    const report = screen.getByRole("link", {name: "Report or remove this listing"});
    for (const [first, second] of [[name, tag], [tag, claim], [claim, report], [report, screen.getByRole("button", {name: "Follow"})]]) {
      expect(follows(first, second)).toBe(true);
    }
    expect(claim.getAttribute("href")).toBe("/claim/harbour-line-run-club/");
    // An unclaimed page offers its removal once, with this organizer filled in.
    // (The site footer's own link to the form, with no listing, is the site's, not this page's.)
    const reportLinks = within(screen.getByRole("main")).getAllByRole("link").filter((link) => link.getAttribute("href")?.startsWith("/listings/request/"));
    expect(reportLinks.map((link) => link.getAttribute("href"))).toEqual(["/listings/request/?organizer=harbour-line-run-club"]);
    cleanup();
    renderPage(claimedOrganizerPage);
    expect(screen.queryByText(/Unclaimed|Not affiliated/u)).toBeNull();
    expect(screen.queryByRole("link", {name: "Claim this page"})).toBeNull();
    expect(document.querySelector("#claim")).toBeNull();
    // A claimed page keeps its one report link at the foot.
    expect(screen.getByRole("link", {name: "Report or remove this listing"}).getAttribute("href"))
      .toBe(`/listings/request/?organizer=${claimedOrganizerPage.organizerId}`);
  });

  it("drops Claim from beside the tag while a claim is reviewed, and keeps the report link", () => {
    renderPage({...generatedOrganizerPage, claim: {...generatedOrganizerPage.claim, state: "claimPending"}});
    expect(screen.getByText(`Unclaimed · Not affiliated with ${brand.name}. Built from public pages.`)).toBeTruthy();
    expect(screen.queryByRole("link", {name: "Claim this page"})).toBeNull();
    expect(screen.getByText("A claim for this page is being reviewed.")).toBeTruthy();
    expect(screen.getByRole("link", {name: "Report or remove this listing"}).getAttribute("href")).toBe("/listings/request/?organizer=harbour-line-run-club");
  });

  it("says nothing about the organizer's own domain until custom domains ship", () => {
    const {container} = renderPage(generatedOrganizerPage);
    expect(container.textContent).not.toMatch(/own domain|custom domain/iu);
    cleanup();
    const claimed = renderPage(claimedOrganizerPage);
    expect(claimed.container.textContent).not.toMatch(/own domain|custom domain/iu);
  });

  it("shows the women-led label when the read model says the organizer is women-led", () => {
    renderPage({...claimedOrganizerPage, womenLed: true});
    expect(screen.getByText("Women-led")).toBeTruthy();
    cleanup();
    renderPage(claimedOrganizerPage);
    expect(screen.queryByText("Women-led")).toBeNull();
  });

  it("hides the follow-by-phone sheet and the review form until their backends land", () => {
    renderPage(generatedOrganizerPage);
    expect(screen.queryByRole("button", {name: "Write a review"})).toBeNull();
    expect(screen.queryByLabelText(/Mobile number/u)).toBeNull();
  });

  it("says when the calendar is empty, and leaves reviews out until there is one", () => {
    renderPage(emptyCalendarOrganizerPage);
    expect(screen.getByText("Nothing on the calendar yet")).toBeTruthy();
    expect(screen.queryByRole("link", {name: /Next up/u})).toBeNull();
    expect(screen.queryByRole("heading", {name: "More dates"})).toBeNull();
    cleanup();
    renderPage(noReviewsOrganizerPage);
    expect(screen.queryByRole("heading", {name: "What people say"})).toBeNull();
  });

  it("gives the team Message followers where visitors see Follow, and opens it on the message", async () => {
    const show = (capabilities?: Parameters<typeof ownerViewFixture>[1]) => renderPage(claimedOrganizerPage, undefined,
      {ownerBackends: ownerViewStoryBackends(ownerViewFixture("owner", capabilities)), ownerUid: "owner-uid"});
    show();
    const message = await screen.findByRole("button", {name: "Message followers"});
    expect(screen.queryByRole("button", {name: "Follow"})).toBeNull();
    expect(screen.getByText("Only you and your team see this.")).toBeTruthy();
    fireEvent.click(message);
    expect(screen.getByRole("tab", {name: "Audience"}).getAttribute("aria-selected")).toBe("true");
    expect(screen.getByRole("textbox", {name: "Your message"})).toBeTruthy();
    await waitFor(() => expect(scrolled).toHaveBeenCalledTimes(1));
    cleanup();
    // Someone on the team who may not message followers keeps the page as visitors see it.
    show({capabilities: ["insights"]});
    await screen.findByText("Only you and your team see this.");
    expect(screen.getByRole("button", {name: "Follow"})).toBeTruthy();
  }, 20_000);

  it("labels a women-led event among the dates", () => {
    const [first, second, ...rest] = claimedOrganizerPage.upcomingEvents;
    const {container} = renderPage({...claimedOrganizerPage, upcomingEvents: [first, {...second, womenLed: true}, ...rest]});
    expect(within(container.querySelector("#events") as HTMLElement).getAllByText("Women-led")).toHaveLength(1);
  });
});
