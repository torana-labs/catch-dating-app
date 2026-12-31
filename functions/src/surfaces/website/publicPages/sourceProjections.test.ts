import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {buildOrganizerScope} from "./pageModel";
import {
  FixtureTimestamp,
  parityCase,
  parityInputs,
} from "./publicPageTestFixtures";
import {
  catchEventContribution,
  catchEventOrganizerIds,
  externalEventContribution,
  organizerContribution,
  reviewContribution,
} from "./sourceProjections";

const {now, liveMarkets} = parityInputs();
const markets = new Set(liveMarkets);
const parity = parityCase(
  "unclaimed organizer with every event and review variant");
const doc = <T extends {id: string}>(docs: T[], id: string) => {
  const found = docs.find((item) => item.id === id);
  if (!found) throw new Error(id);
  return found;
};

test("follows and private organizer fields never rebuild pages", () => {
  const {id, data} = parity.organizer;
  const before = organizerContribution(id, data, markets);
  assert(before);
  assert.equal(organizerContribution(id, {...data, followerCount: 900},
    markets), before);
  assert.equal(organizerContribution(id, {...data,
    email: "changed@example.test"}, markets), before);
  assert.notEqual(organizerContribution(id, {...data, name: "Renamed"},
    markets), before);
  assert.equal(organizerContribution(id, {...data,
    claim: {state: "suppressed"}}, markets), null);
  // An organizer that is not public contributes nothing either way.
  const draft = parityCase("draft page").organizer;
  assert.equal(organizerContribution(draft.id, draft.data, markets),
    organizerContribution(draft.id, {...draft.data, name: "Edited"},
      markets));
});

test("cancelling an event, or letting demand move its price, rebuilds", () => {
  const {id, data} = doc(parity.catchEvents, "open-upcoming");
  const before = catchEventContribution(id, data, now);
  assert(before);
  const cancelled = catchEventContribution(id,
    {...data, status: "cancelled"}, now);
  assert(cancelled);
  assert.notEqual(cancelled, before);
  assert.equal(catchEventContribution(id, {...data, status: "cancelled",
    publicationState: "private"}, now), null);
  const priced = (rules: unknown[]) => catchEventContribution(id, {...data,
    priceInPaise: 49900, publicRegistrationEnabled: false, eventPolicy: {
      ...(data.eventPolicy as object), pricing: {basePriceInPaise: 49900,
        demandPricingRules: rules}}}, now);
  assert(priced([]));
  assert.notEqual(priced([{stepInPaise: 5000}]), priced([]));
});

test("a new logo or photo rebuilds a page an owner answers for", () => {
  const uploadedAt = new FixtureTimestamp(1, 0);
  const photo = {id: "photo-1", url: "https://media.example.test/1.jpg",
    storagePath: "organizers/org/1.jpg", thumbnailUrl: null,
    thumbnailStoragePath: null, position: 0,
    createdAt: uploadedAt, updatedAt: uploadedAt};
  const changes = (name: string) => {
    const {id, data} = parityCase(name).organizer;
    const plain = organizerContribution(id, data, markets);
    assert(plain, name);
    return [{logoPhoto: photo}, {organizerPhotos: [photo]}].map((edit) =>
      organizerContribution(id, {...data, ...edit}, markets) !== plain);
  };
  assert.deepEqual(changes("owner-created organizer in another live market"),
    [true, true]);
  // An unclaimed page shows neither; only its logo's review status moves.
  assert.deepEqual(
    changes("unclaimed organizer with every event and review variant"),
    [true, false]);
});

test("bookings and public event edits rebuild; private fields do not", () => {
  const {id, data} = doc(parity.catchEvents, "open-upcoming");
  const before = catchEventContribution(id, data, now);
  assert(before);
  assert.equal(catchEventContribution(id, {...data,
    genderCounts: {men: 3}}, now), before);
  assert.notEqual(catchEventContribution(id, {...data, bookedCount: 5}, now),
    before);
  assert.equal(catchEventContribution(id, {...data,
    publicationState: "unpublished"}, now), null);
  assert.deepEqual(catchEventOrganizerIds({organizerId: "a"},
    {organizerId: "b"}), ["a", "b"]);
});

