import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {trackEventPageViewed} from "../../../shared/analytics/analytics";
import {siteHeaderCopy} from "../../../content/site";
import {bareEventPage, cancelledEventPage, fullEventPage, importedEventPage} from "../../../stories/fixtures/eventPages";
import {claimedOrganizerPage, organizerStoryListing} from "../../../stories/fixtures/organizerPages";
import {EventDetailPage} from "./EventDetailPage";
import type {EventPageData} from "../model/eventPageModel";

vi.mock("../../../shared/analytics/analytics", () => ({trackMarketingEvent: vi.fn(), trackEventPageViewed: vi.fn(), getMarketingConsent: () => null,
  openMarketingConsentPreferences: vi.fn(), marketingConsentChangedEvent: "catch:marketing-consent-changed"}));
vi.mock("../../organizers/model/analytics", () => ({trackOrganizerAnalytics: vi.fn(), observeOrganizerPageView: vi.fn(() => () => undefined)}));
vi.mock("../../organizers/model/observeOrganizerProviders", () => ({observeOrganizerProviders: vi.fn(() => () => undefined)}));
vi.mock("./GuestEventEntry", () => ({GuestEventEntry: () => null}));

afterEach(cleanup);

function renderPage(page: EventPageData) {
  return render(
    <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
      <EventDetailPage listing={organizerStoryListing(claimedOrganizerPage)} page={page} />
    </QueryClientProvider>,
  );
}

/** How often the text shows on the whole page, the site header and footer included. */
const times = (container: HTMLElement, text: string) => (container.textContent ?? "").split(text).length - 1;

describe("EventDetailPage", () => {
  it.each([
    ["with everything", fullEventPage],
    ["cancelled", cancelledEventPage],
    ["without its optional fields", bareEventPage],
    ["booked on another site", importedEventPage],
  ])("names the event once on the whole page, %s", (_state, page) => {
    const {title} = page.item.event;
    const {container} = renderPage(page);
    expect(screen.getByRole("heading", {level: 1}).textContent).toContain(title);
    expect(times(container, title)).toBe(1);
    expect(screen.queryByRole("navigation", {name: siteHeaderCopy.breadcrumbLabel})).toBeNull();
  });

  it("measures the visit in the event's own city, and in the organizer's when the page names none", () => {
    const page = (city?: string) => {
      if (fullEventPage.item.source !== "catch") throw new Error("The full event page is a Catch event.");
      return {...fullEventPage, item: {...fullEventPage.item, event: {...fullEventPage.item.event, city}}};
    };
    renderPage(page("Kathmandu"));
    expect(trackEventPageViewed).toHaveBeenLastCalledWith(expect.objectContaining({city: "Kathmandu"}));
    cleanup();
    renderPage(page());
    expect(trackEventPageViewed).toHaveBeenLastCalledWith(expect.objectContaining({city: fullEventPage.organizer.city}));
  });
});
