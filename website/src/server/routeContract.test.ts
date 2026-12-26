// @vitest-environment node
import {brand} from "@catch/brand";
import {describe, expect, it, vi} from "vitest";
import contract from "../../../design/website/routes.json";
import {GET as sitemap} from "../../app/sitemap.xml/route";
import {pageMeta} from "../app/pageMeta";
import {retiredMarketingDestination} from "../app/retiredMarketingRoutes";
import {approvedPlaybookPaths, registeredPlaybookPages} from "../features/playbook/model/playbookPages";
import {privateShellFamily, privateShellHead} from "./privateShellMetadata";
import {resolvePublicRoute} from "./publicRoute";

// The register of pages, asked of the code that serves them: each address
// opens the page it names, with that page's title and search setting.
vi.mock("server-only", () => ({}));
vi.mock("./publicCatalog", () => ({
  readRouteCatalog: async () => ({listings: [], readAt: 0}),
  readOrganizerDirectory: async () => [],
  publicReader: async () => ({}),
}));
vi.mock("./discoverySitemap", () => ({readIndexedDiscoveryPaths: async () => []}));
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

  it.each(routes.filter((route) => route.renderedBy === "private-shell"))(
    "$id keeps its link out of server HTML", (route) => {
      const family = privateShellFamily(address(route));
      expect(family).not.toBeNull();
      expect(privateShellHead(family)).toContain(`<title>${metaOf(route).title}</title>`);
      expect(route.indexing).toBe("noindex-follow");
    });

  it("a public page's address never falls to the private shell", () => {
    for (const route of routes.filter((it) => it.renderedBy === "public-page")) {
      expect(privateShellFamily(address(route)), route.id).toBeNull();
    }
  });

  it("an address nobody registered is not found", async () => {
    expect((await resolvePublicRoute("/nobody-registered-this/")).page).toBe("not_found");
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
