import {setup as offerFixture} from
  "../../forms/offerPayments/offerPaymentTestFixture";
import {approvedApplicationFixture, responseId} from
  "../../forms/organizerFormAdmission/admissionTestFixture";
import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {eventParticipationId} from "../../../platform/access/relationshipDocuments";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import type {EventDocument, EventGuestEntryDocument,
  GuestEventStatusDocument} from "../../../platform/generated/firestoreAdminTypes";
import {initialPolicyFromTerms} from "../../events/eventPolicy";
import {publicFixture, publicCapturedFixture, uid, now, eventId} from
  "../../bookings/publicRegistration/testFixture";
import {eventGuestEntry, refreshEventGuestEntry} from "./eventGuestEntry";
import {guestEventStatus, guestEventStatusId, refreshGuestEventStatus} from
  "./guestEventStatus";
import {
  eventTermsChanged,
  guestEventStatusPairs,
  refreshGuestEventStatusesForEvent,
  refreshLinkedGuestStatusesForEvent,
  rosterLinksOpened,
} from "./triggers";
import {readParticipantContext} from
  "../../live/eventSuccess/operations/participantContext";
import {seededRecord} from
  "../../../platform/testing/storedRecord";

const validateEventGuestEntryDocument =
  contractValidator<EventGuestEntryDocument>("EventGuestEntryDocument");
const validateGuestEventStatusDocument =
  contractValidator<GuestEventStatusDocument>("GuestEventStatusDocument");
const validateEventAttendeeDocument =
  contractValidator("EventAttendeeDocument");

type Store = Awaited<ReturnType<typeof publicFixture>>["store"];

async function readEntry(store: Store, at = now) {
  const db = store.db();
  const entry = await db.runTransaction((tx) =>
    eventGuestEntry(db, tx, eventId, at));
  if (entry) {
    assert.ok(validateEventGuestEntryDocument(entry),
      JSON.stringify(validateEventGuestEntryDocument.errors));
  }
  return entry;
}

/**
 * The test store answers queries only inside a transaction; the per-event
 * refreshes page with plain query reads, so serve those through one. Every
 * page here is a single short page, so ordering and cursors never matter.
 */
function pagingDb(store: Store): FirebaseFirestore.Firestore {
  type Query = Record<string, unknown>;
  const read = (query: Query) => store.db().runTransaction(async (tx) => {
    const page = await tx.get(query as never) as unknown as
      {docs: Array<{id: string; data: () => Record<string, unknown>}>};
    return {...page, docs: page.docs.map((doc) => ({...doc,
      get: (field: string) => doc.data()?.[field]}))};
  });
  const paged = (query: Query): Query => ({...query,
    where: (...args: unknown[]) =>
      paged((query.where as (...a: unknown[]) => Query)(...args)),
    orderBy: (...args: unknown[]) =>
      paged((query.orderBy as (...a: unknown[]) => Query)(...args)),
    limit: (count: number) =>
      paged({...(query.limit as (n: number) => Query)(count),
        where: query.where, orderBy: query.orderBy, limit: query.limit}),
    get: () => read(query)});
  const db = store.db();
  return new Proxy(db, {get: (target, prop) => prop === "collection" ?
    (name: string) => {
      const collection = target.collection(name) as unknown as Query;
      return {...collection, where: (...args: unknown[]) =>
        paged((collection.where as (...a: unknown[]) => Query)(...args))};
    } : Reflect.get(target, prop, target)});
}

async function readStatus(store: Store, auth: Parameters<
  typeof guestEventStatus>[0]["loadCurrentAuthUser"], who = uid, at = now) {
  const db = store.db();
  const row = await db.runTransaction((tx) => guestEventStatus({db, tx,
    eventId, uid: who, nowMillis: at, loadCurrentAuthUser: auth}));
  if (row) {
    assert.ok(validateGuestEventStatusDocument(row),
      JSON.stringify(validateGuestEventStatusDocument.errors));
  }
  return row;
}

test("a published paid event gives anyone a paid booking step", async () => {
  const h = await publicFixture();
  const entry = await readEntry(h.store);
  assert.deepEqual(entry?.registration, {guest: "bookPaid",
    member: "bookPaid"});
  assert.equal(entry?.open, true);
  assert.equal(entry?.publicFormId, null);
  assert.equal(entry?.startAtMillis,
    (h.event.startTime as Timestamp).toMillis());
});

