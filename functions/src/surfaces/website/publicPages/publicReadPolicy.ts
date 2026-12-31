import {canonicalMarkets, isLiveMarket} from
  "../../../platform/locations/marketConfig";

/**
 * Publication authorization for the public page read models, the only place
 * the website's publication rules are decided (projections.test.ts).
 */
export type PublicDocument = Record<string, unknown>;

export function object(value: unknown): PublicDocument | null {
  return value !== null && typeof value === "object" &&
    !Array.isArray(value) ? value as PublicDocument : null;
}

export function publicDocumentId(value: unknown): value is string {
  return typeof value === "string" &&
    /^[A-Za-z0-9][A-Za-z0-9_-]{0,179}$/u.test(value);
}

export function organizerPath(value: unknown): value is string {
  return typeof value === "string" && value.length <= 240 &&
    /^\/organizers\/(?:[a-z0-9-]+\/){1,2}$/u.test(value);
}

export function synthetic(data: PublicDocument): boolean {
  return data.synthetic === true || data.dataOrigin === "catchDemo" ||
    data.seedPrefix != null || data.scenario != null ||
    data.demoOps != null || data.demoOpsId != null ||
    data.demoOpsCommand != null;
}

/**
 * Cities open to hosts before guests can find them. An organizer who runs
 * their own page there needs it for bookings, so it opens from its link; no
 * recommendation, directory or sitemap names it.
 */
const hostOnlyMarkets: ReadonlySet<string> = new Set(canonicalMarkets
  .filter((market) => market.eventCreatable && !isLiveMarket(market))
  .map((market) => market.slug));
const ownerRun = new Set(["userCreated", "claimed", "transferred"]);

/**
 * Check publication independently of indexing and native app discovery. A
 * listing nobody has claimed is public only in a live city.
 */
export function publicOrganizerAuthorized(
  raw: unknown,
  liveMarkets: ReadonlySet<string>
): boolean {
  const data = object(raw);
  if (!data || synthetic(data) || data.archived === true ||
      data.status === "archived") return false;
  const page = object(data.publicPage);
  const claim = object(data.claim);
  const ownership = object(data.ownership);
  if (page?.publishStatus !== "published" ||
      !organizerPath(page.canonicalPath) ||
      !["unclaimed", "claimPending", "claimed", "verified"]
        .includes(String(claim?.state)) ||
      !["programmatic", "userCreated", "claimed", "transferred"]
        .includes(String(ownership?.state)) ||
      !["noindex", "indexReady", "indexed"]
        .includes(String(page.indexStatus)) ||
      !["index, follow", "noindex, follow"]
        .includes(String(page.robots))) return false;
  const market = String(page.citySlug ?? data.location ?? "")
    .trim().toLowerCase();
  return liveMarkets.has(market) || hostOnlyMarkets.has(market) &&
    ownerRun.has(String(ownership?.state));
}

/** No legacy missing-publication fallback and no authentication grant. */
export function publicEventAuthorized(id: unknown, raw: unknown): boolean {
  const data = object(raw);
  if (!publicDocumentId(id) || !data || synthetic(data) ||
      data.publicationState !== "published" ||
      data.status !== "active") return false;
  return publicDocumentId(data.organizerId);
}

/** Was public until its organizer called it off. People still open its link,
 * so it keeps a page that says so; no list, index or booking takes it.
 */
export function publicEventCancelled(id: unknown, raw: unknown): boolean {
  const data = object(raw);
  return data?.status === "cancelled" &&
    publicEventAuthorized(id, {...data, status: "active"});
}

/** A link-only event keeps its own page for people with the link, but no
 * list, index or recommendation names it. Missing listing reads as listed.
 */
export function publicEventListed(raw: unknown): boolean {
  return object(raw)?.listing !== "link";
}

/** Public links must not carry embedded credentials or active schemes. */
export function publicHttpsUrl(value: unknown): string | null {
  if (typeof value !== "string" || value.length > 4096) return null;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && !url.username && !url.password ?
      url.href : null;
  } catch {
    return null;
  }
}
