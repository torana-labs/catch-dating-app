import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {brand} from "@catch/brand";
import {afterEach, beforeAll, beforeEach, describe, expect, it, vi} from "vitest";
import {
  bareEventPage,
  cancelledEventPage,
  eventPageFixtureNow,
  fullEventPage,
  importedEventPage,
} from "../../../../stories/fixtures/eventPages";
import {hostListings} from "../../../organizers/model/data";
import {EventDetailPage} from "../EventDetailPage";
import {buildEventPageView, type EventPageData} from "../../model/eventPageModel";
import {EventBookingCard, EventPageMain} from "./EventPageSections";

const observeOrganizerPageView = vi.hoisted(() => vi.fn(() => vi.fn()));
const trackOrganizerAnalytics = vi.hoisted(() => vi.fn());
const observeOrganizerProviders = vi.hoisted(() => vi.fn(() => vi.fn()));
vi.mock("../../../organizers/model/observeOrganizerProviders", () => ({observeOrganizerProviders}));
vi.mock("../../../organizers/model/analytics", () => ({trackOrganizerAnalytics, observeOrganizerPageView}));
vi.mock("../GuestEventEntry", () => ({GuestEventEntry: ({eventId}: {eventId: string}) => <p>{`Guest entry for ${eventId}`}</p>}));
const recordEventInviteLinkOpen = vi.hoisted(() => vi.fn(() => Promise.resolve()));
vi.mock("../../../../shared/firebase/firebase", () => ({recordEventInviteLinkOpen}));
afterEach(() => {cleanup(); vi.clearAllMocks();});
// jsdom runs no container queries, so the sticky aside's probe never measures a phone.
beforeAll(() => {
  globalThis.ResizeObserver ??= class {
    observe() {}
    disconnect() {}
  } as unknown as typeof ResizeObserver;
});

const listing = hostListings[0];
const view = (page: EventPageData, now = eventPageFixtureNow) => buildEventPageView(page, now);

function main(page: EventPageData) {
  return render(<EventPageMain view={view(page)} />);
}

