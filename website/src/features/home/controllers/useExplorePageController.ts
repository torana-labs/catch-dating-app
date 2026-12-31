import {explorePageCopy as copy} from "@content/explorePage";
import {interpolateContent as fill} from "@content/interpolate";
import {useEffect, useMemo} from "react";
import {trackMarketingEvent} from "../../../shared/analytics/analytics";
import {cityAlertsCopy} from "@content/discovery/cityAlerts";
import {exploreAlertInterests} from "../../discovery/model/cityAlertsModel";
import {discoveryOrganizerCard, discoveryPlanCard} from "../../discovery/model/discoveryCards";
import {cityDiscoveryLinks, cityHasNoPlans, showWhatsOnFor} from "../../discovery/model/discoveryModel";
import {cityOrganizers} from "../model/homeDiscovery";
import {weekPlans} from "../model/homeModel";
import type {HomeCatalog} from "../model/homeTypes";
import {trackOrganizerSearchAppearances} from "../../organizers/model/analytics";
import {cityPagePath} from "../ui/sections/cityChrome";
import {
  exploreFiltersFromSearch,
  exploreSearchFor,
  filterOrganizers,
  filterPlans,
  type ExploreFilters,
  type ExploreView,
} from "../model/exploreModel";

const count = (n: number, one: string, many: string) => n === 1 ? one : fill(many, {count: n});

/**
 * What the page leads with (the PlaybookExplore board's states):
 * - `full`: plans this week, listed with the rest of the next two weeks;
 * - `quiet`: nothing this week, so the next two weeks (the owner's 14-day rule), never "0 plans";
 * - `empty`: nothing in the next two weeks, whatever filter the address carries, so the hosts to follow and the WhatsApp capture;
 * - `soon`: a city not open yet, with who is joining;
 * - `filtered`: a search or filter the visitor set, with its count;
 * - `unavailable`: nothing could be read.
 *
 * The list is the union's one source: the release smoke's contract test
 * walks every state, so a new one cannot lead with copy the smoke rejects.
 */
export const exploreStates = ["full", "quiet", "empty", "soon", "filtered", "unavailable"] as const;
export type ExploreState = (typeof exploreStates)[number];

/** A search counts who its first results showed; each one is a request to the server. */
const countedSearchResults = 20;

/** How many organizers the hosts band under the plans shows before "See all organizers". */
const hostsBandSize = 4;

/** Fewer plans or organizers than this are read at a glance, so a quiet or waiting city shows no filters over them. */
const filtersWorthShowing = 6;

/**
 * Explore's state lives in its URL, so a filtered view is a link: city in the
 * path (a city page), and q, format, when and show in the query. Filters
 * replace the URL in place; a city change loads that city's page.
 */
