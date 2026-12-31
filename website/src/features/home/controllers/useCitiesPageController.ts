import {citiesPageCopy as copy} from "@content/citiesPage";
import {interpolateContent as fill} from "@content/interpolate";
import {countryName, websiteCities} from "@content/markets";
import {cityDiscoveryLinks, showWhatsOnFor} from "../../discovery/model/discoveryModel";
import {cityFooterNote, cityGroups} from "../model/homeModel";
import type {HomeCatalog, HomeCity} from "../model/homeTypes";
import {cityAlertsAnchor} from "../../discovery/ui/CityAlertsCapture";
import {cityPagePath} from "../ui/sections/cityChrome";

export interface CitiesPageRow {
  slug: string;
  label: string;
  live: boolean;
  /** "2 plans this week", "New", "Launching soon" or "Opens 15 January". */
  note?: string;
  href: string;
  action: string;
}

function launchNote(city: HomeCity) {
  const launchDate = websiteCities.find((item) => item.slug === city.slug)?.launchDate;
  if (!launchDate) return copy.soon;
  const date = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "long", timeZone: "UTC"}).format(new Date(`${launchDate}T00:00:00Z`));
  return fill(copy.opens, {date});
}

/**
 * /cities/: every listed city by country. An open city links its page with
 * its honest count, or its WhatsApp sign-up while it has no plans to see; a
 * city not open links the homepage's launch notice, where people ask to hear
 * when it opens. A country with no city open says so once.
 */
export function useCitiesPageController(catalog: HomeCatalog, navigate: (href: string) => void) {
  const groups = cityGroups(catalog.cities, countryName).map((group) => ({
    ...group,
    note: group.anyLive ? undefined : fill(copy.countrySoon, {country: group.name}),
    rows: group.cities.map((city): CitiesPageRow => {
      const live = city.status === "live";
      const hasPlans = live && city.upcomingPlanCount > 0;
      return {
        slug: city.slug,
        label: city.label,
        live,
        note: live ? cityFooterNote(city) : group.anyLive ? launchNote(city) : undefined,
        href: hasPlans ? cityPagePath(city.slug) : live ? `${cityPagePath(city.slug)}#${cityAlertsAnchor}` : `/?${new URLSearchParams({city: city.slug})}#whats-on`,
        action: hasPlans ? copy.seeWhatsOn : copy.getNotified,
      };
    }),
  }));
  return {
    city: catalog.selected,
    /** The selected city's new-to-the-city page and format pages that exist, for the header and footer. */
    discovery: cityDiscoveryLinks(catalog),
    cities: catalog.cities,
    groups,
    unavailable: catalog.phase === "unavailable",
    exploreHref: cityPagePath(catalog.selected.slug),
    showWhatsOn: showWhatsOnFor(catalog),
    chooseCity: (slug: string) => navigate(cityPagePath(slug)),
  };
}

export type CitiesPageController = ReturnType<typeof useCitiesPageController>;