test("the entry judges policy as if before the start and keeps the start",
  async () => {
    const h = await publicFixture();
    const start = (h.event.startTime as Timestamp).toMillis();
    const late = await readEntry(h.store, start + 1);
    assert.equal(late?.registration.guest, "bookPaid");
    assert.equal(late?.startAtMillis, start);
  });

test("free registration, membership-only events and closed events",
  async () => {
    const h = await publicFixture();
    h.event.publicRegistrationMode = "free";
    h.event.priceInPaise = 0;
    h.event.eventPolicy = initialPolicyFromTerms(
      {...h.event, eventPolicy: undefined} as unknown as EventDocument);
    assert.equal((await readEntry(h.store))?.registration.guest,
      "registerFree");
    const policy = h.event.eventPolicy as
      {admission: {membershipRequired?: boolean}};
    policy.admission.membershipRequired = true;
    assert.deepEqual((await readEntry(h.store))?.registration,
      {guest: "unsupported", member: "registerFree"});
    h.event.status = "cancelled";
    assert.equal((await readEntry(h.store))?.open, false);
    Object.assign(h.event, {publicRegistrationEnabled: false,
      publicRegistrationMode: "closed"});
    assert.equal((await readEntry(h.store))?.registration.member,
      "unsupported");
  });

test("an unchanged entry is not rewritten; an unpublished event has none",
  async () => {
    const h = await publicFixture();
    const db = h.store.db();
    assert.equal(await refreshEventGuestEntry(db, eventId, now), "written");
    assert.equal(await refreshEventGuestEntry(db, eventId, now + 5),
      "unchanged");
    Object.assign(h.event, {publicationState: "private",
      publicRegistrationEnabled: false, publicRegistrationMode: "closed"});
    assert.equal(await readEntry(h.store), null);
  });

test("a guest with no record of their own has no row", async () => {
  const h = await publicFixture();
  assert.equal(await readStatus(h.store, h.auth), null);
  assert.equal(await refreshGuestEventStatus(h.store.db(), eventId, uid,
    now), "removed");
});

test("a Catch booking registers the guest and shows the runtime",
  async () => {
    const h = await publicFixture();
    h.event.runtimeAccess = {enabled: true, publicRuntimeId: "runtime1-public-page-01",
      walkInPolicy: "deny", termsVersion: "v1"};
    h.store.put(`eventBookings/${eventParticipationId(eventId, uid)}`, seededRecord(`eventBookings/${eventParticipationId(eventId, uid)}`, {
      eventId, organizerId: h.event.organizerId, uid, status: "signedUp",
      createdAt: Timestamp.fromMillis(now - 2000),
      updatedAt: Timestamp.fromMillis(now - 1000),
      signedUpAt: Timestamp.fromMillis(now - 2000), waitlistedAt: null,
      attendedAt: null, cancelledAt: null, deletedAt: null,
      genderAtSignup: "man", paymentId: null, attendeeId: "row_native"}));
    const row = await readStatus(h.store, h.auth);
    assert.equal(row?.booking, "registered");
    assert.equal(row?.runtimeId, "runtime1-public-page-01");
    assert.equal(row?.paymentRecoverable, false);
  });

function putBooking(h: Awaited<ReturnType<typeof publicFixture>>,
  status: string) {
  h.store.put(`eventBookings/${eventParticipationId(eventId, uid)}`, seededRecord(`eventBookings/${eventParticipationId(eventId, uid)}`, {
    eventId, organizerId: h.event.organizerId, uid, status,
    createdAt: Timestamp.fromMillis(now - 2000),
    updatedAt: Timestamp.fromMillis(now - 1000),
    signedUpAt: Timestamp.fromMillis(now - 2000), waitlistedAt: null,
    attendedAt: null, cancelledAt: null, deletedAt: null,
    genderAtSignup: "man", paymentId: null, attendeeId: "row_native"}));
}

test("a booking row carries its status and the event's list card",
  async () => {
    const h = await publicFixture();
    putBooking(h, "signedUp");
    const row = await readStatus(h.store, h.auth);
    assert.equal(row?.participationStatus, "signedUp");
    assert.equal(row?.eventCard?.eventId, eventId);
    assert.equal(row?.eventCard?.startTimeMillis,
      (h.event.startTime as Timestamp).toMillis());
  });

