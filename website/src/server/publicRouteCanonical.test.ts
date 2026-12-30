// @vitest-environment node
import fs from "node:fs";
import {brand} from "@catch/brand";
import {expect, it, vi} from "vitest";
vi.mock("server-only", () => ({}));
vi.mock("./publicEnvironment", () => ({productionIndexing: () => true, validatePublicRuntimeEnvironment: () => undefined}));
const read = vi.hoisted(() => ({db: null as unknown}));
vi.mock("./publicCatalog", async (load) => {
  const real = await load<typeof import("./publicCatalog")>();
  return {...real, readRouteCatalog: (path: string) => real.assembleRouteCatalog(read.db as never, path, Date.now())};
});
import {resolvePublicRoute} from "./publicRoute";

const page = JSON.parse(fs.readFileSync(
  new URL("../../../contracts/fixtures/valid/organizer_public_page_doc.json", import.meta.url), "utf8"));
/** A reader whose one organizer page answers every lookup by path. */
const reader = (customDomain: object | null) => {
  const query = {where: () => query, limit: () => query, get: async () => ({size: 1, docs: [{id: page.organizerId, data: () => ({...page, customDomain})}]})};
  return {collection: () => query};
};

it("points the organizer's page here at their own address while it is live, and stays as indexable as it was", async () => {
  read.db = reader({hostname: "www.example-events.test", origin: "https://www.example-events.test"});
  const {metadata} = await resolvePublicRoute(page.path);
  expect(metadata.alternates?.canonical).toBe("https://www.example-events.test/");
  expect(metadata.robots).toBe(page.listing.indexing);
});

it("keeps the page's own canonical without one", async () => {
  read.db = reader(null);
  const {metadata} = await resolvePublicRoute(`${page.path}?`.slice(0, -2));
  expect(metadata.alternates?.canonical).toBe(`${brand.web.origin}${page.path}`);
});
