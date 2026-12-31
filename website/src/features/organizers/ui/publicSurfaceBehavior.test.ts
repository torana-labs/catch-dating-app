import fs from "node:fs";
import path from "node:path";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {createElement, Fragment} from "react";
import {renderToStaticMarkup} from "react-dom/server";
import {describe, expect, it} from "vitest";
import {eventDetailCopy} from "../../../content/events";
import {
  buildPublicEventDetailRecords,
  getEventDetailForPath,
} from "../../events/model/eventDetailModel";
import {buildEventPageView} from "../../events/model/eventPageModel";
import {EventBookingCard, EventPageMain} from "../../events/ui/sections/EventPageSections";
import {hostListings} from "../model/data";
import {organizerPageCopy} from "../../../content/organizerPage";
import {HostListingPage} from "./HostListingPage";
import {organizerPageView} from "../model/organizerPageView";
import {organizerPolicyForListing} from "../model/organizerPolicy";
import {getHostListingRouteForPath} from "../model/routing";
import type {HostListing} from "../model/types";
import {eventPageFromListing, organizerPageFromListing} from "../../../stories/fixtures/pagesFromListings";

const samplePlan = "Sample supper";
const sampleRun = "Sample river run";

type MatrixExpectation = {
  disposition: string;
  target?: string;
  variant?: string;
};
type MatrixConfiguration = {
  expectations: Record<string, MatrixExpectation>;
  id: string;
  values: Record<string, string>;
};
type MatrixSurface = {
  configurations: MatrixConfiguration[];
  id: string;
  platform: "app" | "web";
};

const matrix = JSON.parse(fs.readFileSync(path.resolve(
  process.cwd(),
  "../design/public_surface_behavior.json"
), "utf8")) as {
  proofHarnesses: Array<{configurationIds: string[]; id: string}>;
  surfaces: MatrixSurface[];
};
const webSurfaces = matrix.surfaces.filter((surface) => surface.platform === "web");
const configurations = webSurfaces.flatMap((surface) =>
  surface.configurations.map((configuration) => ({configuration, surfaceId: surface.id}))
);

describe("public surface behavior contract", () => {
  it("enumerates every registered website row", () => {
    const registered = matrix.proofHarnesses.find(
      (harness) => harness.id === "web.publicSurfaceBehavior"
    )?.configurationIds;
    expect(new Set(configurations.map(({configuration}) => configuration.id)))
      .toEqual(new Set(registered));
    expect(configurations).toHaveLength(registered?.length ?? 0);
  });

  for (const {configuration, surfaceId} of configurations) {
    it(configuration.id, () => {
      const listing = listingFor(configuration.values);
      const policy = organizerPolicyForListing(listing);
      verifyAuthorityBadge(configuration, policy.trustState);
      switch (surfaceId) {
      case "web.homeOrganizerDiscovery":
        // Settings → Discovery's defaults (features/home/model/homeDiscovery.ts): the
        // homepage shows only organizers on Catch, that is claimed or verified.
        verifyDiscovery(configuration, policy.isPubliclyReadable &&
          ["claimed", "verified"].includes(String(listing.authority.claimState)));
        break;
      case "web.organizerSearch":
        verifyDiscovery(configuration, policy.isPubliclyReadable);
        break;
      case "web.organizerListing":
        verifyListing(configuration, listing);
        break;
      case "web.eventDetail":
        verifyEventDetail(configuration, listing, policy);
        break;
      case "web.claim":
        verifyClaim(configuration, policy);
        break;
      default:
        throw new Error(`Unowned website behavior surface ${surfaceId}.`);
      }
    });
  }
});

