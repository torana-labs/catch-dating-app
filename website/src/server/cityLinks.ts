import {cache} from "react";
import {websiteCities} from "../content/markets";
import type {MarketCity} from "../content/markets/types";
import {cityDiscoveryLinks, showWhatsOnFor} from "../features/discovery/model/discoveryModel";
import {cityChromeLinks, cityPagePath} from "../features/home/model/cityLinks";
import {homeCatalogFromPlans} from "../features/home/model/homeCatalog";
import type {SiteCityLinks} from "../shared/site";
import {publicReader} from "./publicCatalog";
import {cityPlansAt, findCityPlans} from "./repositories/publicPageRepository";
import {withinReadDeadline, type PublicReader} from "./repositories/publicReader";

/** The website city an event or an organizer names, by its label, an alias or its slug. */
function cityNamed(name: string, cities: readonly MarketCity[]): MarketCity | undefined {
  const key = name.trim().toLocaleLowerCase("en");
  return key ? cities.find((city) => [city.label, city.slug, city.marketSlug, ...city.aliases]
    .some((label) => label.toLocaleLowerCase("en") === key)) : undefined;
}

/**
 * The pages one city has, for the header and footer of an event or organizer
 * page: one cityPlans document. Nothing when the city is not on the website or
 * could not be read, and the page keeps the links every page has.
 */
export async function assembleCityLinks(db: PublicReader | null, name: string, readAt: number,
  cities: readonly MarketCity[] = websiteCities): Promise<SiteCityLinks | undefined> {
  const city = cityNamed(name, cities);
  if (!db || !city) return undefined;
  const document = await withinReadDeadline(findCityPlans(db, city.marketSlug)).catch(() => null);
  if (!document) return undefined;
  const catalog = homeCatalogFromPlans([city], [cityPlansAt(document, readAt)], city.slug, readAt);
  return {
    ...cityChromeLinks(catalog.selected, cityDiscoveryLinks(catalog)),
    ...(showWhatsOnFor(catalog) ? {whatsOnHref: cityPagePath(city.slug)} : {}),
  };
}

export const readCityLinks = cache(async (name: string) =>
  assembleCityLinks(await publicReader().catch(() => null), name, Date.now()));
