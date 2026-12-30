import assert from "node:assert/strict";
import test from "node:test";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {INVITE_SITE_LINKS_ENABLED} from
  "./inviteLinkStore";
import {
  attendeeInviteLinkId,
  createAttendeeInviteLinkHandler,
  recordEventInviteLinkOpenHandler,
  resolveInviteAttributionToken,
  eventInviteToken,
  incrementInviteLinkCounterBestEffort,
  inviteLinkTokenHash,
  resolveEventInviteLandingHandler,
} from "./inviteLinks";
import {LinkTestDb} from "../../platform/links/linkTestDb";
import {eventAttendeeId} from "../../platform/contact/rosterIdentity";
import {seededRecords} from
  "../../platform/testing/storedRecord";

type FakeData = Record<string, unknown>;

class FakeTimestamp {
  constructor(readonly millis: number) {}
  toMillis() {
    return this.millis;
  }
}

class FakeSnapshot {
  constructor(
    readonly ref: FakeDocRef,
    private readonly value: FakeData | undefined
  ) {}
  get exists() {
    return this.value !== undefined;
  }
  data() {
    return this.value;
  }
}

class FakeDocRef {
  constructor(readonly firestore: FakeFirestore, readonly path: string) {}
  get id() {
    return this.path.split("/").at(-1)!;
  }
  async get() {
    return new FakeSnapshot(this, this.firestore.get(this.path));
  }
  async update(data: FakeData) {
    if (!this.firestore.get(this.path)) {
      throw Object.assign(new Error("No document to update"), {code: 5});
    }
    this.firestore.set(this.path, data, {merge: true});
  }
}

class FakeCollectionRef {
  constructor(readonly firestore: FakeFirestore, readonly path: string) {}
  doc(id: string) {
    return new FakeDocRef(this.firestore, `${this.path}/${id}`);
  }
}

class FakeTransaction {
  private readonly writes: Array<() => void> = [];
  constructor(private readonly firestore: FakeFirestore) {}
  async get(ref: FakeDocRef) {
    return ref.get();
  }
  set(ref: FakeDocRef, data: FakeData, options?: {merge?: boolean}) {
    this.writes.push(() => this.firestore.set(ref.path, data, options));
  }
  create(ref: FakeDocRef, data: FakeData) {
    this.writes.push(() => this.firestore.create(ref.path, data));
  }
  commit() {
    for (const write of this.writes) write();
  }
}

class FakeFirestore {
  beforeTransaction: (() => void) | undefined;
  constructor(private readonly docs: Record<string, FakeData | undefined>) {}
  collection(path: string) {
    return new FakeCollectionRef(this, path);
  }
  get(path: string) {
    return this.docs[path];
  }
  set(path: string, data: FakeData, options?: {merge?: boolean}) {
    this.docs[path] = options?.merge ?
      {...this.docs[path], ...data} : {...data};
  }
  create(path: string, data: FakeData) {
    if (this.docs[path]) throw new Error(`Document exists: ${path}`);
    this.docs[path] = {...data};
  }
  async runTransaction<T>(callback: (tx: FakeTransaction) => Promise<T>) {
    this.beforeTransaction?.();
    const tx = new FakeTransaction(this);
    const result = await callback(tx);
    tx.commit();
    return result;
  }
  paths(prefix: string) {
    return Object.keys(this.docs).filter((path) => path.startsWith(prefix));
  }
}

function request(inviteToken: string, sessionId = "session-12345678") {
  return {
    data: {inviteToken, sessionId},
    rawRequest: {},
  } as CallableRequest<unknown>;
}

function authenticatedRequest(
  data: Record<string, unknown>,
  phoneNumber = "+919876543210"
) {
  return {
    data,
    auth: {uid: "user-1", token: {phone_number: phoneNumber}},
    rawRequest: {},
  } as CallableRequest<unknown>;
}

test("attendee referral links are stable and event scoped", () => {
  const first = attendeeInviteLinkId("event-1", "user-1");
  assert.equal(first, attendeeInviteLinkId("event-1", "user-1"));
  assert.notEqual(first, attendeeInviteLinkId("event-2", "user-1"));
  assert.notEqual(first, attendeeInviteLinkId("event-1", "user-2"));
  assert.match(first, /^eal_[a-f0-9]{48}$/u);
});

test("versioned invite bearer tokens are random and hashable", () => {
  const first = eventInviteToken("invite-1");
  const second = eventInviteToken("invite-1");
  assert.notEqual(first, second);
  assert.match(first, /^v2_invite-1_[A-Za-z0-9_-]{43}$/u);
  assert.match(inviteLinkTokenHash(first), /^[a-f0-9]{64}$/u);
  assert.notEqual(inviteLinkTokenHash(first), inviteLinkTokenHash(second));
});

