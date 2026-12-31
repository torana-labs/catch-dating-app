"use client";
import type {DiscoveryRoute} from "../../features/discovery/model/discoveryModel";
import type {HomeCatalog} from "../../features/home/model/homeTypes";
import {publicJsonLd} from "../../shared/next/publicJsonLd";
import dynamic from "next/dynamic";
import {useEffect} from "react";
import {retiredMarketingDestination} from "../retiredMarketingRoutes";
import {useLocation, useNavigate} from "react-router";
import {PageShell} from "../../shared/site";
import {isLegalPageKey, type PageKey} from "../pageMeta";
import {useHashScroll, useMarketingAnalytics} from "../usePageLifecycle";
import {usePublicHostListings} from "../../features/organizers/controllers/usePublicHostListings";
import {getHostListingRouteForPath} from "../../features/organizers/model/routing";
import {buildPublicEventDetailRecords, getEventDetailForPath} from "../../features/events/model/eventDetailModel";
import {useEventPage} from "../../features/events/model/eventPageContext";
import {eventBreadcrumbJsonLd, eventBreadcrumbs} from "../../features/events/model/eventBreadcrumbs";
import {publishedLegalContent} from "../../content/legal";
import type {PublicContact} from "../../content/publicContact";
import {MarketingConsentBanner} from "../../features/marketing/ui/MarketingConsentBanner";
import {marketingCaptures} from "../marketingCaptures";
import {claimRouteStateForLocation} from "../../features/claims/model/claimRouting";
import {brand} from "@catch/brand";
import {weddingsApplyPath} from "../../content/weddings";
import {weddingSamplePath} from "../../content/weddingsSample";
import {weddingsDetailPageFor} from "../../features/weddings/model/weddingsDetailModel";

const Home = dynamic(() => import("../../features/home/ui/HomePage").then(m => m.HomePage));
const Explore = dynamic(() => import("../../features/home/ui/ExplorePage").then(m => m.ExplorePage));
const Cities = dynamic(() => import("../../features/home/ui/CitiesPage").then(m => m.CitiesPage));
const CityFormat = dynamic(() => import("../../features/discovery/ui/CityFormatPage").then(m => m.CityFormatPage));
const NewToCity = dynamic(() => import("../../features/discovery/ui/NewToCityPage").then(m => m.NewToCityPage));
const Host = dynamic(() => import("../../features/host/ui/HostPage").then(m => m.HostPage));
const Weddings = dynamic(() => import("../../features/weddings/ui/WeddingsPage").then(m => m.WeddingsPage));
const WeddingsApply = dynamic(() => import("../../features/weddings/ui/WeddingsApplicationPage").then(m => m.WeddingsApplicationPage));
const WeddingsDetail = dynamic(() => import("../../features/weddings/ui/WeddingsDetailPage").then(m => m.WeddingsDetailPage));
const WeddingSample = dynamic(() => import("../../features/weddingSample/ui/WeddingSamplePage").then(m => m.WeddingSamplePage));
const Listing = dynamic(() => import("../../features/organizers/ui/HostListingPage").then(m => m.HostListingPage));
const Event = dynamic(() => import("../../features/events/ui/EventDetailPage").then(m => m.EventDetailPage));
const Claim = dynamic(() => import("../../features/claims/ui/ClaimPage").then(m => m.ClaimPage));
const ListingRequest = dynamic(() => import("../../features/listingRequests/ui/ListingRequestPage").then(m => m.ListingRequestPage));
const ListingPolicy = dynamic(() => import("../../features/listingRequests/ui/ListingPolicyPage").then(m => m.ListingPolicyPage));
const Legal = dynamic(() => import("../../features/legal/ui/LegalPage").then(m => m.LegalPage));
const AppMemberships = dynamic(() => import("../../features/appMemberships/ui/AppMembershipsPage").then(m => m.AppMembershipsPage));
const MembershipCheckout = dynamic(() => import("../../features/appMemberships/ui/AppMembershipsPage").then(m => m.MembershipCheckoutPage));
const LinkUnavailable = dynamic(() => import("../../features/linkUnavailable/ui/LinkUnavailablePage").then(m => m.LinkUnavailablePage));
const Missing = dynamic(() => import("../../features/notFound/ui/NotFoundPage").then(m => m.NotFoundPage));

/**
 * A public page on the Next render. `discovery` is the city-by-format or
 * new-to-the-city page the server matched and read the city for (`home`);
 * it renders whatever the page key says.
 */
