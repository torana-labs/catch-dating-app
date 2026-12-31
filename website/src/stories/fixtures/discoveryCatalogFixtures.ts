import {homeStoryReadAt, mumbaiLiveCatalog, puneLaunchingSoonCatalog} from "./homeCatalogs";
import type {HomeCatalog} from "../../features/home/model/homeTypes";
import {
  discoveryFormatKeys,
  discoveryFormatSlugs,
  type DiscoveryCityFields,
  type DiscoveryFormatKey,
  type DiscoveryFormatPage,
  type DiscoveryOrganizer,
  type DiscoveryPlan,
} from "../../features/discovery/model/discoveryTypes";

/**
 * Story and test catalogs with the cityPlans document's 30-day and
 * city-by-format fields, built on the homepage's Mumbai and Pune fixtures.
 * The counts are fixture values for the layout, as the document would
 * carry them; no page writes a figure of its own.
 */

/** The fixture plans' discovery formats, as functions/src/domain/discovery/discoveryFormats.ts tags them. */
const planFormats: Readonly<Record<string, readonly DiscoveryFormatKey[]>> = {
  "thursday-pub-quiz": ["quizNights"],
  "strangers-supper": ["supper"],
  "carter-road-run": ["runClubs"],
  "bandra-pub-crawl": ["nightlife"],
  "pickleball-social": ["racketSports", "pickleball"],
  "saturday-game-night": ["quizNights"],
  "run-and-rave": ["runClubs", "nightlife"],
  "sunday-board-games": [],
  "doubles-ladder": ["racketSports", "pickleball"],
  "rooftop-social": ["nightlife"],
  "long-table-supper": ["supper"],
};
const organizerFormats: Readonly<Record<string, readonly DiscoveryFormatKey[]>> = {
  "harbour-line-quizzers": ["quizNights"],
  "khar-table": ["supper"],
  "driftwood-bay-runners": ["runClubs"],
  "night-shift-socials": ["nightlife", "runClubs"],
  "dink-and-drink": ["racketSports", "pickleball"],
  "bandra-book-swap": ["books"],
  "jacaranda-park-runners": ["runClubs"],
  "pune-board-gamers": [],
};

/** A format page as formatPageIndexingFor decides it: 3+ organizers or 5+ plans, whether or not the city has launched. */
const page = (format: DiscoveryFormatKey, organizerCount: number, upcomingEventCount: number, freeEventCount: number): DiscoveryFormatPage => ({
  slug: discoveryFormatSlugs[discoveryFormatKeys.indexOf(format)],
  organizerCount,
  upcomingEventCount,
  freeEventCount,
  indexing: organizerCount >= 3 || upcomingEventCount >= 5 ? "index, follow" : "noindex, follow",
});

function formatPages(counts: Partial<Record<DiscoveryFormatKey, [number, number, number]>>) {
  return Object.fromEntries(discoveryFormatKeys.map((format) => {
    const [organizers, upcoming, free] = counts[format] ?? [0, 0, 0];
    return [format, page(format, organizers, upcoming, free)];
  })) as Record<DiscoveryFormatKey, DiscoveryFormatPage>;
}

/** Sample women-led tags for the layout: one plan and its organizer. */
const womenLedPlans = new Set(["pickleball-social"]);
const womenLedOrganizers = new Set(["dink-and-drink"]);

function withDiscovery(catalog: HomeCatalog, fields: DiscoveryCityFields): HomeCatalog {
  const plans: DiscoveryPlan[] = catalog.plans.plans.map((plan) => ({...plan, discoveryFormats: planFormats[plan.eventId] ?? [], womenLed: womenLedPlans.has(plan.eventId)}));
  const organizers: DiscoveryOrganizer[] = catalog.plans.organizers.map((organizer) =>
    ({...organizer, discoveryFormats: organizerFormats[organizer.organizerId] ?? [], womenLed: womenLedOrganizers.has(organizer.organizerId)}));
  return {...catalog, plans: {...catalog.plans, ...fields, plans, organizers}};
}

const monthWindowEnd = new Date(homeStoryReadAt + 30 * 864e5).toISOString();

/** Mumbai with its format pages: run clubs and nightlife above the indexing bar, pickleball and the rest below it. */
export const mumbaiDiscoveryCatalog = withDiscovery(mumbaiLiveCatalog, {
  monthWindowEnd,
  upcomingEvents30d: 23,
  hasUpcomingMonth: true,
  monthCountsComplete: true,
  formatPages: formatPages({
    runClubs: [4, 6, 2], nightlife: [3, 5, 0], quizNights: [2, 4, 1], supper: [2, 3, 0],
    racketSports: [1, 2, 0], pickleball: [1, 2, 0], books: [1, 0, 0],
  }),
  womenLedPlanCount: 1,
});

/** Mumbai with nothing this week: only the supper nine days out, the week quiet. */
export const mumbaiQuietCatalog: HomeCatalog = (() => {
  const later = mumbaiDiscoveryCatalog.plans.plans.filter((plan) => plan.eventId === "long-table-supper");
  return {...mumbaiDiscoveryCatalog, plans: {...mumbaiDiscoveryCatalog.plans, plans: later, planCount: later.length}};
})();

const areaVenues: Readonly<Record<string, string>> = {
  "thursday-pub-quiz": "Lantern Lane Tavern, Khar", "strangers-supper": "Long Table House, Khar", "pickleball-social": "Andheri Courts, Andheri West",
  "run-and-rave": "Sea Face Steps, Worli, Mumbai", "sunday-board-games": "Harbour Room, Pali Hill",
};

/** Mumbai whose venues name their neighborhoods, as an imported plan's address does. */
export const mumbaiAreasCatalog: HomeCatalog = {...mumbaiDiscoveryCatalog, plans: {...mumbaiDiscoveryCatalog.plans,
  plans: mumbaiDiscoveryCatalog.plans.plans.map((plan) => ({...plan, location: areaVenues[plan.eventId] ?? plan.location}))}};

/** Mumbai with nothing in the next 30 days: What's on leaves the header. */
export const mumbaiEmptyMonthCatalog: HomeCatalog = {
  ...mumbaiDiscoveryCatalog,
  plans: {...mumbaiDiscoveryCatalog.plans, plans: [], planCount: 0, upcomingEvents30d: 0, hasUpcomingMonth: false} as HomeCatalog["plans"],
};

/** Pune, not open yet: its format pages follow the same bar as a launched city's (owner decision, 17 Nov 2026). */
export const puneDiscoveryCatalog = withDiscovery(puneLaunchingSoonCatalog, {
  monthWindowEnd,
  upcomingEvents30d: 0,
  hasUpcomingMonth: false,
  monthCountsComplete: true,
  formatPages: formatPages({runClubs: [3, 0, 0]}),
  womenLedPlanCount: 0,
});