/** An attendee of an event whose booking is on another site. */
function attendeeWorld(): Record<string, FakeData> {
  const attendeeId = eventAttendeeId("event-1", "phone:+919876543210");
  return seededRecords({
    "events/event-1": {
      organizerId: "organizer-1",
      publicationState: "published",
      name: "Sunday Social",
      status: "active",
      startTime: new FakeTimestamp(Date.parse("2026-08-16T13:00:00.000Z")),
      endTime: new FakeTimestamp(Date.parse("2026-08-16T16:00:00.000Z")),
      meetingPoint: "The Courtyard",
      meetingLocation: {name: "The Courtyard"},
      eventFormat: {activityKind: "singlesMixer"},
      eventOrigin: {
        mode: "externalCompanion",
        provider: "luma",
        externalEventUrl: "https://lu.ma/courtyard",
      },
    },
    "eventBookings/event-1_user-1": {
      eventId: "event-1",
      organizerId: "organizer-1",
      uid: "user-1",
      status: "signedUp",
    },
    // A mutable profile value must not participate in identity resolution.
    "users/user-1": {phoneNumber: "+918888888888"},
    [`eventAttendees/${attendeeId}`]: {
      eventId: "event-1",
      organizerId: "organizer-1",
      linkedUid: "user-1",
    },
    [`organizerContactEventEdges/${attendeeId}`]: {
      organizerId: "organizer-1",
      contactId: "contact-1",
    },
  });
}

test("attendee links default to the external booking destination", async () => {
  const now = new FakeTimestamp(Date.parse("2026-08-12T12:00:00.000Z"));
  const firestore = new FakeFirestore(attendeeWorld());
  const deps = {
    firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined,
    timestamp: () => now as unknown as FirebaseFirestore.Timestamp,
    serverTimestamp: () => ({serverTimestamp: true}) as unknown as
      FirebaseFirestore.FieldValue,
    increment: (value: number) => ({increment: value}) as unknown as
      FirebaseFirestore.FieldValue,
  };

  const result = await createAttendeeInviteLinkHandler(
    authenticatedRequest({
      eventId: "event-1",
      label: "Attendee share",
      source: "runtime_web",
      linkKind: "attendeeReferrer",
    }),
    deps
  );

  assert.equal(result.eventId, "event-1");
  assert.equal(result.label, "Attendee share");
  assert.equal(result.source, "runtime_web");
  assert.match(result.inviteToken, /^v2_/u);
  const stored = firestore.get(`eventInviteLinks/${result.inviteLinkId}`);
  assert.ok(stored, firestore.paths("").join("\n"));
  // Managers can read the row, so whose link it is stays off it.
  assert.doesNotMatch(JSON.stringify(stored), /user-1|contact-1/u);
  assert.equal(stored?.hostUid, "organizer-1");
  assert.equal(stored?.issuanceChannel, "runtimeWeb");
  assert.equal(stored?.destinationKind, "externalBooking");
  const secret = firestore.get(`eventInviteLinkSecrets/${result.inviteLinkId}`);
  assert.equal(secret?.ownerUid, "user-1");
  assert.equal(secret?.ownerContactId, "contact-1");
  assert.equal(secret?.siteLink, undefined, "site links are off");
  assert.equal(INVITE_SITE_LINKS_ENABLED, false);
  // Asking again finds the same link through the server-only record.
  const again = await createAttendeeInviteLinkHandler(authenticatedRequest({
    eventId: "event-1", label: "Attendee share",
    linkKind: "attendeeReferrer"}), deps);
  assert.equal(again.inviteToken, result.inviteToken);
});

