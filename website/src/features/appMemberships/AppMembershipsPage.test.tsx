import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {brand} from "@catch/brand";
import {appMembershipsCopy as copy} from "@content/appMemberships";
import {homePageCopy} from "@content/homePage";
import {isPrivateEventUpdatePath} from "../../analytics/privateRoutes";
import {PRIVATE_PATHS} from "../../server/robotsPolicy";
import {resolvePublicRoute} from "../../server/publicRoute";
import {AppMembershipsPage} from "./AppMembershipsPage";

// The route reads no record: a catalog or city read here would be a bug.
const reads = vi.hoisted(() => ({catalog: vi.fn(), home: vi.fn()}));
vi.mock("server-only", () => ({}));
vi.mock("../../server/publicCatalog", () => ({readRouteCatalog: reads.catalog}));
vi.mock("../../server/homeCatalog", () => ({readHomeCatalog: reads.home}));
vi.mock("../../server/publicEnvironment", () => ({productionIndexing: () => true}));

// A prepaid membership renewal reminder links /app/memberships?m=<id> (#2717).
// The app opens it on My memberships; this page is for a member it does not
// open for, so it sends them to the app and never reads or shows the id.
const membershipId = "hm_lanternwalks0042";

afterEach(cleanup);
beforeEach(() => window.history.replaceState({}, "", `/app/memberships?m=${membershipId}`));

const band = () => within(screen.getByRole("region", {name: copy.title}));

describe("app memberships page", () => {
  it("says to open the app on the phone, as the page's one h1", () => {
    render(<AppMembershipsPage />);
    expect(screen.getAllByRole("heading", {level: 1}).map((heading) => heading.textContent))
      .toEqual(["Open the app on your phone to renew your membership."]);
    expect(band().getByText(copy.kicker)).toBeTruthy();
    expect(band().getByText(copy.lead)).toBeTruthy();
  });

  it("offers the guest app's store badges, each followed or a coming-soon chip", () => {
    render(<AppMembershipsPage />);
    const {appStore, googlePlay} = homePageCopy.stores;
    for (const [store, href] of [[appStore, brand.stores.consumer.ios], [googlePlay, brand.stores.consumer.android]] as const) {
      if (href) {
        expect(band().getByRole("link", {name: store.accessibleLabel}).getAttribute("href")).toBe(href);
      } else {
        expect(band().getByRole("button", {name: `${store.comingSoon.kicker} ${store.comingSoon.store}`})).toBeTruthy();
      }
    }
  });

  it("never echoes the membership id and keeps the link out of analytics", () => {
    const {container} = render(<AppMembershipsPage />);
    expect(container.innerHTML).not.toContain(membershipId);
    expect(document.title).not.toContain(membershipId);
    for (const path of ["/app/memberships", "/app/memberships/"]) expect(isPrivateEventUpdatePath(path)).toBe(true);
  });
});

describe("app memberships route", () => {
  it("is its own noindex page on the server render, reading no record", async () => {
    for (const path of ["/app/memberships/", "/app/memberships"]) {
      const route = await resolvePublicRoute(path);
      expect(route.page, path).toBe("app_memberships");
      expect(route.metadata.robots).toBe("noindex, follow");
      expect(route.metadata.alternates?.canonical).toBe(`${brand.web.origin}/app/memberships/`);
    }
    expect(reads.catalog).not.toHaveBeenCalled();
    expect(reads.home).not.toHaveBeenCalled();
    expect(PRIVATE_PATHS).toContain("/app/memberships");
  });
});
