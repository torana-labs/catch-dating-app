import type {HomeDiscovery} from "./homeDiscovery";
import type {CatchFormat} from "@catch/web-ui";

/**
 * The homepage's view of one city: the cityPlans read model
 * (contracts/firestore/city_plans.schema.json) without its build stamp, so the
 * server can hand it to the page. The server reader maps the document onto
 * this shape; a type error there means the two have drifted.
 */
export type HomeFormat = CatchFormat | "other";

export interface HomePlan {
  source: "catch" | "external";
  eventId: string;
  path: string;
  title: string;
  format: HomeFormat;
  activityKind: string;
  startTime: string;
  endTime: string | null;
  date: string;
  location: string;
  priceLabel: string;
  photoUrl: string | null;
  spotsLeft: number | null;
  organizer: {organizerId: string; name: string; path: string};
}

export interface HomeOrganizer {
  organizerId: string;
  name: string;
  path: string | null;
  category: string;
  logo: {mode: "monogram"; text: string; status: string; imageUrl?: string};
  formats: HomeFormat[];
  followerCount: number;
  claimState: "unclaimed" | "claimPending" | "claimed" | "verified";
  upcomingPlanCount: number;
  nextPlan: {eventId: string; path: string; title: string; startTime: string; date: string} | null;
}

export interface HomeCityPlans {
  citySlug: string;
  cityLabel: string;
  marketStatus: "launched" | "planned";
  status: "live" | "launchingSoon";
  windowStart: string;
  windowEnd: string;
  planCount: number;
  formatCounts: Record<HomeFormat, number>;
  plans: HomePlan[];
  organizers: HomeOrganizer[];
  /** Settings → Discovery as the city was built with it; absent on an older document or a city built from the catalog. */
  discovery?: HomeDiscovery;
}

/** A city in the picker and the footer. */
export interface HomeCity {
  /** The website's city slug, used in links. */
  slug: string;
  /** The canonical market slug that names the city's read model. */
  marketSlug: string;
  label: string;
  status: HomeCityPlans["status"];
  /** Plans in the next seven days. */
  weekPlanCount: number;
  /** Plans in the next two weeks, the window the city's page lists: none means its page has nothing to see. */
  upcomingPlanCount: number;
  timezone: string;
  /** ISO country code, for grouping cities by country. */
  countryIsoCode: string;
}

export interface HomeCatalog {
  readAt: number;
  cities: HomeCity[];
  selected: HomeCity;
  plans: HomeCityPlans;
  /** The busiest other live city with plans to see, for a launching-soon page; null while no city has any. */
  liveCity: HomeCity | null;
  /** That city's next few plans, for the page of a city not open yet; empty on any other page. */
  liveCityPlans?: HomePlan[];
  /** Set when the selected city's plans could not be read at all. */
  phase?: "unavailable";
}

/** What /api/home-catalog answers: a city's homepage read model, and the network guess when one was asked for. */
export interface HomeCatalogReply {
  readonly catalog: HomeCatalog | null;
  /** The guessed city (null for "Other") and country. Never a location. */
  readonly guess?: {readonly cityId: string | null; readonly slug: string | null; readonly countryIsoCode: string | null};
}