test("an open of a personal link counts where managers can't read it",
  async () => {
    for (const [linkKind, counted, untouched] of [
      ["directRecipient", "eventInviteLinkSecrets", "eventInviteLinks"],
      ["attendeeReferrer", "eventInviteLinks", "eventInviteLinkSecrets"],
      ["hostChannel", "eventInviteLinks", "eventInviteLinkSecrets"],
    ]) {
      const token = eventInviteToken("invite-1");
      const now = new FakeTimestamp(Date.parse("2026-08-12T12:00:00.000Z"));
      const firestore = new FakeFirestore(seededRecords({
        "eventInviteLinks/invite-1": {contractVersion: 2, eventId: "event-1",
          organizerId: "organizer-1", linkKind, disabledAt: null,
          tokenHash: inviteLinkTokenHash(token), openCount: 0},
        "eventInviteLinkSecrets/invite-1": {token, openCount: 0},
      }));
      const result = await recordEventInviteLinkOpenHandler(
        {data: {eventId: "event-1", inviteLinkId: token,
          sessionId: "session-12345678"}, rawRequest: {}} as
          CallableRequest<unknown>, {
          firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
          checkRateLimit: async () => undefined,
          timestamp: () => now as unknown as FirebaseFirestore.Timestamp,
          serverTimestamp: () => "now" as unknown as
            FirebaseFirestore.FieldValue,
          increment: (value) => ({increment: value}) as unknown as
            FirebaseFirestore.FieldValue,
        });
      assert.equal(result.accepted, true);
      assert.notEqual(firestore.get(`${counted}/invite-1`)?.openCount, 0,
        linkKind);
      assert.equal(firestore.get(`${untouched}/invite-1`)?.openCount, 0,
        linkKind);
    }
  });

test("with site links on, a referral goes out as one and opens where the " +
  "event is hosted", async () => {
  const links = new LinkTestDb();
  Object.entries(attendeeWorld())
    .forEach(([path, doc]) => links.docs.set(path, doc));
  const now = new FakeTimestamp(Date.parse("2026-08-12T12:00:00.000Z"));
  const deps = {
    firestore: () => links.firestore,
    checkRateLimit: async () => undefined,
    timestamp: () => Object.assign(now, {toDate: () =>
      new Date(now.millis)}) as unknown as FirebaseFirestore.Timestamp,
    serverTimestamp: () => "now" as unknown as FirebaseFirestore.FieldValue,
    increment: (value: number) => ({increment: value}) as unknown as
      FirebaseFirestore.FieldValue,
    siteLinks: true,
  };
  const ask = () => createAttendeeInviteLinkHandler(authenticatedRequest({
    eventId: "event-1", label: "Attendee share",
    linkKind: "attendeeReferrer"}), deps);
  const result = await ask();
  assert.match(result.inviteToken, /^[A-Za-z0-9]{12}$/u);
  assert.equal((await ask()).inviteToken, result.inviteToken);
  const [link, ...others] = links.under("trackedLinks");
  assert.equal(others.length, 0);
  assert.equal(link.token, result.inviteToken);
  assert.equal(link.audience, "shared");
  assert.equal(link.messageKey, result.inviteLinkId);

  const landing = await resolveEventInviteLandingHandler(
    request(result.inviteToken), deps);
  assert.equal(landing.destinationKind, "externalBooking");
  assert.match(landing.destinationUrl!, /^https:\/\/lu\.ma\/courtyard\?/u);
  // `/go/` counted this open already.
  assert.equal(links.docs.get(`eventInviteLinks/${result.inviteLinkId}`)
    ?.openCount, 0);
  assert.equal(links.under("eventInviteTouches").length, 0);
});

test("a site link's token stands for its invitation and isn't counted again",
  async () => {
    const token = eventInviteToken("invite-1");
    const siteToken = "Ab3dEf6hIj9k";
    const seed = seededRecords({
      "eventInviteLinks/invite-1": {contractVersion: 2, eventId: "event-1",
        organizerId: "organizer-1", linkKind: "attendeeReferrer",
        source: "share", disabledAt: null, openCount: 0,
        tokenHash: inviteLinkTokenHash(token)},
      "eventInviteLinkSecrets/invite-1": {token, ownerUid: "user-1"},
      [`trackedLinks/${"1".repeat(64)}`]: {token: siteToken, audience: "shared",
        purpose: "referral", messageKey: "invite-1"},
    });
    const links = new LinkTestDb();
    Object.entries(seed).forEach(([path, doc]) => links.docs.set(path, doc));
    const db = links.firestore;
    const attribution = await resolveInviteAttributionToken({db,
      eventId: "event-1", inviteToken: siteToken});
    assert.equal(attribution?.inviteLinkId, "invite-1");
    assert.deepEqual(attribution, await resolveInviteAttributionToken({db,
      eventId: "event-1", inviteToken: token}));
    assert.equal(await resolveInviteAttributionToken({db,
      eventId: "event-2", inviteToken: siteToken}), null);
    assert.equal(await resolveInviteAttributionToken({db,
      eventId: "event-1", inviteToken: "Zz3dEf6hIj9k"}), null);
    const opened = await recordEventInviteLinkOpenHandler(
      {data: {eventId: "event-1", inviteLinkId: siteToken}, rawRequest: {}} as
        CallableRequest<unknown>, {
        firestore: () => db,
        checkRateLimit: async () => undefined,
        timestamp: () => new FakeTimestamp(0) as unknown as
          FirebaseFirestore.Timestamp,
        serverTimestamp: () => "now" as unknown as FirebaseFirestore.FieldValue,
        increment: (value) => ({increment: value}) as unknown as
          FirebaseFirestore.FieldValue,
      });
    assert.equal(opened.accepted, true);
    assert.equal(links.docs.get("eventInviteLinks/invite-1")?.openCount, 0);
    assert.equal(links.under("eventInviteTouches").length, 0);
  });

