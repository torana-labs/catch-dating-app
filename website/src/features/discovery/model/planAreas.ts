import {filterPlans} from "../../home/model/exploreModel";
import {upcomingPlans} from "../../home/model/homeModel";
import type {HomeCatalog} from "../../home/model/homeTypes";

/** The most areas one row of buttons shows, the busiest first. */
const areaLimit = 12;

/**
 * The areas the city's coming plans say they are in, busiest first. A plan
 * names its area after the venue ("Carter Road, Bandra"); one that gives only
 * a venue names none, because a venue is not a neighborhood. Every area here
 * finds a plan when Explore searches for it.
 */
export function planAreas(catalog: HomeCatalog): string[] {
  const {readAt, selected} = catalog;
  const plans = upcomingPlans(catalog.plans.plans, readAt);
  const cityNames = new Set([selected.label, selected.slug, "India"].map((name) => name.toLocaleLowerCase("en")));
  const counts = new Map<string, {label: string; count: number}>();
  for (const plan of plans) {
    const parts = plan.location.split(",").map((part) => part.trim()).filter(Boolean).slice(1)
      .filter((part) => !cityNames.has(part.toLocaleLowerCase("en")) && !/\d/u.test(part));
    const area = parts.at(-1);
    if (!area) continue;
    const key = area.toLocaleLowerCase("en");
    counts.set(key, {label: counts.get(key)?.label ?? area, count: (counts.get(key)?.count ?? 0) + 1});
  }
  return [...counts.values()].sort((a, b) => b.count - a.count || a.label.localeCompare(b.label))
    .map((item) => item.label)
    .filter((label) => filterPlans(plans, {query: label, format: "all", when: "any", view: "plans"}, readAt, selected.timezone).length > 0)
    .slice(0, areaLimit);
}
