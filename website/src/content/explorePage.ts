import {brand} from "./brand.ts";

// Copy for the Website v2 Explore page and its city pages (CAT-261): plans and
// organizers in one place, from the city's cityPlans read model.
export const explorePageCopy = {
  eyebrow: "Explore {city}",
  title: "What’s on in {city}",
  lead: "Plans for the next two weeks, and the hosts who run them.",
  soonTitle: `${brand.name} is coming to {city}`,
  soonLead: "Hosts here are setting up their first plans. Here’s who’s joining, and what’s on in {liveCity} meanwhile.",
  /** The same city before any host is listed there: no line about who is joining. */
  soonLeadNoHosts: "No plans here yet. See what’s on in {liveCity} meanwhile.",
  /** The lead when no other city is open to point to. */
  soonLeadAlone: "Hosts here are setting up their first plans.",
  /** A city not yet open, with no plans and no filter set: waiting, not a filter miss. */
  soonNoPlans: "No plans in {city} yet.",
  soonNoPlansBody: "Hosts here are setting up their first plans. Check back soon.",
  soonNoOrganizers: "No organizers in {city} yet.",
  soonNoOrganizersBody: "The first hosts here will show up as soon as they join.",
  /** An open city with nothing in the next two weeks and no filter set. */
  liveNoPlans: "Nothing on in {city} in the next two weeks.",
  liveNoPlansBody: "New plans go up as hosts add them. See who hosts here, or check back soon.",
  /**
   * An open city where no host has published yet: nothing to see is news to a
   * guest, but to a host weighing whether to start here it reads as a closed
   * shop, so it says the first hosts are on their way and offers them the trial.
   */
  firstHostsTitle: "{city}’s first plans are on the way.",
  firstHostsAction: "Host in {city}? Start free trial",
  /** The empty window's two ways on: the hosts to follow, and the WhatsApp capture. */
  seeHosts: "See who hosts here",
  getNotified: "Get notified",
  /** An open city with nothing this week: the next two weeks instead, never “0 plans” (the 14-day rule). */
  quiet: {
    kicker: "Next two weeks",
    title: "Coming up in {city}",
    lead: "Nothing is on this week yet, so here’s what’s next. New plans go up as hosts add them.",
  },
  /** The hosts band under the plans, by what the page leads with. */
  hosts: {
    full: {kicker: "The hosts", title: "Who runs them"},
    quiet: {kicker: "Follow a host", title: "Hear about their next plan first."},
    empty: {kicker: "Hosts in {city}", title: "Follow them for their next plan."},
    seeAll: "See all organizers",
  },
  /** A city not open yet: its kicker, and the way in for a host there. */
  soonKicker: "Launching soon",
  soonHostAction: "Host in {city}? Start free trial",
  /** Who is joining a city not open yet, and the card that asks for more hosts there. */
  soonHosts: {
    kicker: "Hosts in {city}",
    title: "Who’s joining",
    /** Nobody has joined yet: the card stands alone. */
    titleNone: "The first hosts here",
    claim: {title: "Host in {city}?", body: "Be one of the first hosts here.", action: "Start free trial"},
  },
  /** The open city's next plans, on the page of a city not open yet. */
  meanwhile: {kicker: "Meanwhile", title: "What’s on in {city}"},
  search: {label: "Search plans and organizers", placeholder: "A plan, an organizer or a place", clear: "Clear {query}", close: "Close search"},
  view: {label: "Show", plans: "Plans", organizers: "Organizers"},
  when: {label: "When", any: "Next two weeks", today: "Today", weekend: "This weekend", week: "Next 7 days"},
  formats: {label: "Format", everything: "Everything"},
  planCount: "{count} plans",
  planCountOne: "1 plan",
  organizerCount: "{count} organizers",
  organizerCountOne: "1 organizer",
  noPlans: "No plans match these filters.",
  noPlansBody: "Try another date or format, or clear the search.",
  noOrganizers: "No organizers match this search.",
  noOrganizersBody: "Try another name, or see every organizer in {city}.",
  clear: "Clear filters",
  unavailable: "We couldn’t load plans right now.",
  unavailableBody: "Please try again in a moment. Your filters are kept.",
  liveCityAction: "See what’s on in {city}",
  meta: {
    title: `What’s on in {city} | ${brand.name}`,
    description: "Runs, dinners, games and nights out in {city} over the next two weeks, and the hosts who run them.",
    twitterDescription: `What’s on in {city}: hosted plans on ${brand.name}.`,
  },
} as const;
