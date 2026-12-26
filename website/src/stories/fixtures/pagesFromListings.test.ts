import {describe, expect, it} from "vitest";
import {buildEventPageView} from "../../features/events/model/eventPageModel";
import {hostListings} from "../../features/organizers/model/data";
import type {HostListing, HostListingCatchEvent, HostListingExternalEvent} from "../../features/organizers/model/types";
import {hostListings as demoListings} from "./hostListings";
import {organizerPageReadAt} from "./organizerPages";
import {eventPageFromListing, organizerPageFromListing} from "./pagesFromListings";

const catchEvent: HostListingCatchEvent = {
  id: "listing-dinner", role: "hostEventSetup", title: "Singles mixer", activityKind: "singlesMixer", timeline: "upcoming",
  startTime: "2099-01-01T13:30:00.000Z", endTime: "2099-01-01T15:30:00.000Z", timezone: "Asia/Kolkata",
  date: "Thu, 1 Jan 2099, 7:00 PM-9:00 PM", location: "Bandra West, Mumbai", summary: "A hosted evening.",
  capacityLimit: 20, bookedCount: 20, checkedInCount: 0, waitlistedCount: 3, waitlistAvailable: true,
  priceLabel: "₹1,500", admissionLabels: ["approval"], catchExperienceActivities: ["introductions"],
  cancellationPolicy: "flexible",
};
const externalEvent: HostListingExternalEvent = {
  id: "listing-run", title: "Sunset run", activityKind: "socialRun", availability: "read_only_external",
  startTime: "2099-01-02T12:00:00.000Z", endTime: null, timezone: "Asia/Kolkata", date: "Fri, 2 Jan 2099, 5:30 PM",
  location: "Worli Sea Face, Mumbai", summary: "A sunset run.", priceLabel: "₹799", sourceLabel: "Luma",
  sourceHref: "https://lu.ma/example-run", externalLinkCount: 1, dedupeKey: "listing-run-2099",
};

function listing(reviewsReadable: boolean): HostListing {
  const base = hostListings[0];
  return {
    ...base,
    authority: {...base.authority, publishStatus: "published"},
    capabilities: {...base.capabilities, publicReviews: {targetState: reviewsReadable ? "enabled" : "disabled",
      readState: reviewsReadable ? "enabled" : "disabled", writeState: "disabled", reason: "Test fixture."}},
    catchEvents: [catchEvent],
    externalEvents: [externalEvent],
    reviews: [1, 2, 3].map((day) => ({
      id: `review-${day}`, eventId: null, reviewerName: `Guest ${day}`, rating: 5, comment: "Lovely.",
      createdAt: `2026-07-0${day}T10:00:00.000Z`, verificationStatus: "verified" as const, source: "catchEvent" as const,
      isAnonymous: false, ownerResponse: null,
    })),
  };
}

describe("eventPageFromListing", () => {
  it("arranges a Catch event as its read model would, without dating framing", () => {
    const page = eventPageFromListing(listing(true), "listing-dinner");
    expect(page?.item.source).toBe("catch");
    const event = page?.item.event as HostListingCatchEvent;
    expect([event.activityKind, event.title, event.admissionLabels, event.catchExperienceActivities])
      .toEqual(["openActivity", "Hosted event", ["approval"], ["introductions"]]);
    expect(page?.capacity).toEqual({state: "full", capacityLimit: 20, bookedCount: 20, waitlistedCount: 3, spotsLeft: 0,
      waitlistAvailable: true});
    expect(page?.reviews.map((review) => review.id)).toEqual(["review-3", "review-2"]);
    expect(page?.moreEvents).toEqual([]);
    const view = buildEventPageView(page!, Date.parse("2098-12-01T00:00:00.000Z"));
    expect(view.kicker).not.toMatch(/single|mixer|dating/iu);
    expect([view.going, view.price.places]).toEqual([20, "Full"]);
  });

  it("books an imported event on its source", () => {
    const page = eventPageFromListing(listing(true), "listing-run");
    expect(page?.item.booking).toEqual({kind: "external", url: "https://lu.ma/example-run", label: "Luma"});
    expect(page?.capacity.state).toBe("external");
  });

  it("withholds reviews the organiser's page cannot show, and unknown events", () => {
    expect(eventPageFromListing(listing(false), "listing-run")?.reviews).toEqual([]);
    expect(eventPageFromListing(listing(true), "missing")).toBeNull();
  });
});

describe("organizerPageFromListing", () => {
  const demo = (demoListings as HostListing[]).find((listing) => listing.catchEvents?.length)!;

  it("builds the same record from a listing, as the read model's builder does", () => {
    const record = organizerPageFromListing(demo, Date.parse("2026-01-01T00:00:00Z"));
    expect(record).toMatchObject({organizerId: demo.id, path: demo.path, links: [], womenLed: false,
      followerCount: demo.metrics?.followerCount ?? 0, identity: {name: demo.name, verified: true}});
    const ids = [...record.upcomingEvents, ...record.pastMoments].map((item) => item.eventId).sort();
    expect(ids).toEqual((demo.catchEvents ?? []).map((event) => event.id).sort());
    for (const item of record.upcomingEvents) {
      expect(item.booking).toMatchObject({kind: "catch", path: `/events/${item.eventId}/`});
    }
  });

  it("averages verified reviews only, counts every review and hides them when they are not readable", () => {
    const reviews = [
      {...demo.reviews[0], rating: 5, verificationStatus: "verified" as const, createdAt: "2026-01-01T00:00:00Z"},
      {...demo.reviews[0], rating: 3, verificationStatus: "verified" as const, createdAt: "2026-02-01T00:00:00Z"},
      {...demo.reviews[0], rating: 1, verificationStatus: "unverified" as const, createdAt: "2026-03-01T00:00:00Z"},
    ];
    const readable = {...demo, reviews, capabilities: {...demo.capabilities,
      publicReviews: {...demo.capabilities.publicReviews, readState: "enabled" as const}}};
    const record = organizerPageFromListing(readable, organizerPageReadAt);
    expect(record.reviewSummary).toEqual({readState: "enabled", rating: 4, count: 3, verifiedCount: 2,
      distribution: {"1": 1, "2": 0, "3": 1, "4": 0, "5": 1}});
    expect(record.latestReviews.map((review) => review.createdAt)).toEqual(
      ["2026-03-01T00:00:00Z", "2026-02-01T00:00:00Z", "2026-01-01T00:00:00Z"]);
    const hidden = organizerPageFromListing({...readable, capabilities: {...readable.capabilities,
      publicReviews: {...readable.capabilities.publicReviews, readState: "disabled"}}}, organizerPageReadAt);
    expect(hidden).toMatchObject({latestReviews: [], reviewSummary: {readState: "disabled", count: 0, rating: null}});
  });

  it("reads an organizer who made their page, or whose ownership was checked, as verified, and a sourced listing as not", () => {
    const listed = hostListings[0];
    const verified = (authority: Partial<HostListing["authority"]>) =>
      organizerPageFromListing({...listed, authority: {...listed.authority, ...authority}}, organizerPageReadAt).identity.verified;
    expect(verified({claimState: "verified", ownershipState: "userCreated", verificationStatus: "ownerVerified"})).toBe(true);
    expect(verified({ownershipState: "claimed", claimState: "claimed", verificationStatus: "ownerVerified"})).toBe(true);
    expect(verified({})).toBe(false);
  });
});
