import {interpolateContent as fill} from "@content/interpolate";
import {siteFooterCopy, siteHeaderCopy} from "@content/site";
import type {SiteCityLinks} from "../../../shared/site";
import type {CityDiscoveryLinks} from "../../discovery/model/discoveryModel";
import type {HomeCity} from "./homeTypes";

/** Where a city's pages live: its city page for Explore and the footer, the homepage for the picker. */
export const cityPagePath = (slug: string) => ["", encodeURIComponent(slug), ""].join("/");

/**
 * A city's discovery pages in the chrome: "New to <city>" for the header,
 * after What's on, and for the footer's Explore column, then its format
 * pages as the footer's "Things to do in <city>" column. Only pages that
 * exist are linked (cityDiscoveryLinks).
 */
export function cityChromeLinks(city: Pick<HomeCity, "label">, discovery?: CityDiscoveryLinks): Pick<SiteCityLinks, "newToCity" | "cityFormats"> {
  if (!discovery) return {};
  const newToCity = discovery.newToCity ? {href: discovery.newToCity, label: fill(siteHeaderCopy.guest.newToCity, {city: city.label})} : undefined;
  return {
    newToCity,
    cityFormats: {newToCity, title: fill(siteFooterCopy.cityFormats, {city: city.label}), formats: discovery.formats.map(({href, label}) => ({href, label}))},
  };
}