export function useExplorePageController(catalog: HomeCatalog, location: {pathname: string; search: string},
  navigate: (href: string, options?: {replace?: boolean}) => void) {
  const {plans, readAt, selected: city} = catalog;
  const filters = useMemo(() => exploreFiltersFromSearch(location.search), [location.search]);
  const matchedPlans = useMemo(() => filterPlans(plans.plans, filters, readAt, city.timezone),
    [plans.plans, filters, readAt, city.timezone]);
  // Only the organizers Settings → Discovery lets the city pages show.
  const matchedOrganizers = useMemo(() => filterOrganizers(cityOrganizers(plans), filters),
    [plans, filters]);
  const thisWeek = useMemo(() => weekPlans(plans.plans, readAt), [plans.plans, readAt]);
  const update = (change: Partial<ExploreFilters>) => {
    const next = {...filters, ...change};
    navigate(`${location.pathname}${exploreSearchFor(next, location.search)}`, {replace: true});
    // The filter choices, never the search words: only whether there were any, and whether anything matched.
    trackMarketingEvent("explore_filters_applied", {format: next.format, when: next.when, view: next.view,
      has_query: next.query !== "", city: city.slug,
      has_results: (next.view === "organizers" ? filterOrganizers(cityOrganizers(plans), next) :
        filterPlans(plans.plans, next, readAt, city.timezone)).length > 0});
  };
  const filtered = filters.query !== "" || filters.format !== "all" || filters.when !== "any";
  // What the visitor's own search showed: the organizers listed, or the ones behind the plans listed.
  const search = exploreSearchFor(filters);
  useEffect(() => {
    if (!filtered) return;
    const shown = filters.view === "organizers" ?
      matchedOrganizers.filter((organizer) => organizer.path).map((organizer) => organizer.organizerId) :
      matchedPlans.map((plan) => plan.organizer.organizerId);
    trackOrganizerSearchAppearances([...new Set(shown)].slice(0, countedSearchResults), `${city.slug}${search}`);
  }, [filtered, filters.view, matchedOrganizers, matchedPlans, city.slug, search]);
  const live = plans.status === "live";
  const unavailable = catalog.phase === "unavailable";
  const noPlans = cityHasNoPlans(catalog);
  const plansView = filters.view === "plans";
  // No filter is why a city without plans shows none, so its plans view stays "empty" under any filter.
  const state: ExploreState = unavailable ? "unavailable" : !live ? "soon" : noPlans && plansView ? "empty" : filtered ? "filtered" :
    thisWeek.length ? "full" : matchedPlans.length ? "quiet" : "empty";
  const viewHref = (view: ExploreView) => `${location.pathname}${exploreSearchFor({...filters, view}, location.search)}`;
  const everyOrganizer = cityOrganizers(plans);
  const listed = plansView ? plans.plans.length : everyOrganizer.length;
  /** A city not open yet with only a few names: the page shows them all at once, with no tabs or filters. */
  const joining = state === "soon" && !filtered && everyOrganizer.length < filtersWorthShowing;
  const organizerCards = matchedOrganizers.map((organizer) => discoveryOrganizerCard(organizer, city));
  return {
    city,
    cities: catalog.cities,
    liveCity: catalog.liveCity,
    live,
    unavailable,
    state,
    /** Nothing in the next two weeks, so the plan filters and links to the plans would open empty lists. */
    noPlans,
    /** The WhatsApp band: whenever the city's week is quiet or empty, it is not open, or a filter found no plans. */
    capture: !unavailable && (noPlans || state === "quiet" || state === "soon" || (plansView && matchedPlans.length === 0)),
    showWhatsOn: showWhatsOnFor(catalog),
    filters,
    filtered,
    joining,
    /** The format pills and search: always once a filter is set, so it can be cleared, and wherever there is enough to narrow. */
    showFilters: filtered || (state !== "quiet" && state !== "soon") || listed >= filtersWorthShowing,
    /** The date pills: in a quiet week every one of them would list nothing. */
    showWhen: plansView && (thisWeek.length > 0 || filters.when !== "any"),
    /** The open city's next plans, for a city not open yet. */
    meanwhile: state === "soon" && catalog.liveCity ?
      (catalog.liveCityPlans ?? []).map((plan) => discoveryPlanCard(plan, catalog.liveCity!.timezone)) : [],
    // Beyond today, plans carry their date, so the next two weeks read in order.
    plans: matchedPlans.map((plan) => discoveryPlanCard(plan, city.timezone, filters.when !== "today")),
    organizers: organizerCards,
    /** An open city where no host has published yet: its first hosts are on their way. */
    firstHosts: live && everyOrganizer.length === 0,
    nobodyJoining: state === "soon" && everyOrganizer.length === 0,
    /** The hosts band under the plans: the first few organizers, and a way to see them all. */
    hosts: organizerCards.slice(0, hostsBandSize),
    moreHosts: organizerCards.length > hostsBandSize,
    /**
     * Plans and Organizers as tabs, each a link to its own view. The count of
     * the view shown is the summary line's; the tab bar's dimmed counts fall
     * short of AA contrast on its track, so the tabs carry none.
     */
    tabs: (["plans", "organizers"] as const).map((view) => ({
      value: view,
      label: copy.view[view],
      href: viewHref(view),
    })),
    organizersHref: viewHref("organizers"),
    summary: filters.view === "plans" ? count(matchedPlans.length, copy.planCountOne, copy.planCount) :
      count(matchedOrganizers.length, copy.organizerCountOne, copy.organizerCount),
    exploreHref: cityPagePath(city.slug),
    cityHref: cityPagePath,
    /** The city's new-to-the-city page and its format pages that exist, for the header and footer. */
    discovery: cityDiscoveryLinks(catalog),
    /** The WhatsApp form's city_alerts lead: this page, and the format filter's interest. */
    notify: {place: {citySlug: city.slug, cityLabel: city.label, sourcePage: location.pathname, entry: "ex-wa"},
      interests: exploreAlertInterests(filters.format)},
    /** What the phone action bar's WhatsApp button types: new plans in the city. */
    notifyMessage: fill(cityAlertsCopy.message, {city: city.label}),
    update,
    clear: () => update({query: "", format: "all", when: "any"}),
    /** Another city keeps the filters on its own page. */
    chooseCity: (slug: string) => {
      if (slug !== city.slug) navigate(`${cityPagePath(slug)}${exploreSearchFor(filters)}`);
    },
  };
}

export type ExplorePageController = ReturnType<typeof useExplorePageController>;
