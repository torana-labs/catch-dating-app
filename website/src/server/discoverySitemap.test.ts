// @vitest-environment node
import fs from "node:fs";
import {describe, expect, it} from "vitest";
import {websiteCities} from "../content/markets";
import {readIndexedDiscoveryPaths, readIndexedOrganizerPaths} from "./discoverySitemap";
import type {PublicReader} from "./repositories/publicReader";

const indore = JSON.parse(fs.readFileSync(
  new URL("../../../contracts/fixtures/valid/city_plans_doc.json", import.meta.url), "utf8")) as Record<string, unknown>;
const indoreCity = websiteCities.find((city) => city.slug === "indore")!;

function reader(docs: Record<string, unknown>, fail = false): PublicReader {
  return {
    collection: (name: string) => ({
      doc: (id: string) => ({
        get: async () => {
          if (fail) throw new Error("unavailable");
          const data = docs[`${name}/${id}`];
          return {id, exists: data !== undefined, data: () => data};
        },
      }),
    }),
  } as unknown as PublicReader;
}

describe("readIndexedDiscoveryPaths", () => {
  it("lists only the format pages each city's document indexes, and none for a city without one", async () => {
    const formatPages = indore.formatPages as Record<string, {indexing: string}>;
    expect(formatPages.runClubs.indexing).toBe("index, follow");
    const paths = await readIndexedDiscoveryPaths(reader({[`cityPlans/${indoreCity.marketSlug}`]: indore}));
    expect(paths.filter((path) => !path.startsWith("/new-to-"))).toEqual(["/indore/run-clubs/"]);
    const withoutDocuments = await readIndexedDiscoveryPaths(reader({}));
    expect(withoutDocuments.filter((path) => !path.startsWith("/new-to-"))).toEqual([]);
  });

  it("lists every website city's new-to-the-city page, with or without its document (owner approval, 18 Nov 2026)", async () => {
    const newToCity = websiteCities.map((city) => `/new-to-${city.slug}/`);
    const paths = await readIndexedDiscoveryPaths(reader({[`cityPlans/${indoreCity.marketSlug}`]: indore}));
    expect(paths.filter((path) => path.startsWith("/new-to-"))).toEqual(newToCity);
    await expect(readIndexedDiscoveryPaths(reader({}))).resolves.toEqual(newToCity);
  });

  it("throws when the documents cannot be read, so the sitemap answers 503", async () => {
    await expect(readIndexedDiscoveryPaths(reader({}, true))).rejects.toThrow();
  });
});

describe("readIndexedOrganizerPaths", () => {
  const page = (id: string, hostname?: string) => {
    const data = JSON.parse(fs.readFileSync(
      new URL("../../../contracts/fixtures/valid/organizer_public_page_doc.json", import.meta.url), "utf8")) as Record<string, unknown>;
    return {id, data: () => ({...data, organizerId: id, path: `/organizers/${id}/`,
      customDomain: hostname ? {hostname, origin: `https://${hostname}`} : null})};
  };
  /** As Firestore orders by a field: only the documents that carry it. */
  const pages = (docs: ReturnType<typeof page>[], fail = false) => {
    const query = (rows: typeof docs) => ({limit: () => query(rows), startAfter: () => query([]), get: async () => {
      if (fail) throw new Error("unavailable");
      return {size: rows.length, docs: rows};
    }});
    return {collection: () => ({orderBy: (field: string) => {
      expect(field).toBe("customDomain.hostname");
      return query(docs.filter((doc) => doc.data().customDomain));
    }})} as unknown as PublicReader;
  };
  const organizers = [
    {path: "/organizers/lantern-lane/", eventPaths: ["/events/lantern-1/"], indexed: true},
    {path: "/organizers/harbour-line/", eventPaths: ["/events/harbour-1/"], indexed: true},
    {path: "/organizers/quiet-club/", eventPaths: [], indexed: false},
  ];

  it("leaves out a page live on the organizer's own address and keeps its events", async () => {
    const db = pages([page("lantern-lane", "www.example-events.test"), page("harbour-line")]);
    expect(await readIndexedOrganizerPaths(db, organizers))
      .toEqual(["/organizers/harbour-line/", "/events/lantern-1/", "/events/harbour-1/"]);
  });

  it("lists it again once the address is suspended, and throws when that cannot be read", async () => {
    expect(await readIndexedOrganizerPaths(pages([page("lantern-lane")]), organizers)).toContain("/organizers/lantern-lane/");
    await expect(readIndexedOrganizerPaths(pages([], true), organizers)).rejects.toThrow();
  });
});
