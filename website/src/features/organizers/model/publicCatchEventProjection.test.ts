import {expect, it, vi} from "vitest";
import {projectLivePublicCatchEvent as project, projectPublicCatchEventSnapshot as snapshot} from "./publicCatchEventProjection";
const itineraryTitle = "Fixture stop";
const base = () => ({organizerId: "host", publicationState: "published", status: "active",
  startTime: {toMillis: () => 9e12}, endTime: {toMillis: () => 9e12 + 3600000},
  meetingLocation: {name: "Park"}, eventFormat: {activityKind: "socialRun"},
  capacityLimit: 20, bookedCount: 2, priceInPaise: 0, currency: "INR",
  publicRegistrationEnabled: true, publicRegistrationMode: "free"});
it("requires explicit public active state before decoding rich fields", () => {
  const read = vi.fn(() => {throw Error();});
  for (const publicationState of [undefined, "private", "archived"]) {
    expect(project("event", {publicationState, get startTime() {return read();}})).toBeNull();
  }
  expect(read).not.toHaveBeenCalled();
  expect(project("event", {...base(), status: "cancelled"})).toBeNull();
});
it("keeps free international events and opens paid ones where the catalog has checkout", () => {
  expect(project("event", {...base(), currency: "USD"})?.event)
    .toMatchObject({currency: "USD", registrationMode: "free", priceLabel: "Free"});
  const paid = (currency: string) => project("event", {...base(), priceInPaise: 150000,
    currency, publicRegistrationMode: "paid"});
  for (const currency of ["INR", "NPR", "AUD", "USD"]) {
    expect(paid(currency)?.event, currency).toMatchObject({currency, registrationMode: "paid",
      publicRegistrationEnabled: true, registrationAccess: "open", amountPaise: 150000});
  }
  // No provider serves GBP, and an unknown currency has no market.
  for (const currency of ["GBP", "XYZ"]) expect(paid(currency), currency).toBeNull();
});
it("withholds malformed identities, dates, prices, and timezones", () => {
  for (const change of [{capacityLimit: 0}, {bookedCount: -1},
    {priceInPaise: -1}, {startTime: {toMillis: () => {throw Error();}}},
    {endTime: {toMillis: () => 1}}, {eventTimezone: "invalid"}]) {
    expect(project("event", {...base(), ...change})).toBeNull();
  }
  expect(project("bad/id", base())).toBeNull();
});
it("displays restricted events without an open checkout CTA", () => {
  const admission = {format: "open", privateAccessPolicy: {mode: "none"}};
  const policy = {admission, pricing: {basePriceInPaise: 0}};
  expect(project("event", {...base(), eventPolicy: policy})?.event.registrationMode).toBe("free");
  for (const change of [{inviteRequired: true}, {membershipRequired: true},
    {manualApprovalRequired: true}, {privateAccessPolicy: {mode: "inviteCode"}},
    {cohortCapacityLimits: {men: 2}}, {balancedRatioPolicy: {}},
    {crossPathsPairInventory: {enabled: true}}]) {
    expect(project("event", {...base(), eventPolicy: {...policy, admission: {...admission, ...change}}})?.event)
      .toMatchObject({registrationMode: "closed", publicRegistrationEnabled: false});
  }
  for (const change of [{constraints: {maxMen: 3}}, {crossPathsPairHeldCount: 1},
    {crossPathsPairConfirmedCount: 1}, {crossPathsPairHeldCohortCounts: {men: 1}},
    {eventPolicy: {...policy, pricing: {basePriceInPaise: 0, demandPricingRules: [{}]}}}]) {
    expect(project("event", {...base(), ...change})?.event.registrationMode).toBe("closed");
  }
});
it("rejects cached, pending and oversized snapshots before decoding and handles removal", () => {
  const data = vi.fn(() => base());
  const source = {metadata: {fromCache: false, hasPendingWrites: false}, size: 1, docs: [{id: "event", data}]};
  for (const change of [{metadata: {fromCache: true, hasPendingWrites: false}},
    {metadata: {fromCache: false, hasPendingWrites: true}}, {size: 401}]) {
    expect(snapshot({...source, ...change})).toBeNull();
  }
  expect(data).not.toHaveBeenCalled();
  expect(snapshot(source)).toHaveLength(1);
  expect(snapshot({...source, size: 0, docs: []})).toEqual([]);
});
it("projects canonical optional media, venues and itinerary without private metadata", () => {
  const venue = {name: "Park", latitude: 0, longitude: 0, notes: null};
  const itinerary = [{id: "stop1", kind: "stop", offsetMinutes: 0, title: itineraryTitle, location: venue, description: null}];
  const event = project("event", {...base(), meetingLocation: venue, itinerary,
    photoUrl: "https://example.com/legacy.jpg", eventPhotos: [
      {url: "https://example.com/later.jpg", position: 2},
      {url: "https://example.com/rejected.jpg", position: 0, moderation: {status: "rejected"}},
      {url: "https://example.com/first.jpg", position: 1, storagePath: "private/path"},
    ]})?.event;
  expect(event).toMatchObject({photoUrl: "https://example.com/first.jpg", meetingLocation: venue, itinerary});
  expect(JSON.stringify(event)).not.toContain("private/path");
});
it("omits malformed optional values using the shared constraints", () => {
  for (const change of [
    {itinerary: [{id: "stop", kind: "stop", title: itineraryTitle, offsetMinutes: -1}]},
    {itinerary: [{id: "bad/id", kind: "stop", title: itineraryTitle, offsetMinutes: 0}]},
    {itinerary: [{id: "stop", kind: "stop", title: itineraryTitle, offsetMinutes: 0, location: {name: "Venue", latitude: 91, longitude: 0}}]},
    {itinerary: null},
  ]) expect(project("event", {...base(), ...change})?.event.itinerary).toBeUndefined();
  for (const photoUrl of [null, "javascript:alert(1)", "http://example.com/a.jpg", "bad", "https://user:pass@example.com/a.jpg"]) {
    expect(project("event", {...base(), photoUrl})?.event.photoUrl).toBeNull();
  }
});
it("keeps a published event with no optional end time", () => {
  const event = project("event", {...base(), endTime: undefined})?.event;
  expect(event?.endTime).toBeNull();
  expect(event?.date).not.toContain(" – ");
});

