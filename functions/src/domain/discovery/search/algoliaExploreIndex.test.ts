import {seededRecord} from
  "../../../platform/testing/storedRecord";
import {Timestamp} from "firebase-admin/firestore";
import assert from "node:assert/strict";
import test from "node:test";
import {
  buildOrganizerSearchRecord,
  buildEventSearchRecord,
  organizerSearchIndexSettings,
  eventSearchIndexSettings,
  syncAlgoliaEventIndexHandler,
  syncOrDropAlgolia,
  isTransientSearchSyncError,
  AlgoliaRequestError,
  ALGOLIA_RETRY_WINDOW_MS,
} from "./algoliaExploreIndex.js";
import type {
  OrganizerDocument,
  EventDocument,
} from "../../../platform/generated/firestoreAdminTypes.js";
import {publishedEventSetup} from "../../events/testing/eventSetupFixture";

/**
 * Builds a minimal Firestore timestamp double for pure record tests.
 * @param {string} iso ISO-8601 timestamp.
 * @return {FirebaseFirestore.Timestamp} Timestamp-like test value.
 */
function timestamp(iso: string) {
  return Timestamp.fromMillis(Date.parse(iso));
}

/**
 * Builds a complete club document for search indexing tests.
 * @param {Partial<OrganizerDocument>} overrides Field overrides.
 * @return {OrganizerDocument} Club document.
 */
function organizer(overrides: Partial<OrganizerDocument> =
{}): OrganizerDocument {
  return {
    name: "Saket Social Runners",
    description: "Run and coffee",
    location: "in-mp-indore",
    locationCityId: "in-mp-indore",
    locationMarketId: "in-mp-indore",
    cityName: "Indore",
    regionName: "Madhya Pradesh",
    countryCode: "IN",
    countryName: "India",
    area: "Saket",
    hostUserId: "host-1",
    hostName: "Suvrat",
    hostAvatarUrl: null,
    ownerUserId: "host-1",
    hostUserIds: ["host-1"],
    hostProfiles: [],
    createdAt: timestamp("2026-05-01T00:00:00.000Z"),
    imageUrl: null,
    profileImageUrl: null,
    tags: ["running"],
    memberCount: 12,
    rating: 4.8,
    reviewCount: 5,
    nextEventAt: timestamp("2026-05-30T01:30:00.000Z"),
    nextEventLabel: "Saket Square",
    instagramHandle: null,
    phoneNumber: null,
    email: null,
    status: "active" as const,
    archived: false,
    archivedAt: null,
    archiveReason: null,
    organizerType: "club",
    organizerPhotos: [],
    followerCount: 12,
    ...overrides,
  };
}

/**
 * Builds a complete event document for search indexing tests.
 * @param {Partial<EventDocument>} overrides Field overrides.
 * @return {EventDocument} Event document.
 */
function event(overrides: Partial<EventDocument> = {}): EventDocument {
  return {
    ...publishedEventSetup(),
    organizerId: "club-1",
    startTime: timestamp("2026-05-30T01:30:00.000Z"),
    endTime: timestamp("2026-05-30T02:30:00.000Z"),
    meetingPoint: "Saket Square",
    meetingLocation: {
      name: "Saket Square",
      address: null,
      placeId: null,
      latitude: 22.7196,
      longitude: 75.8577,
      notes: null,
    },
    startingPointLat: 22.7196,
    startingPointLng: 75.8577,
    locationDetails: null,
    distanceKm: 5,
    eventFormat: {
      version: 1,
      activityKind: "running" as const,
      interactionModel: "pacePods" as const,
    },
    pace: "easy" as const,
    capacityLimit: 20,
    description: "Easy community run",
    priceInPaise: 0,
    currency: "INR",
    bookedCount: 0,
    checkedInCount: 0,
    waitlistedCount: 0,
    genderCounts: {},
    cohortCounts: {},
    waitlistedCohortCounts: {},
    cancelledAt: null,
    cancellationReason: null,
    constraints: {minAge: 18, maxAge: 99, maxMen: null, maxWomen: null},
    status: "active" as const,
    discoveryCityName: "indore",
    discoveryMarketId: "in-mp-indore",
    discoveryActivityKind: "running" as const,
    discoveryGeoCell: "283:948",
    discoveryHasOpenSpots: true,
    discoveryAvailability: "open" as const,
    discoveryOpenCohorts: [],
    discoveryWaitlistCohorts: [],
    discoveryInviteRequired: false,
    discoveryMembershipRequired: false,
    discoveryManualApprovalRequired: false,
    discoveryMinAge: 18,
    discoveryMaxAge: 99,
    ...overrides,
  };
}

