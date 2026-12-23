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

// The page itself is tested in features/appMemberships.
it("serves /app/memberships as its own noindex page, reading no record", async () => {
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