function listingFor(values: Record<string, string>): HostListing {
  const base = hostListings[0];
  const managed = ["userCreated", "claimed", "transferred"].includes(
    values["organizer.ownershipState"] ?? "programmatic"
  ) || ["claimed", "verified"].includes(
    values["organizer.claimState"] ?? "unclaimed"
  );
  return {
    ...base,
    authority: {
      ...base.authority,
      appVisibility: values["organizer.appVisibility"] ?? "discoverable",
      claimState: values["organizer.claimState"] ?? "unclaimed",
      ownershipState: values["organizer.ownershipState"] ?? "programmatic",
      publishStatus: values["organizer.publishStatus"] ?? "published",
      verificationStatus: values["organizer.verificationStatus"] ?? "unverified",
    },
    capabilities: {
      claimRequest: {
        state: values["website.claimRequestCapability"] ?? "disabled",
        reason: "Matrix claim capability is unavailable.",
      },
      publicReviews: {
        targetState: values["website.publicReviewTargetCapability"] ?? "disabled",
        readState: values["website.publicReviewReadCapability"] ?? "disabled",
        writeState: values["website.publicReviewWriteCapability"] ?? "disabled",
        reason: "Matrix review capability is unavailable.",
      },
      supply: managed ? {
        mode: "claimed_managed",
        bookable: true,
        paymentsEnabled: true,
        waitlistEnabled: true,
        hostContactEnabled: true,
        claimable: false,
        reviewPolicy: "attended_event_only",
      } : {
        mode: "unclaimed_read_only",
        bookable: false,
        paymentsEnabled: false,
        waitlistEnabled: false,
        hostContactEnabled: false,
        claimable: true,
        reviewPolicy: "after_event_end",
      },
    },
  } as HostListing;
}

function verifyAuthorityBadge(
  configuration: MatrixConfiguration,
  trustState: ReturnType<typeof organizerPolicyForListing>["trustState"]
) {
  const expected = configuration.expectations["organizer.provenanceBadge"];
  if (!expected?.variant) return;
  const variant = {
    crawledUnclaimed: "crawled-unclaimed",
    sourceBacked: "crawled-source-backed",
    claimPending: "claim-pending",
    claimedUnverified: "claimed-source-backed",
    firstParty: "first-party",
    ownerVerified: "claimed-verified",
    suppressed: "suppressed",
    unknown: "unknown",
  }[trustState];
  expect(variant).toBe(expected.variant);
}

function verifyDiscovery(
  configuration: MatrixConfiguration,
  isPubliclyReadable: boolean
) {
  const contentKey = configuration.expectations["organizer.card"] ?
    "organizer.card" : "organizer.result";
  expect(configuration.expectations[contentKey].disposition)
    .toBe(isPubliclyReadable ? "visibleReadOnly" : "hidden");
  expect(configuration.expectations["organizer.openDetail"].disposition)
    .toBe(isPubliclyReadable ? "visibleWeb" : "hidden");
}