test("waitlisted and cancelled Catch bookings keep a row for their lists",
  async () => {
    const h = await publicFixture();
    for (const status of ["waitlisted", "cancelled"]) {
      putBooking(h, status);
      const row = await readStatus(h.store, h.auth);
      assert.equal(row?.participationStatus, status);
      assert.equal(row?.booking, "none");
    }
    putBooking(h, "deleted");
    assert.equal(await readStatus(h.store, h.auth), null);
  });

test("the roster link is the participant context: one linked row, or " +
  "ambiguous, never a guess", async () => {
  const h = await publicFixture();
  const attendee = (id: string, linkedUid: string) => h.store.put(
    `eventAttendees/${id}`, seededRecord(`eventAttendees/${id}`, {eventId, organizerId: h.event.organizerId,
      linkedUid, status: "cancelled", source: "hostImport",
      displayName: "Guest", phoneE164: "+919800000001"}));
  const callable = async (who = uid) => (await readParticipantContext(
    h.store.db(), who, eventId, () => now)).resolution;
  assert.equal(await readStatus(h.store, h.auth), null);
  assert.deepEqual(await callable(), {kind: "unlinked"});
  attendee("row_own", uid);
  attendee("row_other", "someone-else");
  const linked = await readStatus(h.store, h.auth);
  assert.deepEqual(linked?.rosterLink, {kind: "linked",
    attendeeId: "row_own"});
  // The callable resolves the same row; its source hash needs the stored
  // documents' update times, which this test store does not keep.
  assert.equal(JSON.stringify(linked).includes("row_other"), false);
  assert.equal(JSON.stringify(linked).includes("+9198"), false);
  attendee("row_twice", uid);
  assert.deepEqual((await readStatus(h.store, h.auth))?.rosterLink,
    {kind: "ambiguous"});
  assert.deepEqual(await callable(), {kind: "ambiguous"});
});

test("going live gives a guest whose only record is a linked roster row " +
  "their row and roster link", async () => {
  const h = await publicFixture();
  const db = h.store.db();
  // Not live yet: the event has no record.
  const event = {...h.event};
  h.store.rows.delete(`events/${eventId}`);
  const at = Timestamp.fromMillis(now - 1000);
  const rosterRow = (linkedUid: string | null, status: string,
    name: string) => {
    const row = {eventId, organizerId: h.event.organizerId,
      displayName: name, searchName: name.toLowerCase(), source: "hostImport",
      status, linkedUid, phoneE164: linkedUid ? "+919800000001" : null,
      email: null, externalReference: null, arrivalGroup: null,
      ticketType: null, importId: null, sourceRowId: null, createdAt: at,
      updatedAt: at, registeredAt: null, waitlistedAt: null,
      checkedInAt: null, cancelledAt: status === "cancelled" ? at : null,
      checkedInBy: null, linkedAt: linkedUid ? at : null};
    assert.ok(validateEventAttendeeDocument(row),
      JSON.stringify(validateEventAttendeeDocument.errors));
    return row;
  };
  h.store.put("eventAttendees/row_own", seededRecord("eventAttendees/row_own", rosterRow(uid, "cancelled", "Guest")));
  h.store.put("eventAttendees/row_unlinked",
    seededRecord("eventAttendees/row_unlinked", rosterRow(null, "registered", "Walk-in")));
  // Before that the cancelled row is no record of the guest's own.
  assert.equal(await readStatus(h.store, h.auth), null);
  assert.equal(await refreshGuestEventStatus(db, eventId, uid, now),
    "removed");
  // Going live: the existing rows alone would miss this guest.
  h.store.put(`events/${eventId}`, event);
  assert.equal(rosterLinksOpened(undefined, event), true);
  const paging = pagingDb(h.store);
  const refreshed = new Set<string>();
  assert.equal(await refreshGuestEventStatusesForEvent(paging, eventId,
    refreshed), 0);
  assert.equal(await refreshLinkedGuestStatusesForEvent(paging, eventId,
    refreshed), 1);
  const row = h.store.get(`guestEventStatuses/${guestEventStatusId(eventId,
    uid)}`) as GuestEventStatusDocument | undefined;
  assert.deepEqual(row?.rosterLink, {kind: "linked", attendeeId: "row_own"});
  assert.equal(JSON.stringify(row).includes("+9198"), false);
  // A guest already rebuilt from their existing row is not rebuilt twice.
  assert.equal(await refreshLinkedGuestStatusesForEvent(paging, eventId,
    new Set([uid])), 0);
  // Once the row exists, the existing-row pass rebuilds it and the roster
  // pass skips that guest.
  const again = new Set<string>();
  assert.equal(await refreshGuestEventStatusesForEvent(paging, eventId,
    again), 1);
  assert.equal(await refreshLinkedGuestStatusesForEvent(paging, eventId,
    again), 0);
  // Only entering a state that carries links reaches the roster rows.
  assert.equal(rosterLinksOpened(h.event, {...h.event, status: "cancelled"}),
    false);
  assert.equal(rosterLinksOpened(h.event, {...h.event, status: "completed"}),
    false);
  assert.equal(rosterLinksOpened(undefined, h.event), true);
});

