// @vitest-environment node
import {brand} from "@catch/brand";
import {describe, expect, it, vi} from "vitest";
import contract from "../../../design/website/routes.json";
import {GET as sitemap} from "../../app/sitemap.xml/route";
import {pageMeta} from "../app/pageMeta";
import {privatePageForPath, privatePageIds, privatePageKey} from "../app/privatePages";
import {retiredMarketingDestination} from "../app/retiredMarketingRoutes";
import {approvedPlaybookPaths, registeredPlaybookPages} from "../features/playbook/model/playbookPages";
import {privatePageTitle} from "./privatePageMetadata";
import {resolvePublicRoute} from "./publicRoute";

// The register of pages, asked of the code that serves them: each address
// opens the page it names, with that page's title and search setting.
vi.mock("server-only", () => ({}));
vi.mock("./publicCatalog", () => ({
  readRouteCatalog: async () => ({listings: [], readAt: 0}),
  readOrganizerDirectory: async () => [],
  publicReader: async () => ({}),
}));
vi.mock("./discoverySitemap", () => ({readIndexedDiscoveryPaths: async () => [], readIndexedOrganizerPaths: async () => []}));
vi.mock("./publicContact", () => ({readPublicContact: async () => null}));
vi.mock("./publicEnvironment", () => ({productionIndexing: () => true}));

interface Route {
  id: string; kind: string; pageKey: string; renderedBy: string; indexing: string; sitemap: string;
  path?: string; pathPattern?: string; metaKey?: string;
}
const routes = contract.routes as Route[];
const metaOf = (route: Route) => pageMeta[route.metaKey as keyof typeof pageMeta];
/** An address of the page: its path, or its pattern with a made-up link in it. */
const address = (route: Route) => (route.path ?? route.pathPattern ?? "/organizers/:slug/").replace(/:[^/]+/gu, "made-up-link");

describe("registered pages", () => {
  const own = routes.filter((route) => route.metaKey && route.renderedBy === "public-page");
  it.each(own)("$id opens at its address with its own title and search setting", async (route) => {
    const {page, metadata} = await resolvePublicRoute(address(route));
    const meta = metaOf(route);
    expect(page).toBe(route.pageKey);
    expect(metadata.title).toBe(meta.title);
    expect(metadata.alternates?.canonical).toBe(`${brand.web.origin}${meta.canonicalPath}`);
    expect(metadata.robots).toBe(route.indexing === "index" ? "index, follow" : "noindex, follow");
  });

  it.each(routes.filter((route) => route.renderedBy === "private-page"))(
    "$id opens a page that learns only its name", (route) => {
      const page = privatePageForPath(address(route));
      expect(page && privatePageKey(page)).toBe(route.pageKey);
      expect(privatePageTitle(page!)).toBe(metaOf(route).title);
      expect(route.indexing).toBe("noindex-follow");
    });

  it("registers every private page, and no public page's address opens one", () => {
    const registered = routes.filter((route) => route.renderedBy === "private-page").map((route) => privatePageForPath(address(route)));
    expect(registered.sort()).toEqual([...privatePageIds].sort());
    for (const route of routes.filter((it) => it.renderedBy === "public-page")) {
      expect(privatePageForPath(address(route)), route.id).toBeNull();
    }
  });

  it.each(["/nobody-registered-this/", "/host/apply/", "/host/unknown/", "/host/events/", "/host/agents/x/", "/weddings/unknown/",
    "/start/", "/agents/", "/agents/connect/x/", "/accounts/", "/hotels/", "/app/memberships/hm_x/", "/membership/", "/membership/checkout/hmc_x/", "/link-unavailable/x/",
    "/mumbai/not-a-format/", "/new-to-atlantis/"])("%s, which nobody registered, is not found", async (path) => {
    expect((await resolvePublicRoute(path)).page).toBe("not_found");
  });

  it("opens a page with or without its last slash, and nested pages as their own", async () => {
    for (const [path, page] of Object.entries({"/host": "host", "/weddings": "weddings", "/weddings/apply": "weddings",
      "/weddings/apply/": "weddings", "/app/memberships": "app_memberships", "/membership/checkout": "membership_checkout", "/app/": "playbook", "/mumbai/": "visitor_discovery",
      "/link-unavailable": "link_unavailable"})) {
      expect((await resolvePublicRoute(path)).page, path).toBe(page);
    }
  });
});

describe("sitemap", () => {
  const listed = async () => [...(await (await sitemap()).text()).matchAll(/<loc>([^<]+)<\/loc>/gu)]
    .map(([, url]) => new URL(url).pathname);

  it("lists the pages the register includes and the approved redesign pages, and nothing else", async () => {
    const included = routes.filter((route) => route.sitemap === "included").map((route) => route.path);
    expect((await listed()).sort()).toEqual([...included, ...await approvedPlaybookPaths()].sort());
  });

  it("lists only pages that open: no redirect and no page kept out of search", async () => {
    for (const path of await listed()) {
      expect(retiredMarketingDestination({pathname: path, search: "", hash: ""}), path).toBeNull();
      const {page, metadata} = await resolvePublicRoute(path);
      expect(["not_found", "organizers"], path).not.toContain(page);
      expect(metadata.robots, path).toBe("index, follow");
    }
  });

  it("the product pages the owner approved are in search", async () => {
    // 18 and 19 Nov 2026.
    expect(await approvedPlaybookPaths()).toEqual(expect.arrayContaining(["/how-it-works/", "/product/your-page/",
      "/product/bookings-and-memberships/", "/product/messages-and-growth/", "/product/the-room/",
      "/product/running-the-event/", "/product/guest-records/", "/product/reports-and-payouts/", "/product/forms/"]));
    expect(registeredPlaybookPages().length).toBeGreaterThan(40);
  });
});

it("a retired address redirects as the register says, and has no page of its own", () => {
  for (const {source, destination} of contract.redirects) {
    const pathname = source.replace("/**", "/legacy-child/");
    const {pathname: to, hash} = new URL(destination, "https://example.test");
    expect(retiredMarketingDestination({pathname, search: "?listing=real-id&utm_source=partner", hash: "#obsolete"}), source)
      .toBe(`${to}?listing=real-id&utm_source=partner${hash}`);
    expect(routes.map((route) => route.path)).not.toContain(`${pathname.replace(/\/$/u, "")}/`);
  }
});
