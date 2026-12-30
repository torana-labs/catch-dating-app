import {describe, expect, it} from "vitest";
import {activeMarket} from "@content/markets";
import {hostListings} from "../../organizers/model/data";
import type {HostListing, HostListingCatchEvent} from "../../organizers/model/types";
import {cityPlansFromListings} from "./cityPlansFromListings";

const now = Date.parse("2026-01-01T00:00:00.000Z");
const city = activeMarket.cities.find((item) => item.status === "live")!;
const event = (id: string, startTime: string) => ({
  id, title: id, startTime, activityKind: "dinner", timeline: "upcoming", date: "5 January 2026", location: "Lantern Hall",
  priceLabel: "₹1,500", bookedCount: 12, capacityLimit: 20, waitlistedCount: 2, summary: "A shared table",
}) as HostListingCatchEvent;
const listing = {
  ...hostListings[0], city: city.label,
  authority: {...hostListings[0].authority, claimState: "claimed", ownershipState: "claimed", publishStatus: "published"},
  catchEvents: [event("later", "2026-01-08T13:00:00.000Z"), event("soon", "2026-01-05T13:00:00.000Z"),
    event("past", "2025-12-20T13:00:00.000Z"), event("far", "2026-03-01T13:00:00.000Z")],
} as HostListing;

describe("cityPlansFromListings", () => {
  it("lists the next two weeks' events soonest first, each linking to its own page", () => {
    const {plans, organizers, planCount, formatCounts} = cityPlansFromListings([listing], city, activeMarket.cities, now);
    expect(plans.map((plan) => [plan.eventId, plan.path])).toEqual([["soon", "/events/soon/"], ["later", "/events/later/"]]);
    expect(plans[0]).toMatchObject({format: "dinner", spotsLeft: 8, organizer: {name: listing.name, path: listing.path}});
    expect([planCount, formatCounts.dinner]).toEqual([2, 2]);
    expect(organizers[0]).toMatchObject({organizerId: listing.id, upcomingPlanCount: 2, nextPlan: {eventId: "soon"}});
  });

  it("leaves out an organizer whose page is not published", () => {
    const hidden = {...listing, authority: {...listing.authority, publishStatus: "qa"}} as HostListing;
    expect(cityPlansFromListings([hidden], city, activeMarket.cities, now)).toMatchObject({planCount: 0, plans: [], organizers: []});
  });
});