test("invite landing verifies its token and bounds projection", async () => {
  const token = eventInviteToken("invite-1");
  const now = new FakeTimestamp(Date.parse("2026-08-12T12:00:00.000Z"));
  const firestore = new FakeFirestore(seededRecords({
    "eventInviteLinks/invite-1": {
      contractVersion: 2,
      eventId: "event-1",
      organizerId: "organizer-1",
      destinationKind: "externalBooking",
      tokenHash: inviteLinkTokenHash(token),
      disabledAt: null,
      attributionWindowEndsAt: new FakeTimestamp(
        Date.parse("2026-08-20T12:00:00.000Z")
      ),
    },
    "events/event-1": {
      organizerId: "organizer-1",
      publicationState: "published",
      name: "Sunday Social",
      status: "active",
      startTime: new FakeTimestamp(Date.parse("2026-08-16T13:00:00.000Z")),
      endTime: new FakeTimestamp(Date.parse("2026-08-16T16:00:00.000Z")),
      meetingPoint: "The Courtyard",
      meetingLocation: {name: "The Courtyard"},
      eventFormat: {
        activityKind: "singlesMixer",
        customActivityLabel: "Sunday Social",
      },
      eventOrigin: {
        mode: "externalCompanion",
        provider: "luma",
        externalEventUrl: "https://lu.ma/sunday?utm_campaign=host",
      },
    },
  }));
  const deps = {
    firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined,
    timestamp: () => now as unknown as FirebaseFirestore.Timestamp,
    serverTimestamp: () => ({serverTimestamp: true}) as unknown as
      FirebaseFirestore.FieldValue,
    increment: (value: number) => ({increment: value}) as unknown as
      FirebaseFirestore.FieldValue,
  };

  const result = await resolveEventInviteLandingHandler(request(token), deps);

  assert.deepEqual(result, {
    eventId: "event-1",
    title: "Sunday Social",
    startTimeMillis: Date.parse("2026-08-16T13:00:00.000Z"),
    endTimeMillis: Date.parse("2026-08-16T16:00:00.000Z"),
    locationName: "The Courtyard",
    destinationKind: "externalBooking",
    destinationUrl: "https://lu.ma/sunday?utm_campaign=host&utm_source=" +
      "catch&utm_medium=organizer_invite&catch_ref=invite-1",
    sourceLabel: "Luma",
  });
  assert.equal(firestore.paths("eventInviteTouches/").length, 1);

  firestore.set("eventInviteLinks/invite-1", {
    destinationKind: "catchEvent",
  }, {merge: true});
  for (const mode of ["free", "paid", "closed"] as const) {
    firestore.set("events/event-1", {
      publicRegistrationEnabled: mode !== "closed",
      publicRegistrationMode: mode,
    }, {merge: true});
    const landing = await resolveEventInviteLandingHandler(
      request(token), deps);
    assert.equal(landing.registrationMode, mode);
  }

  firestore.beforeTransaction = () => firestore.set("events/event-1", {
    publicationState: "private", setupRevision: 2,
  }, {merge: true});
  await assert.rejects(resolveEventInviteLandingHandler(
    request(token, "another-session"), deps),
  (error: unknown) => error instanceof HttpsError &&
    error.code === "not-found");
  assert.equal(firestore.paths("eventInviteTouches/").length, 1);

  await assert.rejects(
    resolveEventInviteLandingHandler(
      request(`${token.slice(0, -1)}${token.endsWith("A") ? "B" : "A"}`),
      deps
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "not-found"
  );
});

test("counting on a link that was deleted doesn't bring back part of it",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "eventInviteLinks/kept": {eventId: "event-1", checkedInCount: 0}}));
    const count = (inviteLinkId: string) =>
      incrementInviteLinkCounterBestEffort({
        db: firestore as unknown as FirebaseFirestore.Firestore,
        inviteLinkId, field: "checkedInCount"});
    await count("kept");
    await count("deleted");
    assert.notEqual(firestore.get("eventInviteLinks/kept")?.checkedInCount, 0);
    assert.deepEqual(firestore.paths("eventInviteLinks/"),
      ["eventInviteLinks/kept"]);
  });
