import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {marketingCaptures} from "./marketingCaptures";
import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {HomePage} from "../features/home/ui/HomePage";
import {ExplorePage} from "../features/home/ui/ExplorePage";
import {MemoryRouter} from "react-router";
import {ClaimPage} from "../features/claims/ui/ClaimPage";
import {mumbaiLiveCatalog} from "../stories/fixtures/homeCatalogs";
import {emptyClaimRouteState} from "../features/claims/model/claimRouting";
import {guestAppActionLabel} from "../content/site";

vi.mock(import("../shared/analytics/analytics"), async (importOriginal) => ({...await importOriginal(),
  trackMarketingEvent: vi.fn(), trackWebsiteLeadFormEvent: vi.fn(), openMarketingConsentPreferences: vi.fn()}));
vi.mock("../shared/firebase/firebaseConfig", () => ({claimFirebaseConfigured: false,
  publicReviewsFirebaseConfigured: false}));
vi.mock("../shared/firebase/firebase", () => ({watchClaimAuthState: (callback: (user: null) => void) => {
  callback(null); return () => undefined;
}, requestOrganizerClaim: vi.fn(), signInForClaim: vi.fn(), signOutClaimUser: vi.fn()}));
afterEach(cleanup);

function renderPage(page: React.ReactNode) {
  return render(<QueryClientProvider client={new QueryClient({defaultOptions: {
    queries: {retry: false}, mutations: {retry: false},
  }})}>{page}</QueryClientProvider>);
}

describe("public route navigation targets", () => {
  it("gives the homepage the site's page links, What's on for its city, the app action and no sections bar", () => {
    renderPage(<HomePage captures={marketingCaptures} catalog={mumbaiLiveCatalog} />);
    const nav = screen.getByRole("navigation", {name: "Primary"});
    expect(within(nav).getAllByRole("link").map((link) => link.getAttribute("href")))
      .toEqual(["/mumbai/", "/new-to-mumbai/", "/safety/", "/host/"]);
    expect(within(screen.getByRole("banner")).getByRole("link", {name: guestAppActionLabel}).getAttribute("href")).toBe("#app");
    expect(screen.queryByRole("navigation", {name: "On this page"})).toBeNull();
  });

  it("uses the same city navigation for Explore", () => {
    renderPage(<MemoryRouter initialEntries={["/mumbai/"]}><ExplorePage catalog={mumbaiLiveCatalog} /></MemoryRouter>);
    // The one public header, as on the homepage: the city's links, then the picker and Get the app on the right.
    const nav = screen.getByRole("navigation", {name: "Primary"});
    expect(within(nav).getAllByRole("link").map(link => link.getAttribute("href")))
      .toEqual(["/mumbai/", "/new-to-mumbai/", "/safety/", "/host/"]);
    expect(within(screen.getByRole("banner")).getByRole("link", {name: guestAppActionLabel}).getAttribute("href")).toBe("/app/");
    expect(within(screen.getByRole("banner")).getByRole("button", {name: "Mumbai"})).toBeTruthy();
    expect(screen.getByRole("heading", {level: 1, name: "What’s on in Mumbai"})).toBeTruthy();
  });

  it("gives the claim page the host header and footer", () => {
    renderPage(<ClaimPage routeState={emptyClaimRouteState} />);
    const nav = screen.getByRole("navigation", {name: "Primary"});
    expect(within(nav).getAllByRole("link").map(link => link.getAttribute("href"))).toEqual(["/explore/", "/pricing/"]);
    // Help sits in the Resources menu now that the group has more than one page.
    expect(within(nav).getByRole("button", {name: "Resources"})).toBeTruthy();
    expect(screen.queryByRole("navigation", {name: "On this page"})).toBeNull();
    const footer = screen.getByRole("navigation", {name: "Footer"});
    expect(within(footer).getByRole("link", {name: "Help"}).getAttribute("href")).toBe("/help/");
    expect(within(footer).getByRole("link", {name: "Refunds"}).getAttribute("href")).toBe("/refunds/");
    expect(within(footer).getByRole("link", {name: "Contact"}).getAttribute("href")).toBe("/contact/");
    expect(within(footer).getByRole("link", {name: "What’s on"}).getAttribute("href")).toBe("/explore/");
    expect(within(footer).getByRole("button", {name: "Privacy choices"})).toBeTruthy();
  });
});
