"use client";
import {CatchPageBody, CatchSkeleton, CatchStack} from "@catch/web-ui";
import {installCatchPhoneLibrary} from "@catch/web-ui/phone-library";
import {Suspense, useEffect, useMemo, useState, type ComponentType, type ReactElement} from "react";
import {BrowserRouter, Route, Routes, useLocation, useParams} from "react-router";
import {routeRecoveryCopy} from "../../content/routeRecovery";
import {SiteAccountProvider} from "../../features/account/ui/SiteAccountProvider";
import {assistanceCredential} from "../../features/eventAssistance/model/eventAssistanceModel";
import {captureOfferCredential, type OfferCredential} from "../../features/eventOffers/model/offerCredential";
import {householdRsvpCredential} from "../../features/householdRsvp/model/householdRsvpModel";
import {MarketingConsentBanner} from "../../features/marketing/ui/MarketingConsentBanner";
import {programmeLinkCredential, type ProgrammeLinkCredential} from "../../features/programmes/model/programmeLinkModel";
import {salesDemoApiFromCallable} from "../../features/salesDemo/model/salesDemoModel";
import {invokeSalesDemoCallable} from "../../shared/firebase/firebase";
import {PendingRequestProvider} from "../../shared/pendingRequest";
import {WebsiteQueryProvider} from "../../shared/query/queryClient";
import {PageShell} from "../../shared/site";
import {CustomFormDomainGate} from "../CustomFormDomainGate";
import {pageMeta, type PageKey} from "../pageMeta";
import {privatePageForPath, privatePageKey, type PrivatePageId, type PrivatePageKey} from "../privatePages";
import {recoverableLazy, RouteChunkRecovery} from "../RouteChunkRecovery";
import {marketingRoutePaths} from "../routeRegistry";
import {useDocumentMeta, useHashScroll, useMarketingAnalytics} from "../usePageLifecycle";

// A pass, an offer or an account can show a stored number in any country before a phone field is touched.
installCatchPhoneLibrary();

const salesDemoApi = salesDemoApiFromCallable(invokeSalesDemoCallable);
const SalesDemoPage = recoverableLazy(async () => (await import("../../features/salesDemo/ui/SalesDemoPage")).SalesDemoPage);
const EventRuntimePage = recoverableLazy(async () => (await import("../../features/eventRuntime/ui/EventRuntimePage")).EventRuntimePage);
const PublicBookingPage = recoverableLazy(async () => (await import("../../features/events/ui/PublicBookingPage")).PublicBookingPage);
const EventOfferPage = recoverableLazy(async () => (await import("../../features/eventOffers/ui/EventOfferPage")).EventOfferPage);
const AccountPage = recoverableLazy(async () => (await import("../../features/account/ui/AccountPage")).AccountPage);
const HostHomePage = recoverableLazy(async () => (await import("../../features/hostHome/ui/HostHomePage")).HostHomePage);
const HostBillingPage = recoverableLazy(async () => (await import("../../features/hostBilling/ui/HostBillingPage")).HostBillingPage);
const AgentConnectPage = recoverableLazy(async () => (await import("../../features/agents/ui/AgentConnectPage")).AgentConnectPage);
const ConnectedAgentsPage = recoverableLazy(async () => (await import("../../features/agents/ui/ConnectedAgentsPage")).ConnectedAgentsPage);
const DraftsPage = recoverableLazy(async () => (await import("../../features/tryIt/ui/DraftsPage")).DraftsPage);
const EventReviewPage = recoverableLazy(async () => (await import("../../features/eventReview/ui/EventReviewPage")).EventReviewPage);
const WalkthroughManagePage = recoverableLazy(async () => (await import("../../features/walkthroughs/ui/WalkthroughManagePage")).WalkthroughManagePage);
const EventAssistancePage = recoverableLazy(async () => (await import("../../features/eventAssistance/ui/EventAssistancePage")).EventAssistancePage);
const EventRehearsalPage = recoverableLazy(async () => (await import("../../features/eventRehearsal/ui/EventRehearsalPage")).EventRehearsalPage);
const JudgeScoringPage = recoverableLazy(async () => (await import("../../features/eventMatches/ui/JudgeScoringPage")).JudgeScoringPage);
const EventScreenPage = recoverableLazy(async () => (await import("../../features/eventMatches/ui/EventScreenPage")).EventScreenPage);
const EventInvitePage = recoverableLazy(async () => (await import("../../features/events/ui/EventInvitePage")).EventInvitePage);
const HouseholdRsvpPage = recoverableLazy(async () => (await import("../../features/householdRsvp/ui/HouseholdRsvpPage")).HouseholdRsvpPage);
const ProgrammeItineraryPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeItineraryPage")).ProgrammeItineraryPage);
const ProgrammeGuestIdsPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeGuestIdsPage")).ProgrammeGuestIdsPage);
const ProgrammeHotelHandoverPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeHotelHandoverPage")).ProgrammeHotelHandoverPage);
const ProgrammeDriverTripPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeDriverTripPage")).ProgrammeDriverTripPage);
const ProgrammeRunSheetPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeRunSheetPage")).ProgrammeRunSheetPage);
const ProgrammeHampersPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeHampersPage")).ProgrammeHampersPage);
const ProgrammeFamilyPage = recoverableLazy(async () => (await import("../../features/programmes/ui/ProgrammeFamilyPage")).ProgrammeFamilyPage);
const PublicFormPage = recoverableLazy(async () => (await import("../../features/forms/ui/PublicFormPage")).PublicFormPage);
const NotFoundPage = recoverableLazy(async () => (await import("../../features/notFound/ui/NotFoundPage")).NotFoundPage);