test("buildOrganizerSearchRecord normalizes city facets", () => {
  const record = buildOrganizerSearchRecord("club-1", organizer());

  assert.equal(record?.objectID, "club-1");
  assert.equal(record?.location, "Indore");
  assert.equal(record?.locationMarketId, "in-mp-indore");
  assert.equal(record?.nextEventAtEpoch, 1780104600);
  assert.equal(record?.memberCount, 12);
});

test("buildOrganizerSearchRecord omits archived clubs", () => {
  assert.equal(
    buildOrganizerSearchRecord("club-1", organizer({archived: true})),
    null
  );
});

test("buildEventSearchRecord uses the organizer city and event time", () => {
  const record = buildEventSearchRecord("event-1", event(), organizer());

  assert.equal(record?.objectID, "event-1");
  assert.equal(record?.organizerName, "Saket Social Runners");
  assert.equal(record?.discoveryCityName, "indore");
  assert.equal(record?.discoveryMarketId, "in-mp-indore");
  assert.equal(record?.startTimeEpoch, 1780104600);
});

test("search records carry the resolved women-led label", () => {
  const declared = (value: boolean | null, lockedByAdmin = false) => ({
    value, lockedByAdmin, setByUid: "host-1",
    setByRole: lockedByAdmin ? "admin" as const : "owner" as const,
    setAt: timestamp("2026-05-01T00:00:00.000Z"),
  });
  const womenLedOrganizer = organizer({womenLed: {...declared(true),
    value: true}});
  assert.equal(buildOrganizerSearchRecord("club-1", organizer())?.womenLed,
    false);
  assert.equal(buildOrganizerSearchRecord("club-1",
    womenLedOrganizer)?.womenLed, true);
  // Events inherit the organizer default unless they override it.
  assert.equal(buildEventSearchRecord("event-1", event(),
    womenLedOrganizer)?.womenLed, true);
  assert.equal(buildEventSearchRecord("event-1",
    event({womenLed: declared(false)}), womenLedOrganizer)?.womenLed, false);
  assert.equal(buildEventSearchRecord("event-1",
    event({womenLed: declared(null)}), womenLedOrganizer)?.womenLed, true);
  assert.equal(buildEventSearchRecord("event-1",
    event({womenLed: declared(true)}), organizer())?.womenLed, true);
  // An admin lock on either side clears the label.
  assert.equal(buildEventSearchRecord("event-1",
    event({womenLed: declared(false, true)}), womenLedOrganizer)?.womenLed,
  false);
  assert.equal(buildEventSearchRecord("event-1",
    event({womenLed: declared(true)}), organizer({womenLed: {
      ...declared(false, true), value: false}}))?.womenLed, false);
});

test("buildEventSearchRecord omits cancelled events", () => {
  assert.equal(
    buildEventSearchRecord(
      "event-1", event({status: "cancelled"}), organizer()
    ),
    null
  );
});

test("buildEventSearchRecord omits link-only events", () => {
  assert.equal(buildEventSearchRecord("event-1", event({listing: "link"}),
    organizer()), null);
  assert.notEqual(buildEventSearchRecord("event-1",
    event({listing: "listed"}), organizer()), null);
});

test("private and malformed setup events never enter a visible organizer index",
  () => {
    for (const state of [{publicationState: "private"},
      {publicationState: null}, {publicationState: undefined}]) {
      assert.equal(buildEventSearchRecord("private-event", {
        ...event(), ...state,
      } as EventDocument, organizer()), null);
    }
    assert.ok(buildEventSearchRecord("published-event", {
      ...event(), ...{publicationState: "published" as const, setupRevision: 2},
    }, organizer()));
  });

