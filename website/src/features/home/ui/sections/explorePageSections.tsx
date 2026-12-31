import {
  CatchAppCaptureImage,
  CatchButton,
  CatchCardGrid,
  CatchChip,
  CatchPageTabBar,
  CatchSearchField,
  CatchStack,
  CatchText,
  type CatchBandAction,
  type CatchCardGridEmpty,
} from "@catch/web-ui";
import {discoveryPagesCopy} from "@content/discovery/discoveryPages";
import {explorePageCopy as copy} from "@content/explorePage";
import {homeFormats} from "@content/homePage";
import {interpolateContent as fill} from "@content/interpolate";
import {captureSlot, type CaptureSlots} from "../../../../shared/media/captureSlot";
import {CityAlertsCapture, cityAlertsAnchor} from "../../../discovery/ui/CityAlertsCapture";
import {DiscoveryDock} from "../../../discovery/ui/DiscoveryDock";
import {DiscoveryOrganisers} from "../../../discovery/ui/DiscoveryOrganisers";
import {organizerGridItems, planGridItems} from "../../../discovery/model/discoveryCards";
import {CitySiteChrome} from "./cityChrome";
import type {ExploreFilters, ExploreView, ExploreWhen} from "../../model/exploreModel";
import type {ExplorePageController} from "../../controllers/useExplorePageController";

type Explore = ExplorePageController;
const whens: ExploreWhen[] = ["any", "today", "weekend", "week"];
const formats: ExploreFilters["format"][] = ["all", ...homeFormats.map((item) => item.format)];
const formatLabel = (value: ExploreFilters["format"]) =>
  value === "all" ? copy.formats.everything : homeFormats.find((item) => item.format === value)?.name ?? value;
/** The results band's anchor: the phone action bar and the empty window's hosts link scroll to it. */
const resultsAnchor = "explore-results";

/**
 * The page's headline, by what it leads with: what's on, the next two weeks, nothing yet, or launching soon.
 * It reads only these fields, so the release smoke's contract test can drive every state and view.
 */
export function exploreHeading(explore: {
  state: Explore["state"]; city: Pick<Explore["city"], "label">; filters: Pick<Explore["filters"], "view">;
  liveCity: Pick<NonNullable<Explore["liveCity"]>, "label"> | null; firstHosts: boolean;
  /** A city not open yet with no host listed. */
  nobodyJoining?: boolean;
}): {kicker: string; title: string; lead: string} {
  const city = explore.city.label;
  const plansView = explore.filters.view === "plans";
  if (explore.state === "soon") {
    return {kicker: copy.soonKicker, title: fill(copy.soonTitle, {city}),
      lead: explore.liveCity ? fill(explore.nobodyJoining ? copy.soonLeadNoHosts : copy.soonLead, {liveCity: explore.liveCity.label}) : copy.soonLeadAlone};
  }
  if (plansView && explore.state === "quiet") return {kicker: copy.quiet.kicker, title: fill(copy.quiet.title, {city}), lead: copy.quiet.lead};
  if (plansView && explore.state === "empty" && explore.firstHosts) {
    return {kicker: fill(copy.eyebrow, {city}), title: fill(copy.firstHostsTitle, {city}), lead: copy.soonLeadAlone};
  }
  if (plansView && explore.state === "empty") return {kicker: fill(copy.eyebrow, {city}), title: fill(copy.liveNoPlans, {city}), lead: copy.liveNoPlansBody};
  return {kicker: fill(copy.eyebrow, {city}), title: fill(copy.title, {city}), lead: copy.lead};
}

/** The headline's actions: the live city and the host way in for a city not open; the hosts and the capture for an empty window. */
function exploreActions(explore: Explore): CatchBandAction[] | undefined {
  // The bands below carry both ways on, each beside what it is about.
  if (explore.joining && explore.meanwhile.length) return undefined;
  if (explore.state === "soon") {
    return [
      ...(explore.liveCity ? [{label: fill(copy.liveCityAction, {city: explore.liveCity.label}), href: explore.cityHref(explore.liveCity.slug)}] : []),
      {label: fill(copy.soonHostAction, {city: explore.city.label}), href: "/host/#start", variant: "secondary"},
    ];
  }
  if (explore.state === "empty" && explore.filters.view === "plans" && explore.firstHosts) {
    return [{label: copy.getNotified, href: `#${cityAlertsAnchor}`},
      {label: fill(copy.firstHostsAction, {city: explore.city.label}), href: "/host/start/", variant: "secondary"}];
  }
  if (explore.state === "empty" && explore.filters.view === "plans") {
    return [{label: copy.seeHosts, href: explore.organizersHref}, {label: copy.getNotified, href: `#${cityAlertsAnchor}`, variant: "secondary"}];
  }
  return undefined;
}