function verifyListing(configuration: MatrixConfiguration, organizer: HostListing) {
  const {expectations, values} = configuration;
  const past = values["event.lifecycle"] === "past";
  const external = values["event.supply"] === "external";
  const eventId = "matrix-listing-event";
  const when = past ? {startTime: "2020-01-01T10:00:00.000Z", endTime: "2020-01-01T12:00:00.000Z"} :
    {startTime: "2099-01-01T10:00:00.000Z", endTime: "2099-01-01T12:00:00.000Z"};
  const event = {id: eventId, title: eventId, activityKind: "socialRun", timezone: "Asia/Kolkata", date: "1 Jan", location: "Indore",
    summary: "Matrix listing fixture.", priceLabel: "Free", ...when};
  const sourceHref = "https://luma.com/matrix-event";
  const listing = {
    ...organizer,
    reviews: [{id: "matrix-review", eventId: null, reviewerName: "Matrix guest", rating: 5, comment: "A welcoming run.",
      createdAt: "2026-07-20T10:00:00.000Z", verificationStatus: "unverified", source: "publicListing", isAnonymous: false, ownerResponse: null}],
    catchEvents: external ? [] : [{...event, role: "hostEventSetup", timeline: past ? "past" : "upcoming", capacityLimit: 20, bookedCount: 10,
      checkedInCount: 0, waitlistedCount: 0}],
    externalEvents: external ? [{...event, availability: "read_only_external", sourceLabel: "Luma", sourceHref, externalLinkCount: 1,
      dedupeKey: "matrix-external-event"}] : [],
  } as HostListing;
  const readAt = Date.parse("2026-07-24T00:00:00.000Z");

  // The route, then the page itself: what a visitor can press is what the row says.
  const route = getHostListingRouteForPath(listing.path, [listing]);
  expect(expectations["route.access"].disposition).toBe(route ? "visibleWeb" : "hidden");
  const page = document.createElement("div");
  page.innerHTML = route ? renderToStaticMarkup(createElement(QueryClientProvider, {client: new QueryClient()},
    createElement(HostListingPage, {listing: route.listing, page: organizerPageFromListing(route.listing, readAt), readAt, backends: {
      followByPhone: null,
      submitReview: values["website.reviewRuntimeAvailability"] === "available" ? async () => "pending" as const : null,
    }}))) : "";
  const main = page.querySelector("#profile");
  const has = (selector: string) => Boolean(main?.querySelector(selector));
  const button = (label: string) => [...main?.querySelectorAll("button") ?? []].some((item) => item.textContent === label);

  const claimHref = `/claim/?listing=${encodeURIComponent(listing.id)}`;
  expect(expectations["organizer.claim"]).toEqual(has(`a[href="${claimHref}"]`) ?
    {disposition: "visibleWeb", target: "/claim/?listing=:id"} : {disposition: "hidden"});
  expect(expectations["review.read"].disposition).toBe(main?.textContent?.includes("A welcoming run.") ? "visibleReadOnly" : "hidden");
  expect(expectations["review.write"]).toEqual(button(organizerPageCopy.writeReview) ?
    {disposition: "visibleWeb", target: "#reviews"} : {disposition: "hidden"});
  expect(expectations["event.catchAction"].disposition).toBe(has(`a[href="/events/${eventId}/"]`) ? "visibleWeb" : "hidden");
  expect(expectations["event.externalAction"].disposition).toBe(has(`a[href="${sourceHref}"]`) ? "visibleExternal" : "hidden");
  expect(expectations["organizer.save"].disposition).toBe(button(organizerPageCopy.follow) ? "visibleWeb" : "hidden");
  expect(expectations["organizer.share"].disposition).toBe(button(organizerPageCopy.share) ? "visibleWeb" : "hidden");

  // The projection's own write switch does not decide it: the page's rule does.
  const writable = (writeState: string) => organizerPageView(organizerPageFromListing({...listing, capabilities: {...listing.capabilities,
    publicReviews: {...listing.capabilities.publicReviews, writeState}}} as HostListing, readAt), readAt).reviews.writable;
  expect(writable("enabled")).toBe(writable("disabled"));
}

function verifyClaim(
  configuration: MatrixConfiguration,
  policy: ReturnType<typeof organizerPolicyForListing>
) {
  const {expectations, values} = configuration;
  const session = values["viewer.session"];
  const runtimeAvailable = values["website.claimRuntimeAvailability"] === "available";
  const selectedListingAvailable = policy.isPubliclyReadable;
  const canRequest = selectedListingAvailable && policy.canRequestClaim;
  const claimState = values["organizer.claimState"];
  const alreadyOwned = ["claimed", "verified"].includes(claimState) ||
    values["organizer.ownershipState"] === "userCreated";

  // One path: a phone sign-in, then a code or a review request. A pending
  // review still offers a code; the panel says so.
  const pending = claimState === "claimPending";
  const expected = !selectedListingAvailable || alreadyOwned || (!canRequest && !pending) ? {
    signIn: "hidden", form: "hidden", submit: "hidden", status: "visibleReadOnly",
  } : !runtimeAvailable ? {
    signIn: "hidden", form: "hidden", submit: "hidden", status: "visibleReadOnly",
  } : session === "resolving" ? {
    signIn: "visibleDisabled", form: "hidden", submit: "hidden", status: pending ? "visibleReadOnly" : "hidden",
  } : session === "guest" ? {
    signIn: "visibleWeb", form: "hidden", submit: "hidden", status: pending ? "visibleReadOnly" : "hidden",
  } : {
    signIn: "hidden", form: "visibleReadOnly", submit: "visibleWeb", status: pending ? "visibleReadOnly" : "hidden",
  };

  expect(expectations["claim.signIn"].disposition).toBe(expected.signIn);
  expect(expectations["claim.form"].disposition).toBe(expected.form);
  expect(expectations["claim.submit"].disposition).toBe(expected.submit);
  expect(expectations["claim.status"].disposition).toBe(expected.status);
}

