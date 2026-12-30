// @vitest-environment node
import fs from "node:fs";
import {brand} from "@catch/brand";
import {NextRequest} from "next/server";
import {afterEach, describe, expect, it, vi} from "vitest";
vi.mock("server-only", () => ({}));
const site = vi.hoisted(() => ({production: true, db: null as unknown}));
vi.mock("./publicEnvironment", () => ({validatePublicRuntimeEnvironment: () => undefined, productionIndexing: () => site.production}));
vi.mock("./websiteSecrets", () => ({readWebsiteSecret: async () => null}));
vi.mock("./publicCatalog", async (load) => ({...await load<typeof import("./publicCatalog")>(), publicReader: async () => {
  if (site.db instanceof Error) throw site.db;
  return site.db;
}}));
import {proxy} from "../../proxy";
import {organizerCanonicalUrl} from "../features/ownDomain/model/mainSite";
import {assembleOrganizerDetailCatalog} from "./publicCatalog";
import {assembleOwnDomainPage, isServedHostname, ownDomainHostname, ownDomainMetadata} from "./ownDomainPage";
import type {PublicReader} from "./repositories/publicReader";

type Row = Record<string, unknown>;
const hostname = "www.example-events.test";
const origin = `https://${hostname}`;
const fixture = () => JSON.parse(fs.readFileSync(
  new URL("../../../contracts/fixtures/valid/organizer_public_page_doc.json", import.meta.url), "utf8")) as Row;
const readAt = Date.parse("2026-12-29T00:00:00Z");

function organizer(id: string, customDomain?: Row | null, indexing?: string): Row {
  const page = fixture();
  const path = `/organizers/${id}/`;
  delete page.customDomain;
  Object.assign(page, {organizerId: id, path, legacyPaths: []}, customDomain === undefined ? {} : {customDomain});
  Object.assign(page.listing as Row, {id, path}, indexing ? {indexing} : {});
  return page;
}
const live = {hostname, origin};
function reader(pages: Row[]) {
  const queries: [string, string, unknown][] = [];
  const at = (row: Row, field: string) => field.split(".").reduce<unknown>((value, key) => (value as Row | null | undefined)?.[key], row);
  const query = (rows: Row[]): object => ({
    where: (field: string, operator: string, value: unknown) => {
      queries.push([field, operator, value]);
      return query(rows.filter((row) => operator === "==" ? at(row, field) === value : (at(row, field) as unknown[] | undefined)?.includes(value)));
    },
    limit: (count: number) => query(rows.slice(0, count)),
    get: async () => ({size: rows.length, docs: rows.map((row) => ({id: row.organizerId, data: () => row}))}),
  });
  return {queries, db: {collection: (name: string) => {
    expect(name).toBe("organizerPublicPage");
    return query(pages);
  }} as unknown as PublicReader};
}
afterEach(() => {site.production = true; site.db = null;});

describe("the hostname in the path", () => {
  it.each(["WWW.example-events.test", "example-events.test", "localhost", "127.0.0.1", "www.example-events.test:443", "www..test",
    "-www.example-events.test", "www-.example-events.test", "www.example-events.test.", "www.example_club.test", "xn--abc.example-events.test",
    "*.example-events.test", "%77ww.example-events.test", `${"a".repeat(64)}.example-events.test`, `${"a.".repeat(130)}test`, "www.example-events.t"])(
    "refuses %s", (value) => {
      expect(isServedHostname(value)).toBe(false);
      expect(ownDomainHostname(`/site/${value}`)).toBeNull();
    });
  it("reads one hostname, with or without the last slash, and leaves other paths alone", () => {
    expect(ownDomainHostname(`/site/${hostname}`)).toBe(hostname);
    expect(ownDomainHostname(`/site/${hostname}/`)).toBe(hostname);
    for (const path of ["/", "/site/", `/site/${hostname}/more`, `/sites/${hostname}`]) expect(ownDomainHostname(path)).toBeUndefined();
  });
});

describe("finding the page", () => {
  it("reads the one page that names the address", async () => {
    const {db, queries} = reader([organizer("lantern-lane", live), organizer("harbour-line")]);
    const own = await assembleOwnDomainPage(db, hostname, readAt);
    expect(own).toMatchObject({origin, readAt, page: {organizerId: "lantern-lane"}, listing: {id: "lantern-lane"}});
    expect(queries).toEqual([["customDomain.hostname", "==", hostname]]);
  });
  it.each([
    ["no page names it", [organizer("harbour-line")]],
    ["it was suspended, so the page no longer names it", [organizer("lantern-lane")]],
    ["the page says it has none", [organizer("lantern-lane", null)]],
    ["two pages name it", [organizer("lantern-lane", live), organizer("harbour-line", live)]],
    ["the page names another origin", [organizer("lantern-lane", {hostname, origin: "https://www.other-club.test"})]],
  ])("finds nothing when %s", async (_, pages) => {
    expect(await assembleOwnDomainPage(reader(pages).db, hostname, readAt)).toBeNull();
  });
  it("reads nothing for a malformed address", async () => {
    const {db, queries} = reader([organizer("lantern-lane", live)]);
    expect(await assembleOwnDomainPage(db, `${hostname}:443`, readAt)).toBeNull();
    expect(queries).toEqual([]);
  });
});