/** One row of choice chips (the board's filter pills), as the homepage's plan filters draw them; on a phone it scrolls sideways, so the plans stay in reach. */
function ChipRow<T extends string>({label, values, selected, name, dot, onChanged}: {
  label: string; values: readonly T[]; selected: T; name: (value: T) => string;
  dot?: (value: T) => ExploreFilters["format"] | undefined; onChanged: (value: T) => void;
}) {
  return (
    <CatchStack aria-label={label} direction="row" gap={8} role="radiogroup" scrollOnCompact wrap>
      {values.map((value) => {
        const accent = dot?.(value);
        return (
          <CatchChip colourWhenSelected dot={accent === undefined || accent === "all" || accent === "other" ? undefined : accent} key={value} kind="choice"
            label={name(value)} onPressed={() => onChanged(value)} selected={selected === value} />
        );
      })}
    </CatchStack>
  );
}

/**
 * The Plans and Organizers tabs, the format pills and, for plans, the date
 * pills; then search and the honest count. The plans of an open city with
 * none keep only the tabs: every pill would list nothing. So does a quiet week
 * or a waiting city with only a few things to list.
 */
function ExploreFilterBar({explore}: {explore: Explore}) {
  const {filters} = explore;
  const tabs = (
    <CatchPageTabBar
      label={copy.view.label}
      onChanged={(view) => explore.update({view: view as ExploreView})}
      options={explore.tabs}
      selected={filters.view}
    />
  );
  if (!explore.showFilters || (explore.state === "empty" && filters.view === "plans")) return tabs;
  const leading = explore.state === "full" || explore.state === "filtered";
  return (
    <CatchStack gap={12}>
      {tabs}
      <ChipRow dot={(value) => value} label={copy.formats.label} name={formatLabel} onChanged={(format) => explore.update({format})}
        selected={filters.format} values={formats} />
      {explore.showWhen ? (
        <ChipRow label={copy.when.label} name={(when) => copy.when[when]} onChanged={(when) => explore.update({when})} selected={filters.when} values={whens} />
      ) : null}
      <CatchSearchField
        copy={{searchLabel: copy.search.label, clearTooltip: (query) => fill(copy.search.clear, {query}), closeSearchLabel: copy.search.close}}
        onSubmitted={(query) => explore.update({query: query.trim()})}
        placeholder={copy.search.placeholder}
        semanticLabel={copy.search.label}
        value={filters.query}
      />
      {/* The count only where it is news: never “0 plans” for a city that is waiting. */}
      {leading ? <CatchText aria-live="polite" as="p" tone="secondary" variant="body-small">{explore.summary}</CatchText> : null}
    </CatchStack>
  );
}

/**
 * What an empty grid says: a filter miss offers Clear filters; a city that
 * is waiting (not open yet, or nothing listed) says so, never "0 plans";
 * an open city's empty window has its headline instead.
 */
function exploreEmpty(explore: Explore): CatchCardGridEmpty | undefined {
  const city = explore.city.label;
  if (explore.unavailable) return {title: copy.unavailable, message: copy.unavailableBody};
  const clear = <CatchButton label={copy.clear} onPressed={explore.clear} variant="secondary" />;
  if (explore.filters.view === "organizers") {
    return explore.filtered ? {title: copy.noOrganizers, message: fill(copy.noOrganizersBody, {city}), actions: clear} :
      {title: fill(copy.soonNoOrganizers, {city}), message: copy.soonNoOrganizersBody,
        actions: explore.firstHosts ? <CatchButton href="/host/start/" label={fill(copy.firstHostsAction, {city})} variant="secondary" /> : undefined};
  }
  if (explore.filtered && explore.state !== "empty") return {title: copy.noPlans, message: copy.noPlansBody, actions: clear};
  if (explore.state === "soon") return {title: fill(copy.soonNoPlans, {city}), message: copy.soonNoPlansBody};
  return undefined;
}