function verifyEventDetail(
  configuration: MatrixConfiguration,
  listing: HostListing,
  policy: ReturnType<typeof organizerPolicyForListing>
) {
  const {expectations, values} = configuration;
  const supply = values["event.supply"];
  const eventId = `matrix-${supply}`;
  const eventListing = {
    ...listing,
    reviews: [{
      id: "matrix-event-review", eventId: "previous-event", reviewerName: "Matrix attendee",
      rating: 5, comment: "A welcoming event.", createdAt: "2026-07-20T10:00:00.000Z",
      verificationStatus: "verified", source: "catchEvent", isAnonymous: false,
      ownerResponse: null,
    }],
    catchEvents: supply === "catchNative" ? [{
      id: eventId,
      role: "hostEventSetup",
      title: samplePlan,
      activityKind: "dinner",
      timeline: "upcoming",
      startTime: "2099-01-01T10:00:00.000Z",
      endTime: "2099-01-01T12:00:00.000Z",
      timezone: "Asia/Kolkata",
      date: "Jan 1, 2099, 3:30 PM-5:30 PM",
      location: "Mumbai",
      summary: "Matrix event detail fixture.",
      capacityLimit: 20,
      bookedCount: 10,
      checkedInCount: 0,
      waitlistedCount: 0,
      priceLabel: "₹1,500",
    }] : [],
    externalEvents: supply === "external" ? [{
      id: eventId,
      title: sampleRun,
      activityKind: "socialRun",
      availability: "read_only_external",
      startTime: "2099-01-01T10:00:00.000Z",
      endTime: "2099-01-01T12:00:00.000Z",
      timezone: "Asia/Kolkata",
      date: "Jan 1, 2099, 3:30 PM-5:30 PM",
      location: "Indore",
      summary: "Matrix external event detail fixture.",
      priceLabel: "Free RSVP",
      sourceLabel: "Luma",
      sourceHref: "https://luma.com/matrix-event",
      externalLinkCount: 1,
      dedupeKey: "matrix-external-event",
    }] : [],
  } as HostListing;
  const records = buildPublicEventDetailRecords(
    [eventListing],
    Date.parse("2026-07-24T00:00:00.000Z")
  );
  const event = getEventDetailForPath(`/events/${eventId}/`, records);
  const readable = policy.isPubliclyReadable;

  expect(expectations["route.access"].disposition)
    .toBe(readable ? "visibleWeb" : "hidden");
  expect(Boolean(event)).toBe(readable);
  expect(expectations["event.details"].disposition)
    .toBe(readable ? "visibleReadOnly" : "hidden");
  expect(expectations["event.webGuestJourney"].disposition)
    .toBe(readable && supply === "catchNative" ? "visibleWeb" : "hidden");
  expect(expectations["event.officialSource"].disposition)
    .toBe(readable && supply === "external" ? "visibleExternal" : "hidden");
  expect(expectations["organizer.openDetail"].disposition)
    .toBe(readable ? "visibleWeb" : "hidden");
  expect(expectations["review.read"].disposition).toBe(
    event && policy.canReadPublicReviews && event.listing.reviews.length
      ? "visibleReadOnly" : "hidden"
  );

  // Exercise the same rendered sections as the page, so stale policy-only
  // expectations cannot keep an obsolete booking or claim action green.
  const page = event ? eventPageFromListing(event.listing, event.eventId) : null;
  const view = page ? buildEventPageView(page) : null;
  const root = document.createElement("div");
  root.innerHTML = view ? renderToStaticMarkup(createElement(Fragment, null,
    createElement(EventPageMain, {view}),
    createElement(EventBookingCard, {view, catchEntry: createElement("span", {"data-guest-entry": ""}),
      onExternalClick: () => undefined}),
  )) : "";
  expect(Boolean(root.querySelector("[data-guest-entry]")))
    .toBe(expectations["event.webGuestJourney"].disposition === "visibleWeb");
  expect(Boolean(root.querySelector('a[href="https://luma.com/matrix-event"]')))
    .toBe(expectations["event.officialSource"].disposition === "visibleExternal");
  expect(Boolean(root.querySelector(`a[href="${event?.listing.path}"]`)))
    .toBe(expectations["organizer.openDetail"].disposition === "visibleWeb");
  expect(root.querySelector('a[href^="/claim/"]')).toBeNull();
  expect(Boolean(root.querySelector("#event-reviews")))
    .toBe(expectations["review.read"].disposition === "visibleReadOnly");
  if (page) {
    expect(renderToStaticMarkup(createElement(EventPageMain, {view: buildEventPageView({...page, reviews: []})})))
      .not.toContain('id="event-reviews"');
  }
}
