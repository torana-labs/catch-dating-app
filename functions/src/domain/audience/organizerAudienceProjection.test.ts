import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {EventAttendeeDocument, OrganizerContactDocument,
  OrganizerContactEventEdgeDocument, OrganizerContactOriginDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {manualOrganizerContactOrigin} from "../../platform/contact/organizerContactOrigins";
import {organizerContactTraits, organizerContactEventEdge,
  organizerIdentityClaimId, organizerIdentityHash} from
  "./organizerAudienceModel";
import {AudienceTestStore} from "./organizerAudienceTestStore";
import {fileEventAttendee, onlySavingsChanged,
  projectEventAttendeeToOrganizerAudience,
  rebuildOrganizerContact} from
  "./organizerAudienceProjection";
import {attendeeProjectionDeps, onEventAttendeeAudienceProjected} from
  "../../entries/organizers/wiring/audienceProjection";
import {seededRecord} from "../../platform/testing/storedRecord";

const at = Timestamp.fromMillis;
const now = at(100_000);
const secret = "x".repeat(32);
function contact(overrides: Partial<OrganizerContactDocument> = {}) {
  return {organizerId: "org-1", displayName: "Submitted name",
    searchName: "submitted name", linkedUid: null,
    phoneE164: "+919999999999", email: "submitted@example.test",
    identityState: "unlinked", identityConfidence: "proposed",
    primarySource: "hostManual", ambiguousCandidateContactIds: [],
    firstSeenAt: at(1000), lastSeenAt: at(1000), sourceCount: 1,
    whatsappStatus: "unknown", smsStatus: "unknown", revision: 1,
    mergedIntoContactId: null, createdAt: at(1000), updatedAt: at(1000),
    deletedAt: null, manualTagIds: [], ...overrides} satisfies
    OrganizerContactDocument;
}
function attendee(overrides: Partial<EventAttendeeDocument> = {}) {
  return {eventId: "event-1", organizerId: "org-1",
    displayName: "Event name", searchName: "event name", source: "catchBooking",
    status: "registered", linkedUid: "uid-1", phoneE164: null, email: null,
    externalReference: null, arrivalGroup: null, ticketType: null,
    importId: null, sourceRowId: null, createdAt: at(2000), updatedAt: at(2000),
    registeredAt: at(2000), waitlistedAt: null, checkedInAt: null,
    cancelledAt: null, checkedInBy: null, linkedAt: at(2000),
    ...overrides} satisfies EventAttendeeDocument;
}
function edge(overrides: Partial<OrganizerContactEventEdgeDocument> = {}) {
  return {...organizerContactEventEdge({attendeeId: "attendee-1",
    attendee: attendee(), contactId: "person", eventStartAt: at(10_000),
    eventEndAt: at(20_000), eventDisplayName: "Event", eventOriginMode: null,
    eventProvider: null, now}), ...overrides};
}
function harness(source: OrganizerContactOriginDocument["sourceEntityKind"] |
  null = "manualEntry") {
  const person = contact();
  const traits = organizerContactTraits({contactId: "person", contact: person,
    edges: [], now});
  const store = new AudienceTestStore({"organizerContacts/person": person,
    "organizerContactTraits/person": {...traits!},
    "organizerAudienceSummaries/org-1": {organizerId: "org-1", contactCount: 1,
      pastAttendeeCount: 0, repeatAttendeeCount: 0, linkedAccountCount: 0,
      importedContactCount: 0, advocateCount: 0, highImpactAdvocateCount: 0,
      whatsappOptInCount: 0, smsOptInCount: 0, sourceCoverage: "exact"}});
  if (source !== null) {
    store.docs["organizerContactOrigins/origin"] = seededRecord("organizerContactOrigins/origin", {
      ...manualOrganizerContactOrigin({organizerId: "org-1",
        contactId: "person",
        actorUid: "host-1", now: at(1000)}), sourceEntityKind: source,
      sourceKind: source === "manualEntry" ? "hostManual" : "hostForm"});
  }
  return {store, deps: {firestore: () => store.asFirestore(),
    timestamp: () => now, identitySecret: () => secret}};
}

test("standalone sources survive zero-event rebuilds and retries", async () => {
  for (const kind of ["manualEntry", "hostFormResponse",
    "hostApplicationResponse"] as const) {
    const {store, deps} = harness(kind);
    const origin = {...store.docs["organizerContactOrigins/origin"]};
    await rebuildOrganizerContact("person", `rebuild-${kind}`, deps);
    const after = {...store.docs["organizerContacts/person"]};
    await rebuildOrganizerContact("person", `rebuild-${kind}`, deps);
    assert.deepEqual(store.docs["organizerContacts/person"], after);
    assert.equal(after.deletedAt, null);
    assert.equal(after.phoneE164, "+919999999999");
    assert.equal(after.email, "submitted@example.test");
    assert.equal(store.docs["organizerContactTraits/person"]
      .expectedEventCount, 0);
    assert.equal(store.docs["organizerAudienceSummaries/org-1"]
      .contactCount, 1);
    assert.deepEqual(store.docs["organizerContactOrigins/origin"], origin);
  }
});

test("linking and removing event history retains submitted fields and source",
  async () => {
    const {store, deps} = harness("hostFormResponse");
    store.docs["organizerContacts/person"].primarySource = "hostForm";
    store.docs["organizerContactEventEdges/attendee-1"] = seededRecord("organizerContactEventEdges/attendee-1", edge({
      phoneE164: "+918888888888", email: "event@example.test"}));
    await rebuildOrganizerContact("person", "linked", deps);
    const person = store.docs["organizerContacts/person"];
    assert.equal(person.linkedUid, "uid-1");
    assert.equal(person.displayName, "Submitted name");
    assert.equal(person.phoneE164, "+919999999999");
    assert.equal(person.email, "submitted@example.test");
    assert.equal(person.primarySource, "hostForm");
    assert.equal(store.docs["organizerContactTraits/person"]
      .expectedEventCount, 1);
    delete store.docs["organizerContactEventEdges/attendee-1"];
    await rebuildOrganizerContact("person", "removed", deps);
    assert.equal(store.docs["organizerContacts/person"].deletedAt,
      null);
    assert.equal(store.docs["organizerContactTraits/person"]
      .expectedEventCount, 0);
    assert.equal(store.docs["organizerAudienceSummaries/org-1"]
      .contactCount, 1);
  });

test("event fields resolve separately without giving UID endpoint precedence",
  async () => {
    const {store, deps} = harness(null);
    store.docs["organizerContacts/person"].primarySource = "hostImport";
    store.docs["organizerContactEventEdges/older"] = seededRecord("organizerContactEventEdges/older", edge({attendeeId: "older",
      linkedUid: "uid-1", email: "older@example.test",
      sourceUpdatedAt: at(1000)}));
    store.docs["organizerContactEventEdges/recent"] = seededRecord("organizerContactEventEdges/recent", edge({
      attendeeId: "recent",
      linkedUid: null, source: "hostImport", phoneE164: "+917777777777",
      sourceUpdatedAt: at(2000)}));
    await rebuildOrganizerContact("person", "fields", deps);
    assert.equal(store.docs["organizerContacts/person"].linkedUid, "uid-1");
    assert.equal(store.docs["organizerContacts/person"].phoneE164,
      "+917777777777");
    assert.equal(store.docs["organizerContacts/person"].email,
      "older@example.test");
  });

test("rebuild rereads manager edits inside its write transaction", async () => {
  const {store, deps} = harness();
  const run = store.runTransaction.bind(store);
  store.runTransaction = async (body) => {
    Object.assign(store.docs["organizerContacts/person"], {
      phoneE164: "+916666666666", displayNameOverride: "Updated by host",
      manualTagIds: ["a".repeat(32)], revision: 10});
    return run(body);
  };
  await rebuildOrganizerContact("person", "edit-during-rebuild", deps);
  const person = store.docs["organizerContacts/person"];
  assert.equal(person.phoneE164, "+916666666666");
  assert.equal(person.displayNameOverride, "Updated by host");
  assert.deepEqual(person.manualTagIds, ["a".repeat(32)]);
  assert.ok(Number(person.revision) > 10);
});

test("hidden and merged contacts stay outside rebuild authority", async () => {
  for (const patch of [{hiddenAt: now}, {identityState: "merged"}]) {
    const {store, deps} = harness();
    Object.assign(store.docs["organizerContacts/person"], patch);
    const before = {...store.docs["organizerContacts/person"]};
    await rebuildOrganizerContact("person", "inactive", deps);
    assert.deepEqual(store.docs["organizerContacts/person"], before);
    assert.equal(Object.keys(store.docs).some((key) =>
      key.startsWith("commandReceipts/")), false);
  }
});

test("full attendee projection never replays a standalone contact snapshot",
  async () => {
    const {store, deps} = harness();
    const claimId = organizerIdentityClaimId(organizerIdentityHash(secret,
      "org-1", "uid", "uid-1"));
    store.docs[`organizerContactIdentityClaims/${claimId}`] = seededRecord(`organizerContactIdentityClaims/${claimId}`, {
      verifiedContactId: "person", originVerifiedContactId: "person",
      createdAt: at(1000), revision: 1});
    const source = attendee({phoneE164: "+918888888888",
      email: "event@example.test"});
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      source, "new-event", {...attendeeProjectionDeps, ...deps});
    const person = store.docs["organizerContacts/person"];
    assert.equal(person.phoneE164, "+919999999999");
    assert.equal(person.email, "submitted@example.test");
    assert.equal(person.primarySource, "hostManual");
    assert.equal(person.linkedUid, "uid-1");
  });

