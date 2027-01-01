import {cityAlertsCopy} from "@content/discovery/cityAlerts";
import {cityFormatPageCopy as copy} from "@content/discovery/cityFormatPage";
import {discoveryPagesCopy} from "@content/discovery/discoveryPages";
import {discoveryFormatCopy} from "@content/discovery/discoveryFormats";
import {interpolateContent as fill} from "@content/interpolate";
import {whatsappChatHref} from "@content/site";
import {useMemo, useState} from "react";
import type {HomeCatalog} from "../../home/model/homeTypes";
import {shortWhen} from "../../home/model/homeModel";
import {cityPagePath} from "../../home/ui/sections/cityChrome";
import {cityAlertInterests} from "../model/cityAlertsModel";
import {discoveryOrganizerCard, discoveryPlanCard, unclaimedOrganizerListing} from "../model/discoveryCards";
import {
  cityDiscoveryLinks,
  cityFormatModel,
  cityFormatPageStatus,
  cityFormatPath,
  cityHasNoPlans,
  filterFormatPlans,
  newToCityPath,
  type CityFormatFilter,
} from "../model/discoveryModel";
import type {DiscoveryFormatKey} from "../model/discoveryTypes";
import {cityAlertsAnchor} from "../ui/CityAlertsCapture";

/** The plans band's anchor, which the phone action bar scrolls to. */
export const cityFormatPlansAnchor = "plans";

const lowerFirst = (text: string) => text.charAt(0).toLocaleLowerCase("en-IN") + text.slice(1);

/**
 * The city-by-format page (/<city>/<format>/, the PlaybookCityFormat board)
 * from the selected city's cityPlans read model. Every count is the
 * backend's (formatPages: organizers, plans and free plans in the next 30
 * days); the plans and organizers are the read model's own, tagged with the
 * format. Indexed pages get the full layout; below the bar (the backend says
 * noindex) the page is the board's thin state.
 */
