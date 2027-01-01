import {foundingCitiesFrom, noFoundingPlaces, type FoundingPlaces} from "../features/marketing/model/foundingPlaces";
import {guessCity} from "./cityGuess";
import {memoizeFor, publicReader} from "./publicCatalog";
import {withinReadDeadline, type PublicReader} from "./repositories/publicReader";

/** One counter per founding city; far above the catalog's size, so none is dropped. */
const counterLimit = 100;
/** A host page never waits longer than this for its counts; it renders without them. */
export const FOUNDING_PLACES_DEADLINE_MS = 1_500;
/** How long one server instance reuses a read: a place taken shows within a minute. */
export const FOUNDING_PLACES_MEMO_MS = 60_000;

/** The public founding-host counters: counts only, no organizer or owner. */
export async function readFoundingCounters(db: PublicReader): Promise<readonly unknown[]> {
  const counters = await db.collection("publicFoundingHostOffers").limit(counterLimit).get();
  return counters.docs.map((document) => document.data());
}

const readSharedCounters = memoizeFor(FOUNDING_PLACES_MEMO_MS, async () => readFoundingCounters(await publicReader()));

/**
 * Every city's founding places and the visitor's likely city, for the pages
 * that offer them. These pages are never cached, so the first HTML carries the
 * strip and nothing moves when the page wakes up. Counts that can't be read in
 * time read as no offer: the page never fails, or promises a place, over them.
 */
export async function foundingPlacesFor(headers: Headers, read: () => Promise<readonly unknown[]> = readSharedCounters,
  now: number = Date.now()): Promise<FoundingPlaces> {
  try {
    const cities = foundingCitiesFrom(await withinReadDeadline(read(), FOUNDING_PLACES_DEADLINE_MS), now);
    return cities.length ? {cities, guess: guessCity(headers).slug} : noFoundingPlaces;
  } catch {
    return noFoundingPlaces;
  }
}
