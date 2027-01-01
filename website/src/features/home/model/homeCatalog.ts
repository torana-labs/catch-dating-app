import {activeFeaturedCity} from "@content/markets";
import type {MarketCity} from "@content/markets/types";
import {upcomingPlans, weekPlans} from "./homeModel";
import type {HomeCatalog, HomeCity, HomeCityPlans} from "./homeTypes";

/** How many of the open city's plans a city not open yet shows: one row. */
const liveCityPlanCount = 3;

/**
 * The homepage catalog from every market city's plans: the cities with their
 * status for the picker, the chosen city (the featured city by default) and
 * the busiest other live city for a launching-soon page. A city with nothing
 * in the next two weeks is never offered: its page has nothing to see.
 */
export function homeCatalogFromPlans(
  cities: readonly MarketCity[], plans: readonly HomeCityPlans[], requestedCity: string | null | undefined, readAt: number,
): HomeCatalog {
  const summaries: HomeCity[] = cities.map((city, index) => ({
    slug: city.slug,
    marketSlug: city.marketSlug,
    label: plans[index].cityLabel,
    status: plans[index].status,
    weekPlanCount: weekPlans(plans[index].plans, readAt).length,
    upcomingPlanCount: upcomingPlans(plans[index].plans, readAt).length,
    timezone: city.timezone,
    countryIsoCode: city.countryIsoCode,
  }));
  const chosen = summaries.findIndex((city) => city.slug === requestedCity);
  const featured = summaries.findIndex((city) => city.slug === activeFeaturedCity.slug);
  const selectedIndex = chosen >= 0 ? chosen : Math.max(0, featured);
  const liveCity = summaries.filter((city, index) => index !== selectedIndex && city.status === "live" && city.upcomingPlanCount > 0)
    .sort((a, b) => b.weekPlanCount - a.weekPlanCount || b.upcomingPlanCount - a.upcomingPlanCount)[0] ?? null;
  const selected = summaries[selectedIndex];
  const liveCityPlans = liveCity && selected.status !== "live" ?
    upcomingPlans(plans[summaries.indexOf(liveCity)].plans, readAt).slice(0, liveCityPlanCount) : [];
  return {readAt, cities: summaries, selected, plans: plans[selectedIndex], liveCity, liveCityPlans};
}