export function PublicPage({page, readAt, contact, home, discovery}: {
  page: PageKey; readAt: number; contact?: PublicContact; home?: HomeCatalog; discovery?: DiscoveryRoute;
}) {
  const location = useLocation();
  const {listings, readAt: currentReadAt, organizerPage, directory = []} = usePublicHostListings();
  const eventRoute = useEventPage();
  const navigate = useNavigate();
  useEffect(() => {
    const destination = retiredMarketingDestination(location);
    if (destination) window.location.replace(destination);
  }, [location]);
  useHashScroll(page, location.hash);
  // Search strings may contain attribution or account continuation credentials.
  useMarketingAnalytics(page, location.pathname);
  let content;
  let structured: unknown = null;
  if (discovery) content = !home ? <Missing /> : discovery.kind === "cityFormat" ?
    <CityFormat catalog={home} format={discovery.format} /> : <NewToCity catalog={home} />;
  else if (page === "home") content = home ? <Home captures={marketingCaptures} catalog={home} /> : <Missing />;
  else if (page === "visitor_discovery") content = home ? <Explore captures={marketingCaptures} catalog={home} /> : <Missing />;
  else if (page === "cities") content = home ? <Cities catalog={home} /> : <Missing />;
  else if (page === "host") content = <Host captures={marketingCaptures} />;
  else if (page === "weddings") {
    const path = `${location.pathname.replace(/\/+$/, "")}/`;
    const detail = weddingsDetailPageFor(path);
    content = path === weddingsApplyPath ? <WeddingsApply /> : path === weddingSamplePath ? <WeddingSample /> :
      detail ? <WeddingsDetail captures={marketingCaptures} page={detail} /> : <Weddings captures={marketingCaptures} />;
  }
  else if (page === "listing") {
    const listing = getHostListingRouteForPath(location.pathname, listings)?.listing;
    if (listing) structured = {"@context": "https://schema.org", "@type": "Organization",
      name: listing.name, description: listing.description, url: `${brand.web.origin}${listing.path}`};
    content = listing && organizerPage ? <Listing listing={listing} page={organizerPage} readAt={currentReadAt ?? readAt} /> : <Missing />;
  } else if (page === "event_detail") {
    const event = getEventDetailForPath(location.pathname, buildPublicEventDetailRecords(listings, currentReadAt ?? readAt));
    if (event) structured = {"@context": "https://schema.org", "@type": "Event", name: event.title,
      startDate: event.startTime, ...(event.endTime ? {endDate: event.endTime} : {}),
      description: event.summary, url: `${brand.web.origin}${event.path}`,
      location: {"@type": "Place", name: event.location},
      organizer: {"@type": "Organization", name: event.listing.name, url: `${brand.web.origin}${event.listing.path}`}};
    const shown = event && eventRoute?.page.eventId === event.eventId ? eventRoute.page : null;
    // Where the event sits in the site, for search only: What's on, the open city, the event.
    if (structured !== null && shown) structured = [structured, eventBreadcrumbJsonLd(
      eventBreadcrumbs({city: event!.city, title: shown.item.event.title}), {origin: brand.web.origin, path: shown.path})];
    content = event && shown ?
      <Event listing={event.listing} mapImageUrl={eventRoute!.mapImageUrl} page={shown} /> : <Missing />;
  } else if (page === "claim") {
    content = <Claim key={location.pathname + location.search} routeState={claimRouteStateForLocation(location, directory)} />;
  } else if (page === "listing_requests") {
    const path = location.pathname.replace(/\/$/, "");
    content = path === "/listings/policy" ? <ListingPolicy policy="listingPolicy" /> :
      path === "/listings/notice-and-takedown" ? <ListingPolicy policy="takedownPolicy" /> : <ListingRequest />;
  } else if (page === "app_memberships") {
    content = <AppMemberships />;
  } else if (page === "membership_checkout") {
    content = <MembershipCheckout />;
  } else if (page === "link_unavailable") {
    content = <LinkUnavailable />;
  } else if (isLegalPageKey(page)) {
    content = <Legal page={publishedLegalContent.pages[page]} effectiveDate={publishedLegalContent.effectiveDate} contact={contact} />;
  } else content = <Missing />;
  return <PageShell>{structured !== null && <script type="application/ld+json" dangerouslySetInnerHTML={{__html: publicJsonLd(structured)}} />}{content}{page === "link_unavailable" ? null : <MarketingConsentBanner serverRendered />}</PageShell>;
}