test("event-only contact loses its trait when its final event disappears",
  async () => {
    const {store, deps} = harness(null);
    await rebuildOrganizerContact("person", "event-removed", deps);
    assert.equal(store.docs["organizerContacts/person"].deletedAt, now);
    assert.equal(store.docs["organizerContactTraits/person"], undefined);
    assert.equal(store.docs["organizerAudienceSummaries/org-1"]
      .contactCount, 0);
  });

test("a delayed event cannot overwrite a newer edge inside the transaction",
  async () => {
    const {store, deps} = harness();
    store.docs["organizerContactEventEdges/attendee-1"] = seededRecord("organizerContactEventEdges/attendee-1", edge({
      linkedUid: null}));
    const run = store.runTransaction.bind(store);
    store.runTransaction = async (body) => {
      store.docs["organizerContactEventEdges/attendee-1"] = seededRecord("organizerContactEventEdges/attendee-1", edge({
        sourceUpdatedAt: at(3000), phoneE164: "+915555555555"}));
      return run(body);
    };
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      attendee({linkedUid: null}), "stale-event",
      {...attendeeProjectionDeps, ...deps});
    assert.equal(store.docs["organizerContactEventEdges/attendee-1"].phoneE164,
      "+915555555555");
    assert.equal(store.docs["organizerContacts/person"].revision, 1);
  });

