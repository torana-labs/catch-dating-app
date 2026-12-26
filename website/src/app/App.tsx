import {CatchLoadingIndicator, CatchPageBody, CatchStack} from "@catch/web-ui";
import {websiteCities} from "@content/markets";
import {cityPlansFromListings} from "../features/home/model/cityPlansFromListings";
import {homeCatalogFromPlans, requestedHomeCity} from "../features/home/model/homeCatalog";
import {organizerDirectoryDestination, retiredMarketingDestination} from "./retiredMarketingRoutes";
import {salesDemoApiFromCallable} from "../features/salesDemo/model/salesDemoModel";
import {invokeSalesDemoCallable} from "../shared/firebase/firebase";
import {captureOfferCredential} from "../features/eventOffers/model/offerCredential";
import {Suspense, useEffect, useMemo, useState, type ComponentType} from "react";
import {PublicEventListingsProvider} from "./PublicEventListingsProvider";
import {usePublicHostListings} from "../features/organizers/controllers/usePublicEventListingsController";
import {BrowserRouter, Navigate, Route, Routes, useLocation, useNavigate, useParams} from "react-router";
import {
  cityForPath,
  getPageKey,
  pageMeta,
  pageMetaForEvent,
  pageMetaForListingRequestsPath,
  pageMetaForWeddingsPath,
  pageMetaForListing,
  pageMetaForPlaybook,
  type PageKey,
} from "./pageMeta";
import {
  useDocumentMeta,
  useHashScroll,
  useMarketingAnalytics,
} from "./usePageLifecycle";
import {isOrganizerSearchPath, marketingRoutePaths} from "./routeRegistry";
import {MarketingConsentBanner} from "../features/marketing/ui/MarketingConsentBanner";
import {publishedLegalContent} from "../content/legal";
import {routeRecoveryCopy} from "../content/routeRecovery";
import {assistanceCredential} from "../features/eventAssistance/model/eventAssistanceModel";
import {householdRsvpCredential} from "../features/householdRsvp/model/householdRsvpModel";
import {programmeLinkCredential, type ProgrammeLinkCredential} from "../features/programmes/model/programmeLinkModel";
import {claimRouteStateForLocation} from "../features/claims/model/claimRouting";
import {
  buildPublicEventDetailRecords,
  getEventDetailForPath,
  isEventDetailPath,
} from "../features/events/model/eventDetailModel";
import {eventPageFromListing} from "../features/events/model/eventPageFromListing";
import {
  getHostListingRouteForPath,
} from "../features/organizers/model/routing";
import {PageShell} from "../shared/site";
import type {PlaybookPageDocument} from "../content/playbook/playbookContract";
import {loadPlaybookPage, resolvePlaybookPage, type PlaybookPageRef} from "../features/playbook/model/playbookPages";
import {matchDiscoveryRoute} from "../features/discovery/model/discoveryModel";
import {discoveryPageMeta, discoveryPageStatus} from "../features/discovery/model/discoveryRoute";
import {SiteAccountProvider} from "../features/account/ui/SignInSheet";
import {PendingRequestProvider} from "../shared/pendingRequest";
import {CustomFormDomainGate} from "./CustomFormDomainGate";
import {marketingCaptures} from "./marketingCaptures";
import {recoverableLazy, RouteChunkRecovery} from "./RouteChunkRecovery";