test("women-led changes rebuild pages; who set them does not", () => {
  const declaration = (value: boolean | null, extra = {}) => ({value,
    setByUid: "host-1", setByRole: "owner", setAt: Timestamp.fromMillis(1),
    lockedByAdmin: false, ...extra});
  const organizer = parity.organizer;
  const plain = organizerContribution(organizer.id, organizer.data, markets);
  const declared = organizerContribution(organizer.id,
    {...organizer.data, womenLed: declaration(true)}, markets);
  assert.notEqual(declared, plain);
  assert.equal(organizerContribution(organizer.id, {...organizer.data,
    womenLed: declaration(true, {setByUid: "manager-1",
      setAt: Timestamp.fromMillis(2)})},
  markets), declared);
  // A lock changes every event's label even when the default was false.
  assert.notEqual(organizerContribution(organizer.id, {...organizer.data,
    womenLed: declaration(false, {setByRole: "admin", lockedByAdmin: true})},
  markets), organizerContribution(organizer.id, {...organizer.data,
    womenLed: declaration(false)}, markets));

  const {id, data} = doc(parity.catchEvents, "open-upcoming");
  const before = catchEventContribution(id, data, now);
  assert.notEqual(catchEventContribution(id, {...data,
    womenLed: declaration(true)}, now), before);
  assert.equal(catchEventContribution(id, {...data,
    womenLed: declaration(null)}, now), before);
});

test("imported event takedowns rebuild their organizer's pages", () => {
  const {id, data} = doc(parity.externalEvents, "ext-public");
  assert(externalEventContribution(id, data));
  assert.equal(externalEventContribution(id, {...data,
    publicationStatus: "takenDown"}), null);
});

test("review moderation and edits rebuild; unrelated fields do not", () => {
  const {id, data} = doc(parity.reviews, "review-verified");
  const before = reviewContribution(id, data);
  assert.equal(reviewContribution(id, {...data,
    reviewerUserId: "someone"}), before);
  assert.notEqual(reviewContribution(id, {...data, comment: "Edited."}),
    before);
  assert.notEqual(reviewContribution(id, {...data,
    moderationStatus: "removed"}), before);
  assert.equal(reviewContribution(id, undefined), null);
});

const fixedReviews = {count: 0, verifiedCount: 0, verifiedAverage: null,
  distribution: {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}};

/** The pages one organizer and its events build. */
function pages(organizer: Record<string, unknown>,
  events: {catchEvents?: typeof parity.catchEvents;
    externalEvents?: typeof parity.externalEvents} = {}): string {
  return JSON.stringify(buildOrganizerScope({
    organizerId: parity.organizer.id,
    organizer: {id: parity.organizer.id, data: organizer},
    pathConflict: false, catchEvents: events.catchEvents ?? [],
    externalEvents: events.externalEvents ?? [], ambiguousEventIds: new Set(),
    reviews: [], reviewCounts: fixedReviews, recommendationCandidates: [],
    liveMarkets: markets, now}));
}

/** The fields whose loss changes the pages but would not rebuild them. */
function missedFields(full: Record<string, unknown>,
  build: (data: Record<string, unknown>) => string,
  contribution: (data: Record<string, unknown>) => string | null): string[] {
  assert.notEqual(build(full), build({}));
  return Object.keys(full).filter((field) => {
    const edited = {...full};
    delete edited[field];
    return build(edited) !== build(full) &&
      contribution(edited) === contribution(full);
  });
}

test("an organizer edit that changes the page always rebuilds it", () => {
  const {id, data} = parity.organizer;
  const link = {id: "supper", label: "Supper", subtitle: null,
    url: "https://lantern.example.com/supper", icon: null, pinned: false,
    showUntil: null};
  const note = {id: "note-1", text: "Bring a light layer.", pinned: false,
    createdAt: new FixtureTimestamp(Math.floor(now / 1000), 0)};
  const full: Record<string, unknown> = {...data, ownerLinks: [link],
    publicNotes: [note]};
  // Follower counts reach the page in batches, not on every follow.
  assert.deepEqual(missedFields(full, pages, (organizer) =>
    organizerContribution(id, organizer, markets))
    .filter((field) => field !== "followerCount"), []);
  assert.notEqual(pages({...full, ownerLinks: []}), pages(full));
  assert.notEqual(pages({...full, publicNotes: []}), pages(full));
});

test("an event edit that changes a page always rebuilds it", () => {
  const {data: organizer} = parity.organizer;
  for (const {id, data} of parity.catchEvents) {
    if (!catchEventContribution(id, data, now)) continue;
    assert.deepEqual(missedFields(data, (event) => pages(organizer,
      {catchEvents: [{id, data: event}]}),
    (event) => catchEventContribution(id, event, now)), [], id);
  }
  for (const {id, data} of parity.externalEvents) {
    if (!externalEventContribution(id, data)) continue;
    assert.deepEqual(missedFields(data, (event) => pages(organizer,
      {externalEvents: [{id, data: event}]}),
    (event) => externalEventContribution(id, event)), [], id);
  }
});