test("index settings expose required filters", () => {
  assert.deepEqual(organizerSearchIndexSettings().attributesForFaceting, [
    "filterOnly(locationMarketId)",
    "filterOnly(status)",
    "filterOnly(archived)",
    "filterOnly(womenLed)",
  ]);
  assert.deepEqual(eventSearchIndexSettings().attributesForFaceting, [
    "filterOnly(discoveryMarketId)",
    "filterOnly(status)",
    "filterOnly(organizerId)",
    "filterOnly(womenLed)",
  ]);
});

test("late published trigger cannot reindex the current private event",
  async () => {
    const current: EventDocument = {
      ...event(), publicationState: "private", setupRevision: 2};
    const methods: string[] = [];
    const deps = searchDeps(() => current, async (init) => {
      methods.push(init.method!);
    });
    await syncAlgoliaEventIndexHandler("event-1", event(), deps);
    assert.deepEqual(methods, ["DELETE"]);
  });

test("publication change during index write deletes the stale projection",
  async () => {
    let current: EventDocument = {
      ...event(), publicationState: "published", setupRevision: 1};
    const methods: string[] = [];
    const deps = searchDeps(() => current, async (init) => {
      methods.push(init.method!);
      if (init.method === "PUT") {
        current = {...current, publicationState: "private", setupRevision: 2};
      }
    });
    await syncAlgoliaEventIndexHandler("event-1", event(), deps);
    assert.deepEqual(methods, ["PUT", "DELETE"]);
  });

test("a rejected Algolia request is dropped instead of retried", async () => {
  const deps = searchDeps(() => event(), async () => {
    throw new AlgoliaRequestError(400, "Record is too big");
  });
  const fresh = new Date().toISOString();
  await syncOrDropAlgolia("syncAlgoliaEventIndex", "event-1", fresh,
    () => syncAlgoliaEventIndexHandler("event-1", event(), deps));
});

test("an unreachable Algolia retries only inside the retry window",
  async () => {
    const unreachable = () => Promise.reject(new TypeError("fetch failed"));
    const written = Date.parse("2026-11-16T14:00:00Z");
    await assert.rejects(syncOrDropAlgolia("t", "e", new Date(written)
      .toISOString(), unreachable, () => written + 60_000), /fetch failed/u);
    await syncOrDropAlgolia("t", "e", new Date(written).toISOString(),
      unreachable, () => written + ALGOLIA_RETRY_WINDOW_MS + 1);
  });

test("a malformed event is permanent and a missing event time is fresh",
  async () => {
    await syncOrDropAlgolia("t", "e", undefined, () =>
      Promise.reject(new TypeError("Cannot read properties of undefined")));
    await assert.rejects(syncOrDropAlgolia("t", "e", undefined, () =>
      Promise.reject(new AlgoliaRequestError(503, "")), () => 0));
  });

test("only failures that can pass on their own are transient", () => {
  for (const status of [408, 429, 500, 503]) {
    assert.equal(isTransientSearchSyncError(
      new AlgoliaRequestError(status, "")), true, String(status));
  }
  for (const status of [400, 401, 403, 404, 413]) {
    assert.equal(isTransientSearchSyncError(
      new AlgoliaRequestError(status, "")), false, String(status));
  }
  assert.equal(isTransientSearchSyncError(
    Object.assign(new Error("x"), {code: 14})), true);
  assert.equal(isTransientSearchSyncError(
    Object.assign(new Error("x"), {code: 7})), false);
  assert.equal(isTransientSearchSyncError(new Error("boom")), false);
});

function searchDeps(currentEvent: () => EventDocument,
  onFetch: (init: RequestInit) => Promise<void>) {
  return {
    firestore: () => ({collection: (path: string) => ({
      doc: () => ({get: async () => ({exists: true,
        data: () => seededRecord(`${path}/one`, {...path === "events" ?
          currentEvent() : organizer()})})}),
    })}) as unknown as FirebaseFirestore.Firestore,
    writeApiKey: () => "test-key",
    fetchImpl: (async (_url: unknown, init: RequestInit) => {
      await onFetch(init);
      return {ok: true} as Response;
    }) as typeof fetch,
  };
}
