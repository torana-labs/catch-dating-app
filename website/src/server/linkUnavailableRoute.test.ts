import fs from "node:fs";
import path from "node:path";
import {expect, it, vi} from "vitest";
import {resolvePublicRoute} from "./publicRoute";

// The route reads no record: a catalog or city read here would be a bug.
const reads = vi.hoisted(() => ({catalog: vi.fn(), home: vi.fn()}));
vi.mock("server-only", () => ({}));
vi.mock("./publicCatalog", () => ({readRouteCatalog: reads.catalog}));
vi.mock("./homeCatalog", () => ({readHomeCatalog: reads.home}));
vi.mock("./publicEnvironment", () => ({productionIndexing: () => true}));

const read = (file: string) => fs.readFileSync(path.resolve(__dirname, "../../..", file), "utf8");

type Rewrite = {source?: string; function?: {functionId: string; region: string}};

it("serves a page where the link redirect sends people, reading no record", async () => {
  const target = /LINK_UNAVAILABLE_PATH = "([^"]+)"/u.exec(read("functions/src/publicPages/openLink.ts"))?.[1];
  expect(target).toBe("/link-unavailable/");
  for (const path of ["/link-unavailable/", "/link-unavailable"]) {
    const route = await resolvePublicRoute(path);
    expect(route.page, path).toBe("link_unavailable");
    expect(route.metadata.robots).toBe("noindex, follow");
  }
  expect(reads.catalog).not.toHaveBeenCalled();
  expect(reads.home).not.toHaveBeenCalled();
});

it("answers /go/ links with that redirect on both Hosting setups", () => {
  const live = (JSON.parse(read("firebase.json")) as {hosting: {target: string; rewrites: Rewrite[]}[]})
    .hosting.find((site) => site.target === "marketing");
  const preview = JSON.parse(read("website/next-hosting.preview.json")) as {hosting: {rewrites: Rewrite[]}};
  for (const rewrites of [live?.rewrites ?? [], preview.hosting.rewrites]) {
    expect(rewrites.filter((rewrite) => rewrite.source?.startsWith("/go")))
      .toEqual([{source: "/go/**", function: {functionId: "openLink", region: "asia-south1"}}]);
  }
});