test("deletion preserves a recreated attendee and removes only absent history",
  async () => {
    const {store, deps} = harness();
    const before = attendee();
    store.docs["organizerContactEventEdges/attendee-1"] = seededRecord("organizerContactEventEdges/attendee-1", edge());
    store.docs["eventAttendees/attendee-1"] = seededRecord("eventAttendees/attendee-1", attendee({updatedAt: at(3000)}));
    await projectEventAttendeeToOrganizerAudience("attendee-1", before,
      undefined, "old-delete", {...attendeeProjectionDeps, ...deps});
    assert.ok(store.docs["organizerContactEventEdges/attendee-1"]);
    delete store.docs["eventAttendees/attendee-1"];
    await projectEventAttendeeToOrganizerAudience("attendee-1", before,
      undefined, "delete", {...attendeeProjectionDeps, ...deps});
    assert.equal(store.docs["organizerContactEventEdges/attendee-1"],
      undefined);
    assert.equal(store.docs["organizerContacts/person"].deletedAt,
      null);
    assert.equal(store.docs["organizerContactTraits/person"]
      .expectedEventCount, 0);
  });

test("roster rows retry their audience projection after contention", () => {
  assert.equal(onEventAttendeeAudienceProjected.__endpoint.eventTrigger?.retry,
    true);
});