// Distinct compiled entries let a deliberate, bounded retry bypass a browser's
// cached failed import. Only these route modules are included, all still lazy.
const recoveryModules = import.meta.glob<Record<string, unknown>>([
  "../features/salesDemo/ui/SalesDemoPage.tsx",
  "../features/claims/ui/ClaimPage.tsx",
  "../features/home/ui/HomePage.tsx",
  "../features/events/ui/EventDetailPage.tsx",
  "../features/eventRuntime/ui/EventRuntimePage.tsx",
  "../features/events/ui/PublicBookingPage.tsx",
  "../features/eventOffers/ui/EventOfferPage.tsx",
  "../features/account/ui/AccountPage.tsx",
  "../features/hostBilling/ui/HostBillingPage.tsx",
  "../features/agents/ui/AgentConnectPage.tsx",
  "../features/agents/ui/ConnectedAgentsPage.tsx",
  "../features/eventReview/ui/EventReviewPage.tsx",
  "../features/walkthroughs/ui/WalkthroughManagePage.tsx",
  "../features/eventAssistance/ui/EventAssistancePage.tsx",
  "../features/eventRehearsal/ui/EventRehearsalPage.tsx",
  "../features/events/ui/EventInvitePage.tsx",
  "../features/householdRsvp/ui/HouseholdRsvpPage.tsx",
  "../features/programmes/ui/ProgrammeItineraryPage.tsx",
  "../features/programmes/ui/ProgrammeGuestIdsPage.tsx",
  "../features/programmes/ui/ProgrammeHotelHandoverPage.tsx",
  "../features/programmes/ui/ProgrammeDriverTripPage.tsx",
  "../features/programmes/ui/ProgrammeRunSheetPage.tsx",
  "../features/programmes/ui/ProgrammeHampersPage.tsx",
  "../features/programmes/ui/ProgrammeFamilyPage.tsx",
  "../features/forms/ui/PublicFormPage.tsx",
  "../features/organizers/ui/HostListingPage.tsx",
  "../features/host/ui/HostPage.tsx",
  "../features/weddings/ui/WeddingsPage.tsx",
  "../features/weddings/ui/WeddingsApplicationPage.tsx",
  "../features/linkUnavailable/ui/LinkUnavailablePage.tsx",
  "../features/notFound/ui/NotFoundPage.tsx",
  "../features/legal/ui/LegalPage.tsx",
  "../features/listingRequests/ui/ListingRequestPage.tsx",
  "../features/listingRequests/ui/ListingPolicyPage.tsx",
  "../features/appMemberships/ui/AppMembershipsPage.tsx",
  "../features/playbook/ui/PlaybookPage.tsx",
  "../features/discovery/ui/CityFormatPage.tsx",
  "../features/discovery/ui/NewToCityPage.tsx",
], {query: "?route-recovery"});

function route<P extends object>(
  load: () => Promise<{default: ComponentType<P>}>, path: string, name: string,
) {
  return recoverableLazy(load, async () => {
    // Each entry selects the same named export as its typed primary loader.
    const module = await recoveryModules[`${path}.tsx`]();
    return {default: module[name] as ComponentType<P>};
  });
}

const salesDemoApi = salesDemoApiFromCallable(invokeSalesDemoCallable);
const SalesDemoPage = route(async () => ({
  default: (await import("../features/salesDemo/ui/SalesDemoPage")).SalesDemoPage,
}), "../features/salesDemo/ui/SalesDemoPage", "SalesDemoPage");