const pages: Record<PrivatePageId, ReactElement> = {
  sales_demo: <SalesDemoPage api={salesDemoApi} />,
  event_runtime: <EventRuntimePage />,
  event_booking: <PublicBookingPage />,
  event_offer: <EventOfferRoute />,
  account: <AccountPage />,
  host_home: <HostHomePage />,
  host_billing: <HostBillingPage />,
  host_agents: <ConnectedAgentsPage />,
  host_drafts: <DraftsPage />,
  event_review: <EventReviewPage />,
  agent_connect: <AgentConnectPage />,
  walkthrough_manage: <WalkthroughManageRoute />,
  event_assistance: <EventAssistanceRoute />,
  event_rehearsal: <EventRehearsalPage />,
  event_judging: <JudgeScoringPage />,
  event_screen: <EventScreenPage />,
  event_invite: <EventInvitePage />,
  household_rsvp: <HouseholdRsvpRoute />,
  programme_itinerary: <ProgrammeLinkRoute page={ProgrammeItineraryPage} param="householdToken" />,
  programme_ids: <ProgrammeLinkRoute page={ProgrammeGuestIdsPage} param="householdToken" />,
  programme_hotel: <ProgrammeLinkRoute page={ProgrammeHotelHandoverPage} param="linkToken" />,
  programme_trip: <ProgrammeLinkRoute page={ProgrammeDriverTripPage} param="linkToken" />,
  programme_runsheet: <ProgrammeLinkRoute page={ProgrammeRunSheetPage} param="linkToken" />,
  programme_hampers: <ProgrammeLinkRoute page={ProgrammeHampersPage} param="linkToken" />,
  programme_family: <ProgrammeLinkRoute page={ProgrammeFamilyPage} param="linkToken" />,
  public_form: <PublicFormPage />,
};

/** Pages whose query or fragment can hold a credential: neither names a visit nor a section to scroll to. */
const credentialPages: ReadonlySet<PageKey> = new Set(["sales_demo", "event_assistance", "event_offer", "event_booking",
  "household_rsvp", "programme_link", "walkthrough_manage", "agent_connect", "event_review", "event_screen"]);

/**
 * A page a private link or a sign-in opens. The server and the first browser
 * render draw only the loading state; the address is read here, in the
 * browser, once Next has started, and never goes back to the server.
 *
 * The page draws its own title rather than leaving it to Next's metadata:
 * Next writes that one some time after the page has opened, over any title
 * the page has set since.
 */
export function PrivatePage({title}: {title: string}) {
  const [opened, setOpened] = useState(false);
  useEffect(() => setOpened(true), []);
  const cutOff = opened && isCutOff(window.location.pathname);
  return <>
    <title>{cutOff ? pageMeta.not_found.title : title}</title>
    {opened ? <OpenedPage /> : <PageShell><RouteLoadingState /></PageShell>}
  </>;
}