test("a redelivered projection after an aborted commit lands one edge",
  async () => {
    const {store, deps} = harness(null);
    const original = store.runTransaction.bind(store);
    let calls = 0;
    store.runTransaction = (async (body: never) => {
      calls += 1;
      if (calls === 1) {
        throw Object.assign(new Error("10 ABORTED: contention"), {code: 10});
      }
      return original(body);
    }) as typeof store.runTransaction;
    await assert.rejects(projectEventAttendeeToOrganizerAudience("attendee-1",
      undefined, attendee(), "delivery-1",
      {...attendeeProjectionDeps, ...deps}), /ABORTED/u);
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      attendee(), "delivery-1", {...attendeeProjectionDeps, ...deps});
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      attendee(), "delivery-1", {...attendeeProjectionDeps, ...deps});
    assert.equal(store.docs["organizerContactEventEdges/attendee-1"]
      ?.attendeeId, "attendee-1");
    assert.equal(Object.keys(store.docs).filter((path) =>
      path.startsWith("organizerContactEventEdges/")).length, 1);
  });


const summaryOf = (store: AudienceTestStore) =>
  store.docs["organizerAudienceSummaries/org-1"];

test("a redelivered booking counts its new contact once", async () => {
  const {store, deps} = harness(null);
  for (const delivery of ["delivery-1", "delivery-1", "delivery-2"]) {
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      attendee(), delivery, {...attendeeProjectionDeps, ...deps});
    assert.equal(summaryOf(store).contactCount, 2);
  }
});

test("bookings complete a new organizer's audience once all are filed",
  async () => {
    const {store, deps} = harness(null);
    for (const path of Object.keys(store.docs)) delete store.docs[path];
    const guests = ["attendee-1", "attendee-2", "attendee-3"].map((id) =>
      [id, attendee({linkedUid: `uid-${id}`})] as const);
    for (const [id, guest] of guests) {
      store.docs[`eventAttendees/${id}`] = seededRecord(`eventAttendees/${id}`, guest);
    }
    // Another organizer's guest is never waited for.
    store.docs["eventAttendees/other"] = seededRecord("eventAttendees/other", attendee({organizerId: "org-2"}));
    const file = (index: number) => fileEventAttendee(guests[index][0],
      undefined, guests[index][1], `delivery-${index}`,
      {...attendeeProjectionDeps, ...deps});
    await file(0);
    await file(1);
    assert.equal(summaryOf(store).sourceCoverage, "partial");
    await file(2);
    assert.equal(summaryOf(store).sourceCoverage, "exact");
    assert.equal(summaryOf(store).contactCount, 3);
  });

test("an audience stays partial while a guest's latest change is not filed",
  async () => {
    const {store, deps} = harness(null);
    for (const path of Object.keys(store.docs)) delete store.docs[path];
    const first = attendee();
    const second = attendee({linkedUid: "uid-2"});
    store.docs["eventAttendees/attendee-1"] = seededRecord("eventAttendees/attendee-1", first);
    const full = {...attendeeProjectionDeps, ...deps};
    await projectEventAttendeeToOrganizerAudience("attendee-1", undefined,
      first, "delivery-1", full);
    store.docs["eventAttendees/attendee-1"] = seededRecord("eventAttendees/attendee-1", attendee({updatedAt: at(3000)}));
    store.docs["eventAttendees/attendee-2"] = seededRecord("eventAttendees/attendee-2", second);
    await fileEventAttendee("attendee-2", undefined, second, "delivery-2",
      full);
    assert.equal(summaryOf(store).sourceCoverage, "partial");
    // Removing the changed guest leaves nothing to wait for.
    delete store.docs["eventAttendees/attendee-1"];
    await fileEventAttendee("attendee-1", attendee({updatedAt: at(3000)}),
      undefined, "delivery-3", full);
    assert.equal(summaryOf(store).sourceCoverage, "exact");
  });

test("a membership write that only moves savings totals skips the CRM", () => {
  const before = {uid: "u1", organizerId: "org-1", status: "active",
    currentPeriodEnd: at(500), savedInPaise: 0, memberPricedBookings: 0};
  assert.equal(onlySavingsChanged(before,
    {...before, savedInPaise: 5000, memberPricedBookings: 1}), true);
  assert.equal(onlySavingsChanged(before,
    {...before, status: "cancelled", savedInPaise: 5000}), false);
  assert.equal(onlySavingsChanged(undefined, before), false);
  assert.equal(onlySavingsChanged(before, undefined), false);
});
