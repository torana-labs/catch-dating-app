import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {siteHeaderCopy} from "../../content/site";
import {bareEventPage, cancelledEventPage, fullEventPage, importedEventPage} from "../../stories/fixtures/eventPages";
import {claimedOrganizerPage, organizerStoryListing} from "../../stories/fixtures/organizerPages";
import {EventDetailPage} from "./EventDetailPage";
import type {EventPageData} from "./eventPageModel";

vi.mock("../../analytics", () => ({trackMarketingEvent: vi.fn(), trackEventPageViewed: vi.fn(), getMarketingConsent: () => null,
  openMarketingConsentPreferences: vi.fn(), marketingConsentChangedEvent: "catch:marketing-consent-changed"}));
vi.mock("../organizers/analytics", () => ({trackOrganizerAnalytics: vi.fn(), observeOrganizerPageView: vi.fn(() => () => undefined)}));
vi.mock("../organizers/observeOrganizerProviders", () => ({observeOrganizerProviders: vi.fn(() => () => undefined)}));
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
});