const ListingRequestPage = route(async () => ({
  default: (await import("../features/listingRequests/ui/ListingRequestPage")).ListingRequestPage,
}), "../features/listingRequests/ui/ListingRequestPage", "ListingRequestPage");
const ListingPolicyPage = route(async () => ({
  default: (await import("../features/listingRequests/ui/ListingPolicyPage")).ListingPolicyPage,
}), "../features/listingRequests/ui/ListingPolicyPage", "ListingPolicyPage");
const AppMembershipsPage = route(async () => ({
  default: (await import("../features/appMemberships/ui/AppMembershipsPage")).AppMembershipsPage,
}), "../features/appMemberships/ui/AppMembershipsPage", "AppMembershipsPage");
const ClaimPage = route(async () => ({
  default: (await import("../features/claims/ui/ClaimPage")).ClaimPage,
}), "../features/claims/ui/ClaimPage", "ClaimPage");
const ExplorePage = route(async () => ({
  default: (await import("../features/home/ui/ExplorePage")).ExplorePage,
}), "../features/home/ui/ExplorePage", "ExplorePage");
const CitiesPage = route(async () => ({
  default: (await import("../features/home/ui/CitiesPage")).CitiesPage,
}), "../features/home/ui/CitiesPage", "CitiesPage");
const HomePage = route(async () => ({
  default: (await import("../features/home/ui/HomePage")).HomePage,
}), "../features/home/ui/HomePage", "HomePage");
const EventDetailPage = route(async () => ({
  default: (await import("../features/events/ui/EventDetailPage")).EventDetailPage,
}), "../features/events/ui/EventDetailPage", "EventDetailPage");
const EventRuntimePage = route(async () => ({
  default: (await import("../features/eventRuntime/ui/EventRuntimePage")).EventRuntimePage,
}), "../features/eventRuntime/ui/EventRuntimePage", "EventRuntimePage");
const PublicBookingPage = route(async () => ({
  default: (await import("../features/events/ui/PublicBookingPage")).PublicBookingPage,
}), "../features/events/ui/PublicBookingPage", "PublicBookingPage");
const EventOfferPage = route(async () => ({
  default: (await import("../features/eventOffers/ui/EventOfferPage")).EventOfferPage,
}), "../features/eventOffers/ui/EventOfferPage", "EventOfferPage");
const AccountPage = route(async () => ({
  default: (await import("../features/account/ui/AccountPage")).AccountPage,
}), "../features/account/ui/AccountPage", "AccountPage");
const HostBillingPage = route(async () => ({
  default: (await import("../features/hostBilling/ui/HostBillingPage")).HostBillingPage,
}), "../features/hostBilling/ui/HostBillingPage", "HostBillingPage");
const AgentConnectPage = route(async () => ({
  default: (await import("../features/agents/ui/AgentConnectPage")).AgentConnectPage,
}), "../features/agents/ui/AgentConnectPage", "AgentConnectPage");
const ConnectedAgentsPage = route(async () => ({
  default: (await import("../features/agents/ui/ConnectedAgentsPage")).ConnectedAgentsPage,
}), "../features/agents/ui/ConnectedAgentsPage", "ConnectedAgentsPage");
const EventReviewPage = route(async () => ({
  default: (await import("../features/eventReview/ui/EventReviewPage")).EventReviewPage,
}), "../features/eventReview/ui/EventReviewPage", "EventReviewPage");
const WalkthroughManagePage = route(async () => ({
  default: (await import("../features/walkthroughs/ui/WalkthroughManagePage")).WalkthroughManagePage,
}), "../features/walkthroughs/ui/WalkthroughManagePage", "WalkthroughManagePage");
const EventAssistancePage = route(async () => ({
  default: (await import("../features/eventAssistance/ui/EventAssistancePage")).EventAssistancePage,
}), "../features/eventAssistance/ui/EventAssistancePage", "EventAssistancePage");
const EventRehearsalPage = route(async () => ({
  default: (await import("../features/eventRehearsal/ui/EventRehearsalPage"))
    .EventRehearsalPage,
}), "../features/eventRehearsal/ui/EventRehearsalPage", "EventRehearsalPage");
const EventInvitePage = route(async () => ({
  default: (await import("../features/events/ui/EventInvitePage")).EventInvitePage,
}), "../features/events/ui/EventInvitePage", "EventInvitePage");
const HouseholdRsvpPage = route(async () => ({
  default: (await import("../features/householdRsvp/ui/HouseholdRsvpPage"))
    .HouseholdRsvpPage,
}), "../features/householdRsvp/ui/HouseholdRsvpPage", "HouseholdRsvpPage");
const ProgrammeItineraryPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeItineraryPage")).ProgrammeItineraryPage,
}), "../features/programmes/ui/ProgrammeItineraryPage", "ProgrammeItineraryPage");
const ProgrammeGuestIdsPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeGuestIdsPage")).ProgrammeGuestIdsPage,
}), "../features/programmes/ui/ProgrammeGuestIdsPage", "ProgrammeGuestIdsPage");
const ProgrammeHotelHandoverPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeHotelHandoverPage")).ProgrammeHotelHandoverPage,
}), "../features/programmes/ui/ProgrammeHotelHandoverPage", "ProgrammeHotelHandoverPage");
const ProgrammeDriverTripPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeDriverTripPage")).ProgrammeDriverTripPage,
}), "../features/programmes/ui/ProgrammeDriverTripPage", "ProgrammeDriverTripPage");
const ProgrammeRunSheetPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeRunSheetPage")).ProgrammeRunSheetPage,
}), "../features/programmes/ui/ProgrammeRunSheetPage", "ProgrammeRunSheetPage");
const ProgrammeHampersPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeHampersPage")).ProgrammeHampersPage,
}), "../features/programmes/ui/ProgrammeHampersPage", "ProgrammeHampersPage");
const ProgrammeFamilyPage = route(async () => ({
  default: (await import("../features/programmes/ui/ProgrammeFamilyPage")).ProgrammeFamilyPage,
}), "../features/programmes/ui/ProgrammeFamilyPage", "ProgrammeFamilyPage");
const PublicFormPage = route(async () => ({
  default: (await import("../features/forms/ui/PublicFormPage")).PublicFormPage,
}), "../features/forms/ui/PublicFormPage", "PublicFormPage");
const HostListingPage = route(async () => ({
  default: (await import("../features/organizers/ui/HostListingPage")).HostListingPage,
}), "../features/organizers/ui/HostListingPage", "HostListingPage");
const HostPage = route(async () => ({
  default: (await import("../features/host/ui/HostPage")).HostPage,
}), "../features/host/ui/HostPage", "HostPage");
const WeddingsPage = route(async () => ({
  default: (await import("../features/weddings/ui/WeddingsPage")).WeddingsPage,
}), "../features/weddings/ui/WeddingsPage", "WeddingsPage");
const WeddingsApplicationPage = route(async () => ({
  default: (await import("../features/weddings/ui/WeddingsApplicationPage")).WeddingsApplicationPage,
}), "../features/weddings/ui/WeddingsApplicationPage", "WeddingsApplicationPage");
const LinkUnavailablePage = route(async () => ({
  default: (await import("../features/linkUnavailable/ui/LinkUnavailablePage")).LinkUnavailablePage,
}), "../features/linkUnavailable/ui/LinkUnavailablePage", "LinkUnavailablePage");
const NotFoundPage = route(async () => ({
  default: (await import("../features/notFound/ui/NotFoundPage")).NotFoundPage,
}), "../features/notFound/ui/NotFoundPage", "NotFoundPage");
const LegalPage = route(async () => ({
  default: (await import("../features/legal/ui/LegalPage")).LegalPage,
}), "../features/legal/ui/LegalPage", "LegalPage");