test("a captured website payment admits; another account sees nothing",
  async () => {
    const h = await publicCapturedFixture();
    await h.finalize();
    const row = await readStatus(h.store, h.auth, uid, now + 30);
    assert.equal(row?.booking, "registered");
    assert.equal(row?.publicPaymentId, h.paymentId);
    const other = await readStatus(h.store, async () => ({uid: "other",
      phoneNumber: "+919000000099"}), "other", now + 30);
    assert.equal(other, null);
  });

test("an open website payment is recoverable until it is closed",
  async () => {
    const h = await publicFixture();
    const result = await h.reserve();
    assert.ok("payment" in result);
    const row = await readStatus(h.store, h.auth);
    assert.equal(row?.publicPaymentId, result.paymentId);
    assert.equal(row?.paymentRecoverable, true);
    assert.equal(row?.booking, "none");
  });

test("application review states reach the guest's row", async () => {
  const h = await publicFixture();
  const application = approvedApplicationFixture();
  for (const [path, value] of application.store.rows) {
    if (/^organizer(?:Application|Form)/u.test(path)) h.store.put(path, value);
  }
  const app =
    h.store.get(`organizerApplications/${application.applicationId}`)!;
  app.linkedUid = uid;
  h.store.get(`organizerFormResponses/${responseId}`)!.respondentUid = uid;
  for (const status of ["submitted", "inReview", "waitlisted", "approved",
    "declined"]) {
    app.reviewStatus = status;
    assert.equal((await readStatus(h.store, h.auth))?.applicationStatus,
      status);
  }
  h.store.get(`organizerFormResponses/${responseId}`)!.status = "withdrawn";
  assert.equal((await readStatus(h.store, h.auth))?.applicationStatus,
    "withdrawn");
});

test("repeated invitation links for one offer keep the latest grant",
  async () => {
    const h = await publicFixture();
    const offered = await offerFixture();
    for (const [path, value] of offered.store.rows) {
      if (/^organizer(Form|Contact|EventOffer)/u.test(path)) {
        h.store.put(path, value);
      }
    }
    const original = h.store.get("organizerEventOfferRecipients/" +
      offered.invitation.grantId)!;
    h.store.put("organizerEventOfferRecipients/" + "f".repeat(64),
      {...original, issuedAtMillis: now - 1});
    const row = await readStatus(h.store, h.auth, uid, now + 20);
    assert.equal(row?.offerGrantId, offered.invitation.grantId);
    assert.equal(row?.offerExpiresAtMillis, original.expiresAtMillis);
    assert.equal(row?.offerAmbiguous, false);
  });

test("rows refresh only for the guests a write can change", () => {
  assert.deepEqual(guestEventStatusPairs({eventId: "e", uid: "u",
    status: "signedUp"}, {eventId: "e", uid: "u", status: "signedUp",
    note: "x"}, "eventId", "uid", ["status"]), []);
  assert.deepEqual(guestEventStatusPairs(undefined, {eventId: "e",
    linkedUid: "u"}, "eventId", "linkedUid", ["status"]), [["e", "u"]]);
  assert.deepEqual(guestEventStatusPairs({targetId: "e", linkedUid: "a"},
    {targetId: "e", linkedUid: "b"}, "targetId", "linkedUid", null),
  [["e", "a"], ["e", "b"]]);
  assert.equal(eventTermsChanged({bookedCount: 1, name: "a"},
    {bookedCount: 2, name: "a"}), false);
  assert.equal(eventTermsChanged({bookedCount: 1, name: "a"},
    {bookedCount: 1, name: "b"}), true);
  // The organizer summary is trigger-owned and no guest list shows it.
  assert.equal(eventTermsChanged({name: "a"},
    {name: "a", organizerSummary: {name: "Club"}}), false);
  assert.equal(guestEventStatusId("e", "u"), "e_u");
});
