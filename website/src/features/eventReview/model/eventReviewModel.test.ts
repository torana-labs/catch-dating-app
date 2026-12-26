import {expect, it} from "vitest";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {
  agentNeeds,
  detailRows,
  meetingLocation,
  parseBooking,
  parseReviewedEvent,
  parseReviewedOrganizer,
  readyToPublish,
  refusal,
  reviewEventId,
  searchArea,
} from "./eventReviewModel";

const start = Date.UTC(2027, 0, 10, 1, 30);
const about = "An easy 5K.";
const row = (summary: Record<string, unknown> = {}, details: Record<string, unknown> = {}) => ({summary: {
  eventId: "event-one", organizerId: "harbor", setupRevision: 3, name: "Harbor Lane Run", city: {cityId: "mumbai", marketId: "in-mh-mumbai"},
  localDate: "2027-01-10", localStartTime: "07:00", timezone: "Asia/Kolkata", startTimeMillis: start, publicationState: "private",
  status: "active", publicationReadiness: {canPublishWhenFuture: false, missing: ["venue"]},
  eventDetails: {endTimeMillis: start + 90 * 60_000, venueName: "Harbor Gate", meetingLocation: null, description: about,
    admissionTerms: {capacityLimit: 30, priceInPaise: 50000, currency: "INR", cancellationPolicyId: "standard"},
    eventFormat: {activityKind: "socialRun"}, distanceKm: 5, pace: "easy", ...details}, ...summary}});
const event = (summary = {}, details = {}) => parseReviewedEvent(row(summary, details))!;
const organizer = (extra = {}) => parseReviewedOrganizer("harbor", "owner", {name: "Harbor Lane Runners", ownerUserId: "owner",
  appVisibility: "discoverable", ...extra})!;

it("takes only a plain event id from the link", () => {
  expect(reviewEventId("?eventId=event-one")).toBe("event-one");
  for (const search of ["", "?eventId=", "?eventId=a/b", "?eventId=a%20b"]) expect(reviewEventId(search)).toBeNull();
});

it("shows every detail in the reader's words, at the event's own time", () => {
  const rows = Object.fromEntries(detailRows(event()).map(({title, value}) => [title, value]));
  expect(rows[copy.details.when]).toMatch(/Sun, Jan 10, 2027.*7:00\sAM.*90 minutes/u);
  expect(rows).toMatchObject({[copy.details.activity]: "Social run", [copy.details.price]: "₹500", [copy.details.places]: "30",
    [copy.details.refunds]: "Standard", [copy.details.distance]: "5 km · Easy pace", [copy.details.description]: about});
});

it("says what isn't set, and leaves out what doesn't apply", () => {
  const bare = detailRows(event({}, {endTimeMillis: null, admissionTerms: null, eventFormat: null, description: null}));
  expect(bare.filter(({value}) => value === copy.details.missing).map(({title}) => title)).toEqual(
    [copy.details.activity, copy.details.price, copy.details.places, copy.details.description]);
  // Setup stores 0 km at an easy pace for a dinner; a reader never sees it.
  const dinner = detailRows(event({}, {eventFormat: {activityKind: "dinner"}, distanceKm: 0, admissionTerms: {capacityLimit: 8,
    priceInPaise: 0, currency: "INR", cancellationPolicyId: "notApplicable"}})).map(({title}) => title);
  expect(dinner).not.toContain(copy.details.distance);
  expect(dinner).not.toContain(copy.details.refunds);
});

it("reads a missing or broken row as no event", () => {
  expect(parseReviewedEvent(null)).toBeNull();
  expect(parseReviewedEvent({summary: null})).toBeNull();
  expect(parseReviewedEvent({summary: {eventId: "event-one"}})).toBeNull();
});

it("sends back to the agent only what this page can't fix", () => {
  expect(agentNeeds(event({publicationReadiness: {missing: ["organizerVisibility", "duration", "venue", "somethingNew"]}})))
    .toEqual([copy.needs.duration, copy.needs.contract]);
});

it("publishes only a complete, future draft of a public organizer", () => {
  const complete = {publicationReadiness: {missing: []}};
  expect(readyToPublish(event(complete), organizer(), start - 1)).toBe(true);
  expect(readyToPublish(event(complete), organizer(), start)).toBe(false);
  expect(readyToPublish(event(), organizer(), start - 1)).toBe(false);
  expect(readyToPublish(event({...complete, publicationState: "published"}), organizer(), start - 1)).toBe(false);
  // The organizer's own row decides, before the event's summary catches up.
  const hidden = event({publicationReadiness: {missing: ["organizerVisibility"]}});
  expect(readyToPublish(hidden, organizer(), start - 1)).toBe(true);
  expect(readyToPublish(hidden, organizer({appVisibility: "hidden"}), start - 1)).toBe(false);
});

it("knows the owner, falling back to the older field", () => {
  expect(organizer().isOwner).toBe(true);
  expect(organizer({ownerUserId: undefined, hostUserId: "owner"}).isOwner).toBe(true);
  expect(organizer({ownerUserId: "someone", hostUserId: "owner"}).isOwner).toBe(false);
  expect(organizer({importProvenance: {verification: "unverified"}}).unverified).toBe(true);
});

it("searches near the event's city, and stores a place within the event's limits", () => {
  expect(searchArea("in-mh-mumbai")).toMatchObject({countryIsoCode: "IN"});
  expect(searchArea("nowhere")).toEqual({});
  const place = {placeId: "p", displayName: " ", formattedAddress: "x".repeat(900), latitude: 1, longitude: 2};
  const stored = meetingLocation(place, "Harbor Gate", "By the clock");
  expect(stored).toMatchObject({name: "Harbor Gate", placeId: "p", notes: "By the clock"});
  expect(stored.address).toHaveLength(500);
});

it("reads booking and refusals", () => {
  expect(parseBooking(null)).toEqual({open: false, revision: 0});
  expect(parseBooking({publicRegistrationEnabled: true, publicRegistrationMode: "paid", publicRegistrationRevision: 4}))
    .toEqual({open: true, revision: 4});
  expect(refusal(Object.assign(new Error("x"), {code: "functions/aborted", details: {reason: "stale"}})))
    .toEqual({code: "aborted", reason: "stale"});
  expect(refusal(null)).toEqual({code: "", reason: ""});
});