describe("search", () => {
  const metadataFor = async (indexing: string) =>
    ownDomainMetadata((await assembleOwnDomainPage(reader([organizer("lantern-lane", live, indexing)]).db, hostname, readAt))!);

  it("points both the own address and the main site's page at the own address", async () => {
    expect((await metadataFor("index, follow")).alternates?.canonical).toBe(`${origin}/`);
    const own = await assembleOrganizerDetailCatalog(reader([organizer("lantern-lane", live)]).db, "/organizers/lantern-lane/", readAt);
    expect(own?.catalog).toHaveProperty("ownOrigin", origin);
    expect(organizerCanonicalUrl("/organizers/lantern-lane/", origin)).toBe(`${origin}/`);
    // Without an address of its own, or once it is suspended, the main site's page is the one to keep.
    const main = await assembleOrganizerDetailCatalog(reader([organizer("lantern-lane")]).db, "/organizers/lantern-lane/", readAt);
    expect(main?.catalog).not.toHaveProperty("ownOrigin");
    expect(organizerCanonicalUrl("/organizers/lantern-lane/", undefined)).toBe(`${brand.web.origin}/organizers/lantern-lane/`);
  });
  it("is indexable only when the organizer page is, on production", async () => {
    expect((await metadataFor("index, follow")).robots).toBe("index, follow");
    expect((await metadataFor("noindex, follow")).robots).toBe("noindex, follow");
    site.production = false;
    expect((await metadataFor("index, follow")).robots).toBe("noindex, follow");
  });
  it("keeps preview images on the main site", async () => {
    const [image] = (await metadataFor("index, follow")).openGraph?.images as {url: string}[];
    expect(new URL(image.url).origin).toBe(brand.web.origin);
  });
});

describe("the answer's status", () => {
  const ask = (path: string, headers: Record<string, string> = {}, method = "GET") =>
    proxy(new NextRequest(`https://${brand.web.domain}${path}`, {method, headers: {host: brand.web.domain, ...headers}}));

  it("serves a live address, marked for the one-minute cache", async () => {
    site.db = reader([organizer("lantern-lane", live)]).db;
    const answer = await ask(`/site/${hostname}`);
    expect(answer.status).toBe(200);
    expect(answer.headers.get("x-catch-public-page")).toBe("1");
    expect(answer.headers.get("x-robots-tag")).toBeNull();
    expect((await ask(`/site/${hostname}`, {}, "POST")).headers.get("x-catch-public-page")).toBeNull();
  });
  it.each([["unknown", [organizer("harbour-line")], hostname], ["suspended", [organizer("lantern-lane")], hostname],
    ["shared by two", [organizer("lantern-lane", live), organizer("harbour-line", live)], hostname],
    ["malformed", [organizer("lantern-lane", live)], "WWW.example-events.test"]])(
    "answers an address that is %s with an uncached 404", async (_, pages, name) => {
      site.db = reader(pages).db;
      const answer = await ask(`/site/${name}`);
      expect(answer.status).toBe(404);
      expect(answer.headers.get("cache-control")).toBe("private, no-store");
      expect(answer.headers.get("x-robots-tag")).toBe("noindex, nofollow");
    });
  it("answers 503 when the page cannot be read", async () => {
    site.db = new Error("unavailable");
    const answer = await ask(`/site/${hostname}`);
    expect(answer.status).toBe(503);
    expect(answer.headers.get("cache-control")).toBe("private, no-store");
  });
  it("never lets a Host or X-Forwarded-Host choose the page", async () => {
    const {db, queries} = reader([organizer("lantern-lane", live)]);
    site.db = db;
    expect((await ask("/site/www.other-club.test", {"x-forwarded-host": hostname})).status).toBe(404);
    expect(queries).toEqual([["customDomain.hostname", "==", "www.other-club.test"]]);
    // A request that arrives under the organizer's own Host is not one of ours, so it never reaches the page.
    const direct = await ask(`/site/${hostname}`, {host: hostname});
    expect(new URL(direct.headers.get("x-middleware-rewrite") ?? "").pathname).toBe("/private-page/custom_domain");
    expect(queries).toHaveLength(1);
  });
});