it("cannot restore moderated artwork through the legacy cover URL", () => {
  for (const status of ["pending", "rejected"]) {
    expect(project("event", {...base(), photoUrl: "https://example.com/cover.jpg", eventPhotos: [
      {url: "https://example.com/cover.jpg", position: 0, moderation: {status}},
    ]})?.event.photoUrl).toBeNull();
  }
});
it("publishes the badge only for explicit participation declarations", () => {
  // Rotations is a valid declaration but dating framing, so it is never public (CAT-247).
  expect(project("event", {...base(), catchExperienceActivities: ["introductions", "rotations"]})?.event.catchExperienceActivities).toEqual(["introductions"]);
  for (const value of [undefined, [], ["checkIn"], ["rotations"], ["rotations", "logistics"], ["rotations", "rotations"]]) {
    expect(project("event", {...base(), catchExperienceActivities:value, eventFormat:{activityKind:"singlesMixer",defaultModuleIds:["firstHello"]}})?.event.catchExperienceActivities).toBeUndefined();
  }
});

it("projects only explicitly public guest notes and canonical admission constraints", () => {
  const event = project("event", {...base(), constraints: {minAge: 21, maxAge: 35},
    eventFormat: {activityKind: "dinner", activityDetails: {privateNotes: "PRIVATE", publicDetails: {
      requirements: "Bring ID.", accessibility: "Step-free access.", included: "Dinner.", privateField: "PRIVATE",
    }}}, eventPolicy: {admission: {format: "manualApproval", manualApprovalRequired: true,
      privateAccessPolicy: {mode: "none", code: "SECRET"}, waitlistPolicy: {mode: "manualReview"}},
      pricing: {basePriceInPaise: 0}, cancellation: {policyId: "standard"}},
  })?.event;
  expect(event).toMatchObject({requirements: "Ages 21–35. Bring ID.", accessibility: "Step-free access.",
    included: "Dinner.", admissionLabels: ["approval"], registrationAccess: "restricted", waitlistAvailable: true, cancellationPolicy: "standard"});
  expect(JSON.stringify(event)).not.toMatch(/PRIVATE|SECRET/);
  expect(project("event", {...base(), constraints: {minAge: 40, maxAge: 20},
    eventFormat: {activityKind: "dinner", activityDetails: {publicDetails: {requirements: "x".repeat(2001), accessibility: {secret: true}}}},
  })?.event.requirements).toBeUndefined();
});

