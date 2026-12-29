import {expect, it, vi} from "vitest";
import {brand} from "@catch/brand";
import {PRIVATE_PATHS} from "./robotsPolicy";
import {resolvePublicRoute} from "./publicRoute";

// The route reads no record: a catalog or city read here would be a bug.
const reads = vi.hoisted(() => ({catalog: vi.fn(), home: vi.fn()}));
vi.mock("server-only", () => ({}));
vi.mock("./publicCatalog", () => ({readRouteCatalog: reads.catalog}));
vi.mock("./homeCatalog", () => ({readHomeCatalog: reads.home}));
vi.mock("./publicEnvironment", () => ({productionIndexing: () => true}));

// The pages themselves are tested in features/appMemberships.
it.each([
  ["/app/memberships", "app_memberships", "/app/memberships"],
  ["/membership/checkout", "membership_checkout", "/membership/"],
])("serves %s as its own noindex page, reading no record", async (address, page, privatePath) => {
  for (const path of [`${address}/`, address]) {
    const route = await resolvePublicRoute(path);
    expect(route.page, path).toBe(page);
    expect(route.metadata.robots).toBe("noindex, follow");
    expect(route.metadata.alternates?.canonical).toBe(`${brand.web.origin}${address}/`);
  }
  expect(reads.catalog).not.toHaveBeenCalled();
  expect(reads.home).not.toHaveBeenCalled();
  expect(PRIVATE_PATHS).toContain(privatePath);
});