/** The headline band: the plans or the organizers, as the board's card grid with the filters between. */
function ExploreResults({explore}: {explore: Explore}) {
  const heading = exploreHeading(explore);
  // The board's kicker colors: coral over an empty window, pink otherwise.
  const kickerAccent = explore.state === "empty" || explore.state === "soon" ? "coral" as const : undefined;
  const shared = {
    actions: exploreActions(explore),
    // A waiting city's hosts and the open city's plans follow, so its empty list says nothing here.
    empty: explore.joining ? undefined : exploreEmpty(explore),
    filters: explore.joining ? undefined : <ExploreFilterBar explore={explore} />,
    id: resultsAnchor,
    kicker: heading.kicker,
    kickerAccent,
    lead: heading.lead,
    level: 1 as const,
    title: heading.title,
  };
  if (explore.unavailable) return <CatchCardGrid {...shared} items={[]} kind="plan" />;
  return explore.filters.view === "organizers" && !explore.joining ?
    <CatchCardGrid {...shared} columns={4} items={organizerGridItems(explore.organizers)} kind="org" /> :
    <CatchCardGrid {...shared} columns={3} items={planGridItems(explore.plans)} kind="plan" />;
}

/** Under the plans of an open city: who runs them as the kit's Follow cards on the tint panel, and the way to all of them in the Organizers tab. */
function ExploreHosts({explore}: {explore: Explore}) {
  if (explore.filters.view !== "plans" || !explore.hosts.length) return null;
  const band = explore.state === "full" ? copy.hosts.full : explore.state === "quiet" ? copy.hosts.quiet :
    explore.state === "empty" ? {kicker: fill(copy.hosts.empty.kicker, {city: explore.city.label}), title: copy.hosts.empty.title} : null;
  if (!band) return null;
  return (
    <DiscoveryOrganisers action={explore.moreHosts ? {label: copy.hosts.seeAll, href: explore.organizersHref} : undefined} cards={explore.hosts}
      kicker={band.kicker} title={band.title} />
  );
}

/** A city not open yet with only a few names: each host as a Follow card, then the card that asks for more. */
function ExploreJoining({explore}: {explore: Explore}) {
  if (!explore.joining) return null;
  const city = explore.city.label;
  const {claim, kicker, title, titleNone} = copy.soonHosts;
  return (
    <DiscoveryOrganisers cards={explore.organizers}
      claim={{title: fill(claim.title, {city}), body: claim.body, action: {label: claim.action, href: "/host/#start"}}}
      kicker={fill(kicker, {city})} title={explore.organizers.length ? title : titleNone} />
  );
}

/** What's on now in the open city, for a city not open yet: three real plans. */
function ExploreMeanwhile({explore}: {explore: Explore}) {
  const {liveCity, meanwhile} = explore;
  if (!liveCity || !meanwhile.length) return null;
  return (
    <CatchCardGrid
      actions={[{label: fill(copy.liveCityAction, {city: liveCity.label}), href: explore.cityHref(liveCity.slug), variant: "secondary"}]}
      items={planGridItems(meanwhile)}
      kicker={copy.meanwhile.kicker}
      kind="plan"
      title={fill(copy.meanwhile.title, {city: liveCity.label})}
    />
  );
}

/**
 * Explore and the city pages (the PlaybookExplore board): a city's plans and
 * organizers from its cityPlans read model, with Plans and Organizers as
 * tabs, filtered by format, date and search; the hosts under the plans on
 * the tint panel; and, when the week is quiet, the window is empty, a filter
 * finds no plans or the city is not open yet, the WhatsApp band for new plans beside this page
 * open in Safari. A city not open yet shows who is joining and what is on in
 * the open city before that band.
 * Then the footer and the phone action bar. It arranges library parts and
 * binds the controller's view of the city to them (D18).
 */
export function ExplorePageSections({captures = {}, explore}: {captures?: CaptureSlots; explore: Explore}) {
  // Without plans the phone bar's main action is the sign-up, never a list with nothing in it.
  const dock = explore.noPlans ? {href: `#${cityAlertsAnchor}`, label: copy.getNotified} : {href: `#${resultsAnchor}`, label: discoveryPagesCopy.dock.explore};
  const screen = captureSlot(captures, "guest-web-whats-on");
  return (
    <CitySiteChrome cities={explore.cities} city={explore.city} discovery={explore.discovery}
      dock={<DiscoveryDock {...dock} message={explore.notifyMessage} />}
      exploreHref={explore.exploreHref} onChooseCity={explore.chooseCity} showWhatsOn={explore.showWhatsOn}>
      <ExploreResults explore={explore} />
      <ExploreHosts explore={explore} />
      <ExploreJoining explore={explore} />
      <ExploreMeanwhile explore={explore} />
      {explore.capture ? (
        <CityAlertsCapture interests={explore.notify.interests} place={explore.notify.place}
          media={screen ? <CatchAppCaptureImage {...screen} caption={undefined} size="md" /> : undefined} />
      ) : null}
    </CitySiteChrome>
  );
}