describe("Event page sections", () => {
  const headingsOf = () => screen.getAllByRole("heading", {level: 2}).map((heading) => heading.textContent);

  it("shows every section of a fully described Catch event, in the shared order", () => {
    main(fullEventPage);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Half-marathon training: 15K");
    expect(screen.getByRole("img", {name: "Photo for Half-marathon training: 15K"})).toBeTruthy();
    expect(headingsOf()).toEqual(["You won’t be running alone.", "The plan for the morning", "Getting there", "Good to know",
      "What people say", "More from this organizer"]);
    expect(screen.getByText("27 going")).toBeTruthy();
    const plan = screen.getByRole("heading", {name: "The plan for the morning"}).closest("section") as HTMLElement;
    for (const [time, step] of [["5:45", "Meet at the steps"], ["6:00", "Warm-up"], ["6:10", "15K in three pace groups"], ["7:50", "Stretch and breakfast"]]) {
      expect(within(plan).getByText(time)).toBeTruthy();
      expect(within(plan).getByText(step)).toBeTruthy();
    }
    expect(within(plan).getByText("15 km")).toBeTruthy();
    expect(screen.getAllByText(`Booked on ${brand.name}`)).toHaveLength(2);
    expect(screen.getByText("Nov 2026")).toBeTruthy();
    expect(screen.getByText("We've added a 7:00 per km group from this Sunday.", {exact: false})).toBeTruthy();
    expect(screen.getByRole("link", {name: /^Salt Air Run Club/u}).getAttribute("href")).toBe("/organizers/mumbai/salt-air-run-club/");
    expect(screen.getByRole("link", {name: /Sunset Run & Social.*Tickets on Luma/}).getAttribute("href")).toBe("/events/salt-air-sunset-run-social/");
  });

  it.each([["with a photo", fullEventPage], ["without one", bareEventPage]] as const)(
    "says each fact once %s", (_name, page) => {
      main(page);
      for (const fact of ["Half-marathon training: 15K", "Salt Air Run Club", "Sun 22 Nov", "Verified", "4.8 from 186 reviews"]) {
        expect(screen.getAllByText(fact), fact).toHaveLength(1);
      }
      // The price and the places left sit with the booking.
      expect(screen.queryByText("₹299")).toBeNull();
      expect(screen.queryByText(/places left/u)).toBeNull();
    });

  it("closes every optional section and keeps the page complete without them", () => {
    main(bareEventPage);
    expect(headingsOf()).toEqual(["Getting there", "More from this organizer"]);
    expect(screen.queryByRole("img", {name: "Photo for Half-marathon training: 15K"})).toBeNull();
    const maps = screen.getByRole("link", {name: /Open in Google Maps/});
    expect(maps.getAttribute("href")).toBe("https://www.google.com/maps/search/?api=1&query=Bandra+West%2C+Mumbai");
    expect(maps.getAttribute("target")).toBe("_blank");
    expect(maps.getAttribute("rel")).toBe("noopener noreferrer");
  });

  it("leads a canceled event with that and what comes next", () => {
    main(cancelledEventPage);
    expect(screen.getByText("This event is canceled")).toBeTruthy();
    expect(screen.getByText("The organizer called it off.")).toBeTruthy();
    expect(headingsOf()).toEqual(["More from this organizer", "What people say"]);
  });

  it("says an event has ended", () => {
    render(<EventPageMain view={view(fullEventPage, Date.parse("2026-11-23T00:00:00.000Z"))} />);
    expect(screen.queryByText("27 going")).toBeNull();
    expect(screen.getByText("This event has ended")).toBeTruthy();
    expect(headingsOf()).toEqual(["More from this organizer", "What people say"]);
  });

  it("draws the map only when the page has a static map of the meeting point", () => {
    const {rerender} = render(<EventPageMain view={view(fullEventPage)} />);
    expect(screen.queryByRole("img", {name: "Map of Seaface Steps, Bandra West"})).toBeNull();
    rerender(<EventPageMain mapImageUrl="/maps/seaface.png" view={view(fullEventPage)} />);
    expect(screen.getByRole("img", {name: "Map of Seaface Steps, Bandra West"}).getAttribute("src")).toBe("/maps/seaface.png");
  });

  it("completes an imported event, its reviews marked unverified", () => {
    main(importedEventPage);
    expect(screen.getByText("The exact meeting point is on the Luma page.")).toBeTruthy();
    expect(screen.getAllByText("Unverified")).toHaveLength(2);
    expect(screen.queryByText(`Booked on ${brand.name}`)).toBeNull();
    expect(screen.getByText(`Reviews marked Unverified weren’t booked on ${brand.name}.`)).toBeTruthy();
    expect(screen.queryByRole("link", {name: /claim/iu})).toBeNull();
  });

  it("confirms a women-led event under its name, with a photo or without one", () => {
    for (const page of [fullEventPage, bareEventPage]) {
      main({...page, item: {...page.item, womenLed: true}});
      expect(screen.getAllByText("Women-led")).toHaveLength(1);
      cleanup();
    }
    main(fullEventPage);
    expect(screen.queryByText("Women-led")).toBeNull();
  });

  it("keeps Follow for an organizer with nothing else on", () => {
    main({...fullEventPage, moreEvents: []});
    expect(screen.getByRole("link", {name: "Follow Salt Air Run Club"}).getAttribute("href")).toBe("/organizers/mumbai/salt-air-run-club/#follow");
  });

  it("shares from beside the name", () => {
    const onShare = vi.fn();
    render(<EventPageMain onShare={onShare} view={view(fullEventPage)} />);
    fireEvent.click(screen.getByRole("button", {name: "Share"}));
    expect(onShare).toHaveBeenCalledOnce();
  });
});