const PlaybookPage = route(async () => ({
  default: (await import("../features/playbook/ui/PlaybookPage")).PlaybookPage,
}), "../features/playbook/ui/PlaybookPage", "PlaybookPage");

const CityFormatPage = route(async () => ({
  default: (await import("../features/discovery/ui/CityFormatPage")).CityFormatPage,
}), "../features/discovery/ui/CityFormatPage", "CityFormatPage");

const NewToCityPage = route(async () => ({
  default: (await import("../features/discovery/ui/NewToCityPage")).NewToCityPage,
}), "../features/discovery/ui/NewToCityPage", "NewToCityPage");

/**
 * The redesign page a path names, once loaded: undefined while it loads,
 * null when the path names none or its page cannot render yet (a section no
 * kit component draws), which then 404s. A malformed page throws to the
 * route's error boundary instead of rendering half a page.
 */
function usePlaybookDocument(ref: PlaybookPageRef | null): PlaybookPageDocument | null | undefined {
  const [loaded, setLoaded] = useState<{key: string; page: PlaybookPageDocument | null} | null>(null);
  useEffect(() => {
    if (!ref) return;
    let current = true;
    loadPlaybookPage(ref).then(
      (page) => {
        if (current) setLoaded({key: ref.match.contentKey, page});
      },
      (error: unknown) => {
        if (current) setLoaded(() => {
          throw error;
        });
      },
    );
    return () => {
      current = false;
    };
  }, [ref]);
  if (!ref) return null;
  return loaded?.key === ref.match.contentKey ? loaded.page : undefined;
}

function App() {
  return (
    <BrowserRouter>
      <PendingRequestProvider>
        <CustomFormDomainGate>
          <PublicEventListingsProvider>
            <SiteAccountProvider>
              <MarketingRouteShell />
            </SiteAccountProvider>
          </PublicEventListingsProvider>
        </CustomFormDomainGate>
      </PendingRequestProvider>
    </BrowserRouter>
  );
}

function MarketingRouteShell() {
  const location = useLocation();
  const destination = retiredMarketingDestination(location);
  return destination ? <Navigate replace to={destination} /> : <CanonicalMarketingRouteShell />;
}

