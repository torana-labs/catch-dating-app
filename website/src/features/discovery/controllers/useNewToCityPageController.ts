import {cityAlertsCopy} from "@content/discovery/cityAlerts";
import {discoveryPagesCopy} from "@content/discovery/discoveryPages";
import {homeFormats, otherFormatPoster} from "@content/homePage";
import {newToCityPageCopy as copy} from "@content/discovery/newToCityPage";
import {interpolateContent as fill} from "@content/interpolate";
import {useMemo} from "react";
import type {HomeCatalog} from "../../home/model/homeTypes";
import {datedWhen, formatGrounds} from "../../home/model/homeModel";
import {cityPagePath} from "../../home/ui/sections/cityChrome";
import {cityAlertsAnchor} from "../ui/CityAlertsCapture";
import {cityAlertInterests} from "../model/cityAlertsModel";
import {discoveryPlanCard} from "../model/discoveryCards";
import {planAreas} from "../model/planAreas";
import {cityDiscoveryLinks, cityHasNoPlans, newcomerFormats, newcomerPlans, newToCityPath, showWhatsOnFor} from "../model/discoveryModel";

/** Fewer areas than this are not a choice, so the section waits. */
const areasWorthShowing = 3;

/** The plans band's anchor, which the hero's first action scrolls to. */
export const newcomerPlansAnchor = "solo";

/**
 * The new-to-the-city page (/new-to-<city>/, the PlaybookNewToCity board)
 * from the selected city's cityPlans read model: this week's plans in the
 * formats where the host makes the groups (or the next two weeks when this
 * week is quiet), the board's authored bands, and the WhatsApp capture for
 * those formats. A city with nothing in the next two weeks leads with the
 * capture in place of the plans.
 */
export function useNewToCityPageController(catalog: HomeCatalog, navigate: (href: string) => void) {
  const city = catalog.selected;
  const found = useMemo(() => newcomerPlans(catalog), [catalog]);
  // People at a table say more than a card of text, so a plan with a photo comes first.
  const first = found.plans.find((plan) => plan.photoUrl?.trim()) ?? found.plans[0];
  const areas = useMemo(() => planAreas(catalog), [catalog]);
  const empty = cityHasNoPlans(catalog);
  const notifyAction = {label: copy.hero.notifyAction, href: `#${cityAlertsAnchor}`};
  return {
    city,
    /** The city's new-to-the-city page and format pages that exist, for the header and footer. */
    discovery: cityDiscoveryLinks(catalog),
    cities: catalog.cities,
    /** Nothing in the city in the next two weeks. */
    empty,
    unavailable: catalog.phase === "unavailable",
    exploreHref: cityPagePath(city.slug),
    showWhatsOn: showWhatsOnFor(catalog),
    chooseCity: (slug: string) => {
      if (slug !== city.slug) navigate(newToCityPath(slug));
    },
    hero: {
      kicker: fill(copy.hero.kicker, {city: city.label}),
      title: empty ? fill(copy.hero.emptyTitle, {city: city.label}) : found.quiet ? copy.hero.quietTitle : copy.hero.title,
      lead: copy.hero.lead,
      actions: empty ? [notifyAction] : [
        {label: found.quiet ? copy.hero.quietPlansAction : copy.hero.plansAction, href: `#${newcomerPlansAnchor}`},
        {...notifyAction, variant: "secondary" as const},
      ],
      /** A real plan from the list, as the board's tilted card; no "came alone" line, which no read model holds. */
      card: first ? {
        label: fill(copy.hero.cardLabel, {city: city.label}),
        title: first.title,
        subtitle: fill(copy.hero.cardSubtitle, {host: first.organizer.name, place: first.location, when: datedWhen(first.startTime, city.timezone)}),
        photo: first.photoUrl,
        poster: {label: homeFormats.find((item) => item.format === first.format)?.poster ?? otherFormatPoster,
          ground: first.format === "other" ? "paper" as const : formatGrounds[first.format]},
        price: first.priceLabel,
      } : null,
    },
    plans: {
      kicker: copy.plans.kicker,
      title: found.quiet ? copy.plans.quietTitle : copy.plans.title,
      lead: copy.plans.lead,
      cards: found.plans.map((plan) => discoveryPlanCard(plan, city.timezone, found.quiet)),
      empty: {title: copy.plans.empty, message: copy.plans.emptyBody},
      seeAll: {label: fill(copy.plans.seeAll, {city: city.label}), href: cityPagePath(city.slug)},
    },
    alone: copy.alone,
    month: {...copy.month, kicker: fill(copy.month.kicker, {city: city.label})},
    trust: {...copy.trust, actionHref: "/safety/"},
    /** The areas plans are in now, each a search that finds at least one; null with too few to choose from. */
    areas: areas.length >= areasWorthShowing ? {...copy.areas,
      links: areas.map((area) => ({label: area, href: `${cityPagePath(city.slug)}?q=${encodeURIComponent(area)}`}))} : null,
    faq: {
      kicker: copy.faq.kicker,
      title: fill(copy.faq.title, {city: city.label}),
      items: copy.faq.items.map((item, index) => ({id: `new-to-city-${index + 1}`, ...item})),
    },
    notify: {place: {citySlug: city.slug, cityLabel: city.label, sourcePage: newToCityPath(city.slug), entry: "nc-wa"},
      interests: cityAlertInterests(newcomerFormats), message: fill(cityAlertsCopy.newcomerMessage, {city: city.label}), kicker: copy.notify.kicker, title: copy.notify.title},
    dock: empty ? {label: discoveryPagesCopy.dock.notify, href: `#${cityAlertsAnchor}`} :
      {label: found.quiet ? discoveryPagesCopy.dock.newToCityQuiet : discoveryPagesCopy.dock.newToCity, href: `#${newcomerPlansAnchor}`},
  };
}

export type NewToCityPageController = ReturnType<typeof useNewToCityPageController>;