describe("Event booking card", () => {
  const card = (page: EventPageData) => {
    const onExternalClick = vi.fn();
    render(<EventBookingCard catchEntry={<p>Guest entry</p>} onExternalClick={onExternalClick} view={view(page)} />);
    return onExternalClick;
  };

  it("hands a Catch event to the guest entry, with the price and places left", () => {
    card(fullEventPage);
    expect(screen.getByRole("heading", {name: "₹299"})).toBeTruthy();
    expect(screen.getByText("a place")).toBeTruthy();
    expect(screen.getByText("Sun 22 Nov, 5:45 AM · 13 places left")).toBeTruthy();
    expect(screen.getByText("Guest entry")).toBeTruthy();
  });

  it("sends an imported event to its source as a booking click", () => {
    const onExternalClick = card(importedEventPage);
    const link = screen.getByRole("link", {name: /Get tickets on Luma/});
    expect(link.getAttribute("href")).toBe("https://lu.ma/salt-air-sunset-run-social");
    expect(link.getAttribute("target")).toBe("_blank");
    expect(screen.getByText("Tickets for this event are sold on Luma. You’ll finish booking there.")).toBeTruthy();
    expect(screen.queryByText("Guest entry")).toBeNull();
    fireEvent.click(link);
    expect(onExternalClick).toHaveBeenCalledOnce();
  });
});