function CanonicalMarketingRouteShell() {
  const location = useLocation();
  const {listings, phase: eventFeedPhase} = usePublicHostListings();
  const events = useMemo(() => buildPublicEventDetailRecords(listings), [listings]);
  const event = getEventDetailForPath(location.pathname, events);
  const eventPage = useMemo(() => event ? eventPageFromListing(event.listing, event.eventId) : null, [event]);
  const listingRoute = getHostListingRouteForPath(location.pathname, listings);
  const listing = listingRoute?.listing ?? null;
  // A city-by-format or new-to-the-city page resolves first, then a redesign page, both before the
  // router: their paths are reserved by the route checker.
  const discoveryRoute = useMemo(() => matchDiscoveryRoute(location.pathname), [location.pathname]);
  const playbookRef = useMemo(() => resolvePlaybookPage(location.pathname), [location.pathname]);
  const playbookPage = usePlaybookDocument(playbookRef);
  const routedPage = pageKeyForCurrentRoute(
    location.pathname,
    Boolean(listing),
    Boolean(event)
  );
  const navigate = useNavigate();
  // The static build has no server, so the homepage builds its cities from the live catalog.
  const homeCatalog = useMemo(() => {
    const now = Date.now();
    const citySlug = discoveryRoute?.citySlug ?? cityForPath(location.pathname)?.slug ?? requestedHomeCity(location.search);
    return homeCatalogFromPlans(websiteCities, websiteCities.map((city) =>
      cityPlansFromListings(listings, city, websiteCities, now)), citySlug, now);
  }, [discoveryRoute, listings, location.pathname, location.search]);
  // Built from listings, a city has no format pages, so a city-by-format page shows its unavailable state.
  const discoveryStatus = discoveryRoute ? discoveryPageStatus(discoveryRoute, homeCatalog) : null;
  const fallbackPage = (routedPage === "playbook" && playbookPage === null) ||
    (routedPage === "discovery" && discoveryStatus === "notFound") ? "not_found" : routedPage;
  const page: PageKey = event
    ? "event_detail"
    : listing
      ? "listing"
      : fallbackPage;
  const routeKey = page === "sales_demo" || page === "event_assistance" || page === "event_offer" || page === "event_booking" ||
      page === "household_rsvp" || page === "programme_link" || page === "walkthrough_manage" || page === "agent_connect" || page === "event_review" ? page :
    `${location.pathname}${location.search}${location.hash}`;
  const meta = event
    ? pageMetaForEvent(event)
    : listingRoute ?
    pageMetaForListing(listingRoute.listing, {
      noindexOverride: listingRoute.isLegacyPath,
    }) :
    fallbackPage === "discovery" ? (discoveryRoute ? discoveryPageMeta(discoveryRoute, homeCatalog) : pageMeta.not_found) :
    fallbackPage === "playbook" ? (playbookPage && playbookRef ?
      pageMetaForPlaybook(playbookPage, playbookRef.match.canonicalPath) : pageMeta.not_found) :
    pageMetaForWeddingsPath(location.pathname) ?? pageMetaForListingRequestsPath(location.pathname) ?? pageMeta[fallbackPage];

  useMarketingAnalytics(page, routeKey);
  useDocumentMeta(meta);

  return (
    <PageShell>
      <RouteChunkRecovery>
      <Suspense fallback={<RouteLoadingState />}>
        <RouteLifecycleEffects
          page={page}
          routeKey={routeKey}
          hash={page === "sales_demo" || page === "event_assistance" || page === "event_offer" || page === "event_booking" || page === "household_rsvp" ||
            page === "programme_link" || page === "walkthrough_manage" ? "" : location.hash}
        />
        {fallbackPage === "discovery" && discoveryRoute ? (
          discoveryRoute.kind === "cityFormat" ?
            <CityFormatPage captures={marketingCaptures} catalog={homeCatalog} format={discoveryRoute.format} /> :
            <NewToCityPage captures={marketingCaptures} catalog={homeCatalog} />
        ) : fallbackPage === "playbook" ? (
          playbookPage ? <PlaybookPage captures={marketingCaptures} page={playbookPage} /> : <RouteLoadingState />
        ) : (
        <Routes>
          <Route path={marketingRoutePaths.weddings_apply} element={<WeddingsApplicationPage />} />
          <Route path={marketingRoutePaths.weddings} element={<WeddingsPage captures={marketingCaptures} />} />
          <Route path={marketingRoutePaths.sales_demo}
            element={<SalesDemoPage api={salesDemoApi} />} />
          <Route path={marketingRoutePaths.visitor_discovery}
            element={<ExplorePage captures={marketingCaptures} catalog={homeCatalog} />} />
          <Route path={marketingRoutePaths.cities} element={<CitiesPage catalog={homeCatalog} />} />
          <Route
            path={marketingRoutePaths.home}
            element={<HomePage captures={marketingCaptures} catalog={homeCatalog} />}
          />
          <Route
            path={marketingRoutePaths.host}
            element={<HostPage captures={marketingCaptures} />}
          />
          <Route
            path={marketingRoutePaths.organizer_search}
            element={<Navigate replace to={organizerDirectoryDestination(new URLSearchParams(location.search))} />}
          />
          {websiteCities.map((city) => (
            <Route key={city.slug} path={`/${city.slug}/`} element={<ExplorePage captures={marketingCaptures} catalog={homeCatalog} />} />
          ))}
          <Route
            path={marketingRoutePaths.organizer_listing}
            element={listing ? (
              <HostListingPage listing={listing} />
            ) : (
              <NotFoundPage />
            )}
          />
          <Route
            path={marketingRoutePaths.event_detail}
            element={event && eventPage ? (
              <EventDetailPage listing={event.listing} page={eventPage} />
            ) : eventFeedPhase === "loading" ? (
              <RouteLoadingState />
            ) : (
              <NotFoundPage />
            )}
          />
          <Route
            path={marketingRoutePaths.event_runtime}
            element={<EventRuntimePage />}
          />
          <Route path={marketingRoutePaths.event_booking} element={<PublicBookingPage />} />
          <Route path={marketingRoutePaths.event_offer} element={<EventOfferRoute />} />
          <Route path={marketingRoutePaths.account} element={<AccountPage />} />
          <Route path={marketingRoutePaths.host_billing} element={<HostBillingPage />} />
          <Route path={marketingRoutePaths.host_agents} element={<ConnectedAgentsPage />} />
          <Route path={marketingRoutePaths.event_review} element={<EventReviewPage />} />
          <Route path={marketingRoutePaths.agent_connect} element={<AgentConnectPage />} />
          <Route path={marketingRoutePaths.walkthrough_manage} element={<WalkthroughManageRoute />} />
          <Route
            path={marketingRoutePaths.event_assistance}
            element={<EventAssistanceRoute />}
          />
          <Route
            path={marketingRoutePaths.event_rehearsal}
            element={<EventRehearsalPage />}
          />
          <Route
            path={marketingRoutePaths.event_invite}
            element={<EventInvitePage />}
          />
          <Route
            path={marketingRoutePaths.household_rsvp}
            element={<HouseholdRsvpRoute />}
          />
          <Route
            path={marketingRoutePaths.programme_itinerary}
            element={<ProgrammeLinkRoute page={ProgrammeItineraryPage} param="householdToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_ids}
            element={<ProgrammeLinkRoute page={ProgrammeGuestIdsPage} param="householdToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_hotel}
            element={<ProgrammeLinkRoute page={ProgrammeHotelHandoverPage} param="linkToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_trip}
            element={<ProgrammeLinkRoute page={ProgrammeDriverTripPage} param="linkToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_runsheet}
            element={<ProgrammeLinkRoute page={ProgrammeRunSheetPage} param="linkToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_hampers}
            element={<ProgrammeLinkRoute page={ProgrammeHampersPage} param="linkToken" />}
          />
          <Route
            path={marketingRoutePaths.programme_family}
            element={<ProgrammeLinkRoute page={ProgrammeFamilyPage} param="linkToken" />}
          />
          <Route
            path={marketingRoutePaths.public_form}
            element={<PublicFormPage />}
          />
          <Route
            path={marketingRoutePaths.claim}
            element={<ClaimRoute />}
          />
          <Route
            path={marketingRoutePaths.claim_lookup}
            element={<ClaimRoute />}
          />
          <Route path={marketingRoutePaths.listing_request} element={<ListingRequestPage />} />
          <Route path={marketingRoutePaths.listing_policy} element={<ListingPolicyPage policy="listingPolicy" />} />
          <Route path={marketingRoutePaths.takedown_policy} element={<ListingPolicyPage policy="takedownPolicy" />} />
          <Route path={marketingRoutePaths.app_memberships} element={<AppMembershipsPage />} />
          <Route path={marketingRoutePaths.link_unavailable} element={<LinkUnavailablePage />} />
          <Route
            path={marketingRoutePaths.privacy}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.privacy}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.terms}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.terms}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.help}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.help}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.account_deletion}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.account_deletion}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.refunds}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.refunds}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.contact}
            element={(
              <LegalPage
                page={publishedLegalContent.pages.contact}
                effectiveDate={publishedLegalContent.effectiveDate}
              />
            )}
          />
          <Route
            path={marketingRoutePaths.not_found}
            element={<NotFoundPage />}
          />
        </Routes>
        )}
      </Suspense>
      </RouteChunkRecovery>
      {page === "event_runtime" || page === "event_rehearsal" ||
       page === "sales_demo" || page === "event_assistance" || page === "event_offer" || page === "event_booking" ||
       page === "event_invite" ||
       page === "household_rsvp" || page === "programme_link" || page === "account" ||
       page === "host_billing" || page === "host_agents" || page === "event_review" || page === "agent_connect" || page === "walkthrough_manage" ||
       page === "public_form" || page === "link_unavailable" ?
        null : <MarketingConsentBanner />}
    </PageShell>
  );
}

