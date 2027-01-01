import {Timestamp} from "firebase-admin/firestore";
import {logger} from "firebase-functions";
import {canonicalMarkets} from "../../../platform/locations/marketConfig";
import {validateCityPlansDocument} from
  "../../../platform/generated/validators/cityPlansDocument";
import {validateOrganizerDirectoryDocument} from
  "../../../platform/generated/validators/organizerDirectoryDocument";
import {collections as publicPageCollections, liveMarkets} from
  "../publicPages/rebuild";
import {publicOrganizerAuthorized} from "../publicPages/publicReadPolicy";
import {projectPublicOrganizer, type HostListing} from
  "../publicPages/publicOrganizer";
import {discoveryRulesOf, readDiscoverySettings} from
  "../../../domain/discovery/discoveryPolicy";
import {
  buildCityPlans,
  type CityMarket,
  type CityOrganizerPage,
  type CityPlanSources,
  type CityPlans,
} from "./cityPlansModel";
import {
  applyFormatPageIndexingOverride,
  readFormatPageIndexingOverride,
  type FormatPageIndexingOverride,
} from "./indexingOverride";
import {
  buildOrganizerDirectory,
  type DirectoryPage,
  type OrganizerDirectory,
} from "./organizerDirectoryModel";
import {errorFacts} from "../../../platform/callables/errorFacts";

type Firestore = FirebaseFirestore.Firestore;

export const cityPlansCollection = "cityPlans";
export const organizerDirectoryCollection = "organizerDirectory";

/** Launched and planned markets each have a city document. */
export const cityMarkets: readonly CityMarket[] = canonicalMarkets
  .flatMap((market) => market.launchStatus === "launched" ||
    market.launchStatus === "planned" ? [{slug: market.slug,
      label: market.label, launchStatus: market.launchStatus}] : []);

// Past these a city fails closed rather than show a partial page.
const organizerPageReadBound = 500;
const joiningOrganizerReadBound = 200;

export class CityPlansReadBoundError extends Error {
  constructor(collection: string, citySlug: string) {
    super(`${collection} for ${citySlug} exceed the city plans read bound.`);
  }
}

export function cityMarket(slug: unknown): CityMarket | null {
  return cityMarkets.find((market) => market.slug === slug) ?? null;
}

const pageFields = ["organizerId", "path", "identity", "upcomingEvents",
  "followerCount", "claim", "womenLed", "legacyPaths", "pastMoments",
  "listing.slug", "listing.authority"] as const;

/** One read of a city's pages feeds its plans and its directory. */
type CityPage = CityOrganizerPage & DirectoryPage;
type CitySources = CityPlanSources & {organizerPages: readonly CityPage[]};

async function readCityPages(
  db: Firestore, market: CityMarket
): Promise<CityPage[]> {
  const snapshot = await db.collection(publicPageCollections.organizerPages)
    .where("identity.citySlug", "==", market.slug)
    .limit(organizerPageReadBound + 1)
    .select(...pageFields)
    .get();
  if (snapshot.size > organizerPageReadBound) {
    throw new CityPlansReadBoundError("organizerPublicPage", market.slug);
  }
  return snapshot.docs.map((doc) => doc.data() as CityPage);
}

/**
 * Reads what one city shows: its organizer pages, who is joining if it has
 * not launched, and Settings → Discovery. Every read starts after `now`, so a rebuild with a
 * later `now` never read older settings than one with an earlier `now`.
 */
export async function readCityPlanSources(
  db: Firestore, market: CityMarket, now: number
): Promise<CitySources> {
  const discovery = discoveryRulesOf(await readDiscoverySettings(db));
  if (market.launchStatus === "launched") {
    return {market, now, joiningOrganizers: [], discovery,
      organizerPages: await readCityPages(db, market)};
  }
  const snapshot = await db.collection("organizers")
    .where("publicPage.citySlug", "==", market.slug)
    .where("publicPage.publishStatus", "==", "published")
    .limit(joiningOrganizerReadBound + 1)
    .get();
  if (snapshot.size > joiningOrganizerReadBound) {
    throw new CityPlansReadBoundError("organizers", market.slug);
  }
  // The same publication rules as an organizer page, with this city treated
  // as live: everything but the market gate must pass.
  const eligible = new Set([market.slug]);
  const joiningOrganizers = snapshot.docs.flatMap((doc): HostListing[] => {
    const listing = projectPublicOrganizer(doc.id, doc.data(), eligible);
    return listing ? [listing] : [];
  });
  const joiningPages = new Set(snapshot.docs.filter((doc) =>
    publicOrganizerAuthorized(doc.data(), liveMarkets)).map((doc) => doc.id));
  return {market, now, organizerPages: [], joiningOrganizers, joiningPages,
    discovery};
}

