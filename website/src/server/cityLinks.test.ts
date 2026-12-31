// @vitest-environment node
import fs from "node:fs";
import {describe, expect, it, vi} from "vitest";
import type {PublicReader} from "./repositories/publicReader";

vi.mock("./publicCatalog", () => ({publicReader: vi.fn()}));

import {assembleCityLinks} from "./cityLinks";

const readAt = Date.parse("2026-05-14T00:00:00.000Z");
const indore = JSON.parse(fs.readFileSync(
  new URL("../../../contracts/fixtures/valid/city_plans_doc.json", import.meta.url), "utf8")) as Record<string, unknown>;
const get = vi.fn(async (id: string) => ({id, exists: id === "indore", data: () => indore}));
const reader = {collection: () => ({doc: (id: string) => ({get: () => get(id)})})} as unknown as PublicReader;

describe("a city's links for its event and organizer pages", () => {
  it("links the pages the city has, from its one document", async () => {
    const links = await assembleCityLinks(reader, "Indore", readAt);
    expect(links?.whatsOnHref).toBe("/indore/");
    expect([links?.newToCity?.href, links?.newToCity?.label]).toEqual(["/new-to-indore/", "New to Indore"]);
    expect(links?.cityFormats?.title).toBe("Things to do in Indore");
    expect(links?.cityFormats?.formats.length).toBeGreaterThan(0);
    for (const format of links!.cityFormats!.formats) expect(format.href).toMatch(/^\/indore\/[a-z-]+\/$/u);
    expect(get).toHaveBeenCalledTimes(1);
  });

  it("links What's on only while the city has something to list", async () => {
    const links = await assembleCityLinks(reader, "indore", Date.parse("2027-05-14T00:00:00.000Z"));
    expect(links?.whatsOnHref).toBeUndefined();
    expect(links?.newToCity?.href).toBe("/new-to-indore/");
  });

  it("keeps the usual links for an unknown city, one with no document, or a read that fails", async () => {
    expect(await assembleCityLinks(reader, "Atlantis", readAt)).toBeUndefined();
    expect(await assembleCityLinks(reader, "", readAt)).toBeUndefined();
    expect(await assembleCityLinks(reader, "Pune", readAt)).toBeUndefined();
    expect(await assembleCityLinks(null, "Indore", readAt)).toBeUndefined();
    get.mockRejectedValueOnce(new Error("unavailable"));
    expect(await assembleCityLinks(reader, "Indore", readAt)).toBeUndefined();
  });
});