function EventOfferRoute() {
  const location = useLocation();
  const credential = captureOfferCredential(location,
    (path) => window.history.replaceState({...window.history.state, catchOfferPaymentId: null, catchOfferGrantId: null}, "", path),
    window.history.state);
  return <EventOfferPage key={credential?.instance ?? "missing"} credential={credential} />;
}

function pageKeyForCurrentRoute(
  pathname: string,
  hasListing: boolean,
  hasEvent: boolean
): Exclude<PageKey, "listing" | "event_detail"> {
  if (!hasEvent && isEventDetailPath(pathname)) {
    return "not_found";
  }
  if (!hasListing && pathname.startsWith("/organizers/") && !isOrganizerSearchPath(pathname)) {
    return "not_found";
  }
  return getPageKey(pathname);
}

function EventAssistanceRoute() {
  const location = useLocation();
  const {linkId = ""} = useParams<{linkId: string}>();
  return <EventAssistancePage key={location.key}
    credential={assistanceCredential(linkId, location.hash)} />;
}

/** The walkthrough manage link: the booking id from ?booking= and the token from #t=, read once per visit. */
function WalkthroughManageRoute() {
  const location = useLocation();
  return <WalkthroughManagePage hash={location.hash} key={location.key} search={location.search} />;
}

function HouseholdRsvpRoute() {
  const location = useLocation();
  const {householdToken = ""} = useParams<{householdToken: string}>();
  return <HouseholdRsvpPage key={location.key}
    credential={householdRsvpCredential(householdToken)} />;
}

/** A programme link: the token comes from the path only, and each visit is its own page instance. */
function ProgrammeLinkRoute({page: Page, param}: {
  page: ComponentType<{credential: ProgrammeLinkCredential | null}>;
  param: "householdToken" | "linkToken";
}) {
  const location = useLocation();
  const params = useParams();
  return <Page credential={programmeLinkCredential(params[param])} key={location.key} />;
}

function ClaimRoute() {
  const location = useLocation();
  const {listing} = useParams<{listing?: string}>();
  const {directory = []} = usePublicHostListings();
  const routeState = claimRouteStateForLocation(location, directory, listing);
  return (
    <ClaimPage
      key={`${location.pathname}${location.search}`}
      routeState={routeState}
    />
  );
}

function RouteLifecycleEffects({
  page,
  routeKey,
  hash,
}: {
  page: PageKey;
  routeKey: string;
  hash: string;
}) {
  useHashScroll(page, hash);
  return null;
}

export default App;

/** The page's place while its code loads: the system's busy indicator, centred. */
function RouteLoadingState() {
  return (
    <CatchPageBody gutter>
      <CatchStack align="center"><CatchLoadingIndicator label={routeRecoveryCopy.loading} /></CatchStack>
    </CatchPageBody>
  );
}
