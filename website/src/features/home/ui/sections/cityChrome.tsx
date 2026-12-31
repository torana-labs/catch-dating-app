import {CatchButton} from "@catch/web-ui";
import {homePageCopy as copy} from "@content/homePage";
import {interpolateContent as fill} from "@content/interpolate";
import {countryName} from "@content/markets";
import {guestAppHref, siteFooterCopy} from "@content/site";
import type {ReactNode} from "react";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain, type SiteFooterCity} from "../../../../shared/site";
import type {CityDiscoveryLinks} from "../../../discovery/model/discoveryModel";
import {cityChromeLinks, cityPagePath} from "../../model/cityLinks";
import {citiesHref, cityFooterNote, cityGroups} from "../../model/homeModel";

export {citiesHref, cityChromeLinks, cityPagePath};
import {CityPicker} from "./CityPicker";
import type {HomeCity} from "../../model/homeTypes";

// A link button's press only navigates.
const follow = () => undefined;

/**
 * The footer's Cities column: open cities with their honest note, one
 * "launching soon" line for each country with no city open, then More cities.
 */
export function footerCities(cities: readonly HomeCity[]): SiteFooterCity[] {
  const groups = cityGroups(cities, countryName);
  return [
    ...cities.filter((item) => item.status === "live")
      .map((item) => ({href: cityPagePath(item.slug), label: item.label, soon: false, note: cityFooterNote(item)})),
    ...groups.filter((group) => !group.anyLive)
      .map((group) => ({href: citiesHref, label: fill(siteFooterCopy.countrySoon, {country: group.name}), soon: false})),
    {href: citiesHref, label: siteFooterCopy.moreCities, soon: false},
  ];
}

/**
 * The header and footer around a city's page (Explore and the city pages).
 * The header is the one public header, as on the homepage: the city picker
 * with each city's status sits left of Get the app. The footer lists every
 * city, the ones not open marked soon.
 */
export function CitySiteChrome({appHref = guestAppHref, children, cities, city, discovery, dock, exploreHref, onChooseCity, showWhatsOn = true}: {
  /** Where Get the app goes: the guest app page (/app/), or on the homepage itself its own band. */
  appHref?: string;
  children: ReactNode;
  cities: readonly HomeCity[];
  city: HomeCity;
  /** The city's new-to-the-city page and format pages that exist, linked from the header and footer. */
  discovery?: CityDiscoveryLinks;
  /** The phone action bar, after the footer. */
  dock?: ReactNode;
  exploreHref: string;
  onChooseCity: (slug: string) => void;
  /**
   * The header's and footer's What's on link. A city with nothing to list
   * hides it (showWhatsOnFor); shown when unknown.
   */
  showWhatsOn?: boolean;
}) {
  const links = cityChromeLinks(city, discovery);
  return <>
    <PublicSiteHeader
      actions={<CityPicker cities={cities} onChoose={onChooseCity} selected={city} />}
      // A phone has room for the picker or this button: there it is in the menu, and the page's bar carries the sign-up.
      menuLinks={[{href: appHref, label: copy.header.app}]}
      newToCity={links.newToCity}
      showWhatsOn={showWhatsOn}
      whatsOnHref={exploreHref}
      wideActions={<CatchButton href={appHref} label={copy.header.app} onPressed={follow} size="sm" />}
    />
    <WebsitePageMain id="top">{children}</WebsitePageMain>
    <PublicSiteFooter appHref={appHref} cities={footerCities(cities)} cityFormats={links.cityFormats} exploreHref={exploreHref} showWhatsOn={showWhatsOn} />
    {dock}
  </>;
}