describe("EventDetailPage", () => {
  // The page reads the clock; pin it to the fixtures' "now" so their events
  // stay upcoming whatever day the suite runs. Only Date is faked.
  beforeEach(() => {
    vi.useFakeTimers({toFake: ["Date"]});
    vi.setSystemTime(eventPageFixtureNow);
  });
  afterEach(() => vi.useRealTimers());

  it("observes the organizer's analytics for the event and cleans up", () => {
    const {unmount} = render(<EventDetailPage listing={listing} page={importedEventPage} />);
    expect(observeOrganizerPageView).toHaveBeenCalledWith(listing, "eventView", "event_detail", importedEventPage.eventId);
    expect(observeOrganizerProviders).toHaveBeenCalledWith(listing, importedEventPage.eventId,
      {tracking: importedEventPage.tracking ?? null});
    const stopView = observeOrganizerPageView.mock.results[0].value;
    const stopProviders = observeOrganizerProviders.mock.results[0].value;
    unmount();
    expect(stopView).toHaveBeenCalledOnce();
    expect(stopProviders).toHaveBeenCalledOnce();
  });

  it("records the source link as the organizer's booking click", () => {
    render(<EventDetailPage listing={listing} page={importedEventPage} />);
    fireEvent.click(screen.getAllByRole("link", {name: /Get tickets on Luma/})[0]);
    expect(trackOrganizerAnalytics).toHaveBeenCalledWith(listing, "outboundClick", "external_event_booking", importedEventPage.eventId);
  });

  it("sits between the site header and the full site footer", () => {
    render(<EventDetailPage listing={listing} page={importedEventPage} />);
    const primary = within(screen.getByRole("navigation", {name: "Primary"}));
    expect(primary.getAllByRole("link").map((link) => link.textContent)).toEqual(["What’s on", "Safety", "For hosts"]);
    const footer = within(screen.getByRole("contentinfo"));
    expect(footer.getByRole("link", {name: "What’s on"}).getAttribute("href")).toBe("/explore/");
    // Help appears twice on guest pages: in the help band and in the legal column.
    expect(footer.getAllByRole("link", {name: "Help"}).map((link) => link.getAttribute("href"))).toEqual(["/help/", "/help/"]);
    expect(footer.getByRole("button", {name: "Privacy choices"})).toBeTruthy();
  });

  it("links the pages of the event's own city", () => {
    const newToCity = {href: "/new-to-mumbai/", label: "New to Mumbai"};
    render(<EventDetailPage cityLinks={{whatsOnHref: "/mumbai/", newToCity, cityFormats: {newToCity, title: "Things to do in Mumbai",
      formats: [{href: "/mumbai/run-clubs/", label: "Run clubs"}]}}} listing={listing} page={importedEventPage} />);
    const primary = within(screen.getByRole("navigation", {name: "Primary"}));
    expect(primary.getByRole("link", {name: "What’s on"}).getAttribute("href")).toBe("/mumbai/");
    expect(primary.getByRole("link", {name: "New to Mumbai"}).getAttribute("href")).toBe("/new-to-mumbai/");
    expect(within(screen.getByRole("contentinfo")).getByRole("link", {name: "Run clubs"}).getAttribute("href")).toBe("/mumbai/run-clubs/");
  });

  it("puts the guest entry in a Catch event's booking card", () => {
    render(<EventDetailPage listing={listing} page={{...fullEventPage, item: {...fullEventPage.item,
      event: {...fullEventPage.item.event, startTime: "2099-11-22T00:15:00.000Z", endTime: "2099-11-22T03:00:00.000Z"}},
    } as EventPageData} />);
    const booking = screen.getByRole("complementary", {name: "Booking"});
    expect(within(booking).getByText("Guest entry for salt-air-15k-training")).toBeTruthy();
  });

  it("takes no bookings once the event is over or canceled", () => {
    render(<EventDetailPage listing={listing} page={cancelledEventPage} />);
    expect(screen.queryByRole("complementary", {name: "Booking"})).toBeNull();
    expect(screen.queryByText(/^Guest entry/u)).toBeNull();
    cleanup();
    vi.setSystemTime(Date.parse("2026-11-23T00:00:00.000Z"));
    render(<EventDetailPage listing={listing} page={fullEventPage} />);
    expect(screen.queryByRole("complementary", {name: "Booking"})).toBeNull();
  });

  it("renders the same page for an invitation, whose token only the browser reads", () => {
    // The CDN keys on the full address, so a page's HTML must hold nothing
    // from the invitation: one guest's invitation is never cached for the next.
    // Each render is its own React root, so useId values differ between them.
    const html = (page: HTMLElement) => page.innerHTML.replace(/_r_[0-9a-z]+_/gu, "_r_id_");
    const plain = html(render(<EventDetailPage listing={listing} page={fullEventPage} />).container);
    expect(recordEventInviteLinkOpen).not.toHaveBeenCalled();
    cleanup();
    window.history.replaceState(null, "", "/events/salt-air-15k-training/");
    window.catchEventInvite = {path: "/events/salt-air-15k-training", token: "private-invite-proof"};
    try {
      const invited = html(render(<EventDetailPage listing={listing} page={fullEventPage} />).container);
      expect(invited).toBe(plain);
      expect(invited).not.toContain("private-invite-proof");
      expect(recordEventInviteLinkOpen).toHaveBeenCalledWith(expect.objectContaining({
        eventId: fullEventPage.eventId, inviteLinkId: "private-invite-proof"}));
    } finally {
      delete window.catchEventInvite;
      window.history.replaceState(null, "", "/");
    }
  });

  it("draws the server's map of the meeting point when maps are on", () => {
    const {rerender} = render(<EventDetailPage listing={listing} page={fullEventPage} />);
    expect(screen.queryByRole("img", {name: "Map of Seaface Steps, Bandra West"})).toBeNull();
    rerender(<EventDetailPage listing={listing} mapImageUrl="/maps/events/salt-air-15k-training/map.png?v=abc" page={fullEventPage} />);
    expect(screen.getByRole("img", {name: "Map of Seaface Steps, Bandra West"}).getAttribute("src"))
      .toBe("/maps/events/salt-air-15k-training/map.png?v=abc");
    expect(screen.getByRole("link", {name: /Open in Google Maps/})).toBeTruthy();
  });

  it("copies the link and says so when the browser cannot share", async () => {
    const writeText = vi.fn(() => Promise.resolve());
    Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText}});
    render(<EventDetailPage listing={listing} page={importedEventPage} />);
    fireEvent.click(screen.getByRole("button", {name: "Share"}));
    expect(await screen.findByText("Link copied")).toBeTruthy();
    expect(writeText).toHaveBeenCalledWith(`${window.location.origin}/events/salt-air-sunset-run-social/`);
  });
});