export function useCityFormatPageController(catalog: HomeCatalog, format: DiscoveryFormatKey, navigate: (href: string) => void) {
  const [filter, setFilter] = useState<CityFormatFilter>("all");
  const model = useMemo(() => cityFormatModel(catalog, format), [catalog, format]);
  const status = cityFormatPageStatus(catalog, format);
  const city = catalog.selected;
  const words = discoveryFormatCopy[format];
  const tokens = {format: words.name, formatLower: lowerFirst(words.name), city: city.label};
  const count = (value: number) => model.countsComplete === false ? fill(copy.stats.atLeast, {count: value}) : String(value);
  const page = model.page;
  const shownPlans = filterFormatPlans(model.plans, filter, city.timezone);
  const noPlans = cityHasNoPlans(catalog);
  const firstOrganizer = model.organizers[0];
  const freeAnswer = page && page.freeEventCount > 0 ?
    fill(copy.faq.freeSome, {free: count(page.freeEventCount), upcoming: count(page.upcomingEventCount), plans: words.planMany}) :
    fill(copy.faq.freeNone, {plans: words.planMany});
  return {
    status,
    /** The city's new-to-the-city page and format pages that exist, for the header and footer. */
    discovery: cityDiscoveryLinks(catalog),
    indexed: model.indexed,
    city,
    cities: catalog.cities,
    exploreHref: cityPagePath(city.slug),
    showWhatsOn: model.showWhatsOn,
    /** Another city keeps the format. */
    chooseCity: (slug: string) => {
      if (slug !== city.slug) navigate(cityFormatPath(slug, format));
    },
    hero: {
      kicker: fill(copy.hero.kicker, {city: tokens.city, format: tokens.format}),
      title: fill(copy.hero.title, {format: tokens.format, city: tokens.city}),
      lead: words.lead,
      stats: page ? [
        {figure: count(page.organizerCount), title: page.organizerCount === 1 ? words.organizerOne : words.organizerMany},
        {figure: count(page.upcomingEventCount), title: fill(copy.stats.upcoming, {plans: page.upcomingEventCount === 1 ? words.planOne : words.planMany})},
        {figure: count(page.freeEventCount), title: copy.stats.free},
      ] : [],
    },
    plans: {
      kicker: copy.plans.kicker,
      title: fill(copy.plans.title, {plans: words.planMany}),
      filter,
      setFilter,
      /** The filters only narrow a list: with no plans in the format there is nothing to narrow. */
      filterable: model.plans.length > 0,
      filterLabel: (value: CityFormatFilter) => copy.plans.filters[value],
      filtersLabel: copy.plans.filtersLabel,
      cards: shownPlans.map((plan) => discoveryPlanCard(plan, city.timezone)),
      empty: filter === "all" ?
        {title: fill(copy.plans.empty, {plans: words.planMany}), message: noPlans ? copy.plans.emptyCityBody : fill(copy.plans.emptyBody, {city: city.label}), clear: false} :
        {title: fill(copy.plans.filteredEmpty, {plans: words.planMany}), message: copy.plans.filteredEmptyBody, clear: true},
      clearLabel: copy.plans.clear,
      seeAll: noPlans ? null : {label: fill(copy.plans.seeAll, {city: city.label}), href: cityPagePath(city.slug)},
    },
    organizers: {
      kicker: fill(copy.organizers.kicker, {organizers: words.organizerMany}),
      title: copy.organizers.title,
      lead: copy.organizers.lead,
      cards: model.organizers.map((organizer) => discoveryOrganizerCard(organizer, city)),
      claim: {
        title: "claimTitle" in words ? fill(words.claimTitle, {city: city.label}) :
          fill(copy.organizers.claimTitle, {formatLower: tokens.formatLower, city: city.label}),
        body: copy.organizers.claimBody,
        action: {label: words.joinAction, href: "/host/"},
      },
    },
    firstTime: "firstTime" in words ? {
      kicker: words.firstTime.kicker,
      title: fill(words.firstTime.title, {city: city.label}),
      ticks: words.firstTime.ticks,
    } : null,
    thin: {
      lead: fill(noPlans ? copy.thin.emptyCityLead : copy.thin.lead, {formatLower: tokens.formatLower, city: city.label}),
      ticks: [
        // An organizer who has not claimed their listing carries the unclaimed label here as on the cards.
        ...(model.organizers.length ? model.organizers.slice(0, 3).map((organizer) => [organizer.nextPlan ?
          fill(copy.thin.organizerNext, {name: organizer.name, when: shortWhen(organizer.nextPlan.startTime, city.timezone)}) :
          fill(copy.thin.organizerNoPlan, {name: organizer.name}), unclaimedOrganizerListing(organizer)?.label].filter(Boolean).join(" · ")) :
          [fill(copy.thin.noneYet, {organizers: words.organizerMany})]),
        fill(copy.thin.later, {organizers: words.organizerMany}),
      ],
      actions: [
        ...(firstOrganizer?.path ? [{label: fill(copy.thin.seeOrganizer, {name: firstOrganizer.name}), href: firstOrganizer.path}] : []),
        {label: copy.thin.tellUs, href: whatsappChatHref(fill(copy.thin.tellUsMessage, {formatLower: tokens.formatLower, city: city.label})),
          newTab: true, variant: "secondary" as const},
      ],
      popular: model.popular.length ? {
        title: fill(copy.thin.popularTitle, {city: city.label}),
        rows: model.popular.map((item) => ({title: item.label, value: count(item.count)})),
      } : null,
    },
    more: {
      kicker: copy.more.kicker,
      title: copy.more.title,
      links: [...model.links.map((link) => ({label: link.label, href: link.href})),
        {label: copy.more.newToCity, href: newToCityPath(city.slug)}],
    },
    faq: {
      kicker: fill(copy.faq.kicker, {format: tokens.format, city: city.label}),
      title: fill(copy.faq.title, {format: tokens.format, city: city.label}),
      items: [
        {id: "free", question: fill(copy.faq.freeQuestion, {formatLower: tokens.formatLower, city: city.label}), answer: freeAnswer},
        ...("faq" in words ? words.faq.map((item, index) => ({id: `format-${index + 1}`, ...item})) : []),
        {id: "solo", question: copy.faq.soloQuestion, answer: copy.faq.soloAnswer},
        {id: "book-free", question: fill(copy.faq.bookFreeQuestion, {plan: words.planOne}), answer: copy.faq.bookFreeAnswer},
        {id: "start", question: copy.faq.startQuestion, answer: copy.faq.startAnswer},
      ],
    },
    notify: {
      place: {citySlug: city.slug, cityLabel: city.label, sourcePage: cityFormatPath(city.slug, format), entry: "cf-wa"},
      interests: cityAlertInterests([format]),
      message: fill(cityAlertsCopy.formatMessage, {plans: words.planMany, city: city.label}),
      kicker: fill(copy.notify.kicker, {plans: words.planMany}),
      title: copy.notify.title,
    },
    dock: status === "page" && model.plans.length === 0 ? {label: discoveryPagesCopy.dock.notify, href: `#${cityAlertsAnchor}`} :
      {label: fill(discoveryPagesCopy.dock.cityFormat, {plans: words.planMany}), href: `#${cityFormatPlansAnchor}`},
  };
}

export type CityFormatPageController = ReturnType<typeof useCityFormatPageController>;