it("reflects edited and cleared host guest notes without stale fallbacks", () => {
  for (const publicDetails of [
    {accessibility: "Step-free entrance", included: "Dinner"},
    {accessibility: "Lift at the rear", included: "Water"},
    {},
  ]) {
    const record = project("event", {...base(), eventFormat: {
      activityKind: "dinner", activityDetails: {publicDetails, privateNotes: "Private marker"},
    }})?.event;
    expect(record?.accessibility).toBe(publicDetails.accessibility);
    expect(record?.included).toBe(publicDetails.included);
    expect(JSON.stringify(record)).not.toContain("Private marker");
  }
});
it("leaves link-only events out of the live listing feed", () => {
  const source = {metadata: {fromCache: false, hasPendingWrites: false}, size: 2, docs: [
    {id: "listed", data: () => base()}, {id: "secret", data: () => ({...base(), listing: "link"})}]};
  expect(snapshot(source)?.map((row) => row.event.id)).toEqual(["listed"]);
});

it("keeps the running order off the page while the host hides the plan", () => {
  const itinerary = [{id: "gather", kind: "gather", offsetMinutes: 0, title: itineraryTitle}];
  expect(project("event", {...base(), itinerary})?.event.itinerary).toEqual(itinerary);
  expect(project("event", {...base(), itinerary, planVisibleToGuests: false})?.event).not.toHaveProperty("itinerary");
});
it("projects the host's guest settings only when they differ from the defaults", () => {
  expect(project("event", base())?.event).not.toHaveProperty("showGuestList");
  const settings = project("event", {...base(), showGuestList: false, priceHiddenUntilBookingOpens: true,
    publicRegistrationEnabled: false, externalBooking: {provider: "luma", url: "https://lu.ma/run"}})?.event;
  expect(settings).toMatchObject({showGuestList: false, priceHidden: true,
    externalBooking: {provider: "luma", url: "https://lu.ma/run"}});
  // An open registration shows the price; an http ticket link is dropped.
  const open = project("event", {...base(), priceHiddenUntilBookingOpens: true,
    externalBooking: {provider: "luma", url: "http://lu.ma/run"}})?.event;
  expect(open).not.toHaveProperty("priceHidden");
  expect(open).not.toHaveProperty("externalBooking");
});
it("never puts a hidden price on the page, from the event or its public copy (#1666)", () => {
  const hidden = {...base(), priceInPaise: 50000, priceHiddenUntilBookingOpens: true,
    publicRegistrationEnabled: false, publicRegistrationMode: undefined};
  const {priceInPaise: _omitted, ...copy} = hidden;
  for (const raw of [hidden, copy]) {
    const event = project("event", raw)?.event;
    expect(event).toMatchObject({priceHidden: true, amountPaise: 0, priceLabel: "", registrationMode: "closed"});
    expect(JSON.stringify(event)).not.toContain("50000");
  }
  // A missing price is still malformed unless the host hid it.
  const {priceInPaise: _gone, ...unpriced} = base();
  expect(project("event", unpriced)).toBeNull();
});