function OpenedPage() {
  return (
    <WebsiteQueryProvider>
      <BrowserRouter>
        <PendingRequestProvider>
          <CustomFormDomainGate>
            <SiteAccountProvider><PrivateRoutes /></SiteAccountProvider>
          </CustomFormDomainGate>
        </PendingRequestProvider>
      </BrowserRouter>
    </WebsiteQueryProvider>
  );
}

/** Whether an address is only the first part of a private link, such as /join. */
function isCutOff(pathname: string) {
  const page = privatePageForPath(pathname);
  return page !== null && marketingRoutePaths[page].includes(":") && pathname.split("/").length < 3;
}

function openedPage(pathname: string): PrivatePageKey | "not_found" {
  const page = privatePageForPath(pathname);
  return page === null || isCutOff(pathname) ? "not_found" : privatePageKey(page);
}

function PrivateRoutes() {
  const location = useLocation();
  const page = openedPage(location.pathname);
  const plain = !credentialPages.has(page);
  useMarketingAnalytics(page, plain ? `${location.pathname}${location.search}${location.hash}` : page);
  return (
    <PageShell>
      <RouteChunkRecovery>
        <Suspense fallback={<RouteLoadingState />}>
          <LoadedPageEffects hash={plain ? location.hash : ""} page={page} />
          <Routes>
            {Object.entries(pages).map(([id, element]) =>
              <Route element={element} key={id} path={marketingRoutePaths[id as PrivatePageId]} />)}
            <Route element={<NotFoundPage />} path="*" />
          </Routes>
        </Suspense>
      </RouteChunkRecovery>
      {page === "not_found" ? <MarketingConsentBanner /> : null}
    </PageShell>
  );
}

/** Inside the page's own loading boundary, so the section is there to scroll to. */
function LoadedPageEffects({hash, page}: {hash: string; page: PrivatePageKey | "not_found"}) {
  useDocumentMeta(useMemo(() => ({...pageMeta[page], robots: "noindex, nofollow"}), [page]));
  useHashScroll(page, hash);
  return null;
}

/**
 * The offer link's token sits after `#`. It leaves the address before the
 * page draws, and no analytics or error report runs on this address.
 */
function EventOfferRoute() {
  const location = useLocation();
  const [captured, setCaptured] = useState<{key: string; credential: OfferCredential | null} | null>(null);
  useEffect(() => {
    // Next keeps its own copy of the address and restores it with its own history
    // entries. Leaving out its mark (`__NA`) makes it take the shortened address.
    const credential = captureOfferCredential(window.location, (path) => window.history.replaceState(
      {...window.history.state, __NA: undefined, catchOfferPaymentId: null, catchOfferGrantId: null}, "", path),
      window.history.state);
    setCaptured({key: location.key, credential});
  }, [location]);
  if (captured?.key !== location.key) return <RouteLoadingState />;
  return <EventOfferPage credential={captured.credential} key={captured.credential?.instance ?? "missing"} />;
}

function EventAssistanceRoute() {
  const location = useLocation();
  const {linkId = ""} = useParams<{linkId: string}>();
  return <EventAssistancePage credential={assistanceCredential(linkId, location.hash)} key={location.key} />;
}

/** The walkthrough manage link: the booking id from ?booking= and the token from #t=, read once per visit. */
function WalkthroughManageRoute() {
  const location = useLocation();
  return <WalkthroughManagePage hash={location.hash} key={location.key} search={location.search} />;
}

function HouseholdRsvpRoute() {
  const location = useLocation();
  const {householdToken = ""} = useParams<{householdToken: string}>();
  return <HouseholdRsvpPage credential={householdRsvpCredential(householdToken)} key={location.key} />;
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

/** The page's place while its code loads: its heading and rows as grey shapes. */
function RouteLoadingState() {
  return (
    <CatchPageBody gutter>
      <CatchStack gap={32}>
        <CatchSkeleton height={40} shape="box" width="min(100%, 320px)" />
        <CatchSkeleton count={4} label={routeRecoveryCopy.loading} shape="rows" />
      </CatchStack>
    </CatchPageBody>
  );
}
