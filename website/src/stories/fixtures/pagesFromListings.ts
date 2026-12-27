import {eventPageCopy as copy} from "../../content/events";
import type {EventPageData} from "../../features/events/model/eventPageModel";
import {atReadTime, type OrganizerPageEvent, type OrganizerPageRecord} from "../../features/organizers/model/organizerPage";
import {organizerPolicyForListing} from "../../features/organizers/model/organizerPolicy";
import type {HostListing, HostListingCatchEvent, HostListingExternalEvent, HostListingReview} from "../../features/organizers/model/types";

type CatchItem = Extract<EventPageData["item"], {source: "catch"}>;

/**
 * The event page for an event without an eventPublicPage read model,
 * arranged from its organizer listing as functions/src/surfaces/website/publicPages/
 * pageModel.ts arranges the read model, for stories and tests that
 * hold only listings. It does not know the organizer's other events, so
 * "More from" stays empty.
 */
export function eventPageFromListing(listing: HostListing, eventId: string): EventPageData | null {
  const catchEvent = listing.catchEvents?.find((event) => event.id === eventId);
  const external = listing.externalEvents?.find((event) => event.id === eventId);
  const path = `/events/${encodeURIComponent(eventId)}/`;
  let item: EventPageData["item"];
  if (catchEvent) {
    // Catch is not a dating product (CAT-247): show a mixer as the read model does.
    const event: CatchItem["event"] = catchEvent.activityKind === "singlesMixer" ? {...catchEvent, activityKind: "openActivity",
      ...(catchEvent.title === "Singles mixer" ? {title: copy.hostedEvent} : {})} : catchEvent;
    item = {source: "catch", eventId, path, event, booking: {kind: "catch", path,
      registrationAccess: event.registrationAccess ?? "app", spotsLeft: Math.max(0, event.capacityLimit - event.bookedCount)}};
  } else if (external) {
    const event = external.activityKind === "singlesMixer" ? {...external, activityKind: "openActivity"} : external;
    item = {source: "external", eventId, path, event,
      booking: {kind: "external", url: event.sourceHref, label: event.sourceLabel}};
  } else {
    return null;
  }
  const policy = organizerPolicyForListing(listing);
  const reviews = policy.canReadPublicReviews ? listing.reviews : [];
  const summary = reviewSummaryOf(policy.canReadPublicReviews, reviews);
  const spotsLeft = item.source === "catch" ? item.booking.spotsLeft : null;
  return {
    schemaVersion: 1,
    eventId,
    organizerId: listing.id,
    path,
    item,
    capacity: item.source === "catch" ? {
      state: spotsLeft ? "open" : "full",
      capacityLimit: item.event.capacityLimit,
      bookedCount: item.event.bookedCount,
      waitlistedCount: item.event.waitlistedCount,
      spotsLeft,
      waitlistAvailable: item.event.waitlistAvailable === true,
    } : {state: "external", capacityLimit: null, bookedCount: null, waitlistedCount: null, spotsLeft: null,
      waitlistAvailable: false},
    organizer: {
      organizerId: listing.id,
      name: listing.name,
      path: listing.path,
      category: listing.category,
      city: listing.city,
      logo: listing.logo,
      verified: policy.trustState === "firstParty" || policy.trustState === "ownerVerified",
      followerCount: listing.metrics?.followerCount ?? 0,
      rating: summary.rating,
      reviewCount: reviews.length,
      verifiedReviewCount: summary.verifiedCount,
      upcomingEventCount: 0,
    },
    reviews: [...reviews].sort((a, b) => Date.parse(b.createdAt) - Date.parse(a.createdAt)).slice(0, 2),
    moreEvents: [],
  };
}

/**
 * The organizer page's record from a listing, for stories and tests that hold
 * only listings. It follows the read model's rules in functions/src/surfaces/website/publicPages/pageModel.ts.
 * The listing projection carries no women-led field, so only a page built
 * from the read model shows the label.
 */
export function organizerPageFromListing(listing: HostListing, readAt: number): OrganizerPageRecord {
  const events = [
    ...(listing.catchEvents ?? []).map(catchPageEvent),
    ...(listing.externalEvents ?? []).map(externalPageEvent),
  ];
  const policy = listing as HostListing & {authority?: {claimState?: string; ownershipState?: string; verificationStatus?: string}};
  const claimState = policy.authority?.claimState;
  const readable = listing.capabilities.publicReviews.readState === "enabled";
  const reviews = readable ? [...listing.reviews].sort((a, b) => Date.parse(b.createdAt) - Date.parse(a.createdAt)) : [];
  return atReadTime({
    organizerId: listing.id,
    path: listing.path,
    identity: {
      name: listing.name,
      headline: listing.headline,
      description: listing.description,
      category: listing.category,
      city: listing.city,
      citySlug: listing.citySlug,
      region: listing.region,
      country: listing.country,
      logo: listing.logo,
      formats: listing.formats,
      verified: policy.authority?.ownershipState === "userCreated" || claimState === "verified" ||
        policy.authority?.verificationStatus === "ownerVerified",
      indexing: listing.indexing,
    },
    links: [],
    upcomingEvents: events,
    pastMoments: [],
    reviewSummary: reviewSummaryOf(readable, reviews),
    latestReviews: reviews,
    followerCount: listing.metrics?.followerCount ?? 0,
    claim: {
      state: claimState === "claimPending" || claimState === "claimed" || claimState === "verified" ? claimState : "unclaimed",
      claimable: listing.capabilities.claimRequest.state === "enabled",
      href: listing.claim.href,
      label: listing.claim.label,
    },
    capabilities: listing.capabilities,
    profile: {listingVariant: listing.listingVariant, facts: listing.facts, sources: listing.sources,
      ...(listing.host ? {host: listing.host} : {})},
    womenLed: false,
    tracking: null,
  }, readAt);
}

const eventPath = (eventId: string) => `/events/${encodeURIComponent(eventId)}/`;

function catchPageEvent(event: HostListingCatchEvent): OrganizerPageEvent {
  return {
    source: "catch", eventId: event.id, path: eventPath(event.id), event,
    booking: {kind: "catch", path: eventPath(event.id), registrationAccess: event.registrationAccess ?? "app",
      spotsLeft: Math.max(0, event.capacityLimit - event.bookedCount)},
  };
}

function externalPageEvent(event: HostListingExternalEvent): OrganizerPageEvent {
  return {
    source: "external", eventId: event.id, path: eventPath(event.id), event,
    booking: {kind: "external", url: event.sourceHref, label: event.sourceLabel},
  };
}

function reviewSummaryOf(readable: boolean, reviews: readonly HostListingReview[]): OrganizerPageRecord["reviewSummary"] {
  const distribution = {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0};
  for (const review of reviews) {
    const stars = String(Math.min(5, Math.max(1, Math.round(review.rating)))) as keyof typeof distribution;
    distribution[stars] += 1;
  }
  const verified = reviews.filter((review) => review.verificationStatus === "verified");
  // The canonical score averages verified reviews only.
  const rating = verified.length ? verified.reduce((sum, review) => sum + review.rating, 0) / verified.length : null;
  return readable ?
    {readState: "enabled", rating, count: reviews.length, verifiedCount: verified.length, distribution} :
    {readState: "disabled", rating: null, count: 0, verifiedCount: 0, distribution};
}