/** A city document that breaks its contract is never stored. */
export function contractValidCityPlans(
  plans: CityPlans, builtAt: Timestamp
): boolean {
  if (validateCityPlansDocument({...plans, builtAt})) return true;
  logger.error("City plans break their contract.", {
    citySlug: plans.citySlug, errors: validateCityPlansDocument.errors});
  return false;
}

// Firestore holds a document to 1 MiB. Its own overhead stays well inside the
// difference.
const directoryByteBound = 900_000;

/**
 * A directory that breaks its contract, or would not fit, is never stored: the
 * city keeps its last one, and its plans are unaffected.
 */
export function storableDirectory(
  directory: OrganizerDirectory, builtAt: Timestamp
): boolean {
  const bytes = Buffer.byteLength(JSON.stringify(directory));
  const valid = validateOrganizerDirectoryDocument({...directory, builtAt});
  if (valid && bytes <= directoryByteBound) return true;
  logger.error("Organizer directory cannot be stored.", {
    citySlug: directory.citySlug, bytes,
    errors: valid ? null : validateOrganizerDirectoryDocument.errors});
  return false;
}

export type CityCommit = "written" | "superseded" | "invalid";

/**
 * Writes one city, its plans and its organizer directory, in a transaction:
 * a rebuild that read its sources before the stored document's build changes
 * nothing, so a slow rebuild cannot overwrite newer plans. Every committed
 * rebuild writes, which moves builtAt forward even when nothing else changed.
 * The owner's format page override (`config/discoveryIndexing`) is read with
 * the sources unless the caller already read it for several cities.
 */
export async function rebuildCityPlans(
  db: Firestore, market: CityMarket, now: () => number = Date.now,
  override?: FormatPageIndexingOverride
): Promise<CityCommit> {
  const readStart = now();
  const indexing = override ?? await readFormatPageIndexingOverride(db);
  const sources = await readCityPlanSources(db, market, readStart);
  const plans = applyFormatPageIndexingOverride(
    buildCityPlans(sources), indexing);
  const directory = buildOrganizerDirectory(market, sources.organizerPages);
  const builtAt = Timestamp.fromMillis(readStart);
  if (!contractValidCityPlans(plans, builtAt)) return "invalid";
  const directoryStorable = storableDirectory(directory, builtAt);
  const ref = db.collection(cityPlansCollection).doc(market.slug);
  return db.runTransaction(async (tx) => {
    const current = await tx.get(ref);
    const storedAt = current.get("builtAt");
    if (storedAt instanceof Timestamp && storedAt.toMillis() > readStart) {
      return "superseded";
    }
    tx.set(ref, {...plans, builtAt});
    if (directoryStorable) {
      tx.set(db.collection(organizerDirectoryCollection).doc(market.slug),
        {...directory, builtAt});
    }
    return "written";
  });
}

export interface CityRebuildSummary {
  results: Record<string, CityCommit>;
  failed: string[];
}

/** Rebuilds the named cities, or every city. */
export async function rebuildCities(
  db: Firestore, slugs?: Iterable<string>, now?: () => number
): Promise<CityRebuildSummary> {
  const wanted = slugs ? new Set(slugs) : null;
  const summary: CityRebuildSummary = {results: {}, failed: []};
  // One read of the owner's override serves every city in this rebuild.
  const override = await readFormatPageIndexingOverride(db);
  for (const market of cityMarkets) {
    if (wanted && !wanted.has(market.slug)) continue;
    try {
      summary.results[market.slug] =
        await rebuildCityPlans(db, market, now, override);
    } catch (error) {
      summary.failed.push(market.slug);
      logger.error("City plans rebuild failed.",
        {citySlug: market.slug, error: errorFacts(error)});
    }
  }
  return summary;
}
