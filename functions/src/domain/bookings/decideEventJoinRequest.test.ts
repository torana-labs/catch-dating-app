import assert from "node:assert/strict";
import test from "node:test";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {decideEventJoinRequestHandler} from "./decideEventJoinRequest";
import {answerEventRequestsHandler, sortEventRequestsHandler} from
  "./eventRequestPiles";
import type {FcmParams} from "../../platform/push/notifications";
import {guestInstallation} from "../../platform/testing/pushInstallationFixture";

type FakeData = Record<string, unknown>;

class FakeDocRef {
  constructor(readonly firestore: FakeFirestore, readonly path: string) {}

  get id(): string {
    return this.path.split("/").at(-1)!;
  }

  async get() {
    return new FakeSnapshot(this.firestore, this.path);
  }

  collection(collectionPath: string) {
    return new FakeCollectionRef(
      this.firestore,
      `${this.path}/${collectionPath}`
    );
  }
}

class FakeSnapshot {
  constructor(
    private readonly firestore: FakeFirestore,
    readonly path: string
  ) {}

  get ref(): FakeDocRef {
    return new FakeDocRef(this.firestore, this.path);
  }

  get exists(): boolean {
    return this.firestore.get(this.path) !== undefined;
  }

  data(): FakeData | undefined {
    const value = this.firestore.get(this.path);
    return value === undefined ? undefined : {...value};
  }
}

class FakeCollectionRef {
  constructor(
    private readonly firestore: FakeFirestore,
    private readonly path: string,
    private readonly filters: Array<{
      field: string;
      operator: string;
      value: unknown;
    }> = []
  ) {}

  doc(docId: string) {
    return new FakeDocRef(this.firestore, `${this.path}/${docId}`);
  }

  where(field: string, operator: string, value: unknown) {
    return new FakeCollectionRef(
      this.firestore,
      this.path,
      [...this.filters, {field, operator, value}]
    );
  }

  limit(count: number) {
    void count;
    return this;
  }

  async get() {
    return {
      docs: this.firestore.query(this.path, this.filters),
    };
  }
}

class FakeFirestore {
  constructor(private readonly docs: Record<string, FakeData | undefined>) {}

  collection(collectionPath: string) {
    return new FakeCollectionRef(this, collectionPath);
  }

  async runTransaction<T>(
    callback: (tx: FakeTransaction) => Promise<T>
  ): Promise<T> {
    const tx = new FakeTransaction(this);
    const result = await callback(tx);
    tx.commit();
    return result;
  }

  get(path: string): FakeData | undefined {
    const value = this.docs[path];
    return value === undefined ? undefined : {...value};
  }

  merge(path: string, patch: FakeData): void {
    this.docs[path] = {...(this.docs[path] ?? {}), ...patch};
  }

  set(path: string, data: FakeData | undefined): void {
    this.docs[path] = data;
  }

  query(
    collectionPath: string,
    filters: Array<{field: string; operator: string; value: unknown}>
  ): FakeSnapshot[] {
    const prefix = `${collectionPath}/`;
    return Object.entries(this.docs)
      .filter(([path, value]) =>
        path.startsWith(prefix) &&
        value !== undefined &&
        !path.slice(prefix.length).includes("/")
      )
      .map(([path]) => new FakeSnapshot(this, path))
      .filter((snap) => {
        const data = snap.data() ?? {};
        return filters.every((filter) => {
          if (filter.operator === "==") {
            return data[filter.field] === filter.value;
          }
          if (filter.operator === "in" && Array.isArray(filter.value)) {
            return filter.value.includes(data[filter.field]);
          }
          throw new Error(`Unsupported fake query operator ${filter.operator}`);
        });
      });
  }
}

class FakeTransaction {
  private readonly writes: Array<() => void> = [];

  constructor(private readonly firestore: FakeFirestore) {}

  async get(
    ref: FakeDocRef | FakeCollectionRef
  ): Promise<FakeSnapshot | {docs: FakeSnapshot[]}> {
    if (ref instanceof FakeCollectionRef) return ref.get();
    return new FakeSnapshot(this.firestore, ref.path);
  }

  update(ref: FakeDocRef, patch: FakeData): void {
    this.writes.push(() => this.firestore.merge(ref.path, patch));
  }

  set(ref: FakeDocRef, data: FakeData, _options?: {merge: boolean}): void {
    void _options;
    this.writes.push(() => this.firestore.merge(ref.path, data));
  }

  delete(ref: FakeDocRef): void {
    this.writes.push(() => this.firestore.set(ref.path, undefined));
  }

  commit(): void {
    for (const write of this.writes) write();
  }
}

test(
  "decideEventJoinRequestHandler approves paid requests without booking",
  async () => {
    const h = harness({
      "events/event-1": event({priceInPaise: 25000, waitlistedCount: 1}),
      "eventBookings/event-1_runner-2": participation("runner-2"),
    });

    const result = await decideEventJoinRequestHandler(
      request({eventId: "event-1", userId: "runner-2", decision: "approve"}),
      h.deps
    );

    assert.deepEqual(result, {decision: "approved", booked: false});
    assert.deepEqual(h.signUpCalls, []);
    assert.equal(
      h.firestore.get("eventBookings/event-1_runner-2")
        ?.hostApprovalStatus,
      "approved"
    );
    assert.equal(rosterRow(h, "runner-2")?.booking, undefined);
    assert.equal(rosterRow(h, "runner-2")?.status, "waitlisted");
    assert.equal(
      h.firestore.get(
        "notifications/runner-2/items/" +
          "eventUpdated_approvedRequest_event-1_runner-2"
      )?.type,
      "eventUpdated"
    );
  }
);

test("an approval counts places held at checkout, not just bookedCount",
  async () => {
    // bookedCount says a place is free; checkout holds fill the event.
    const h = harness({
      "events/event-1": event({priceInPaise: 25000, waitlistedCount: 1,
        capacityLimit: 12, bookedCount: 10}),
      "eventSeatLedgers/event-1": {eventId: "event-1", state: "ready",
        capacity: 12, occupied: 10, checkoutHeld: 2, temporaryHeld: 0,
        revision: 3, capacityRevision: 1, policyVersion: "v2",
        policyHash: "test", migrationRevision: 1},
      "eventBookings/event-1_runner-2": participation("runner-2"),
    });

    await assert.rejects(decideEventJoinRequestHandler(
      request({eventId: "event-1", userId: "runner-2", decision: "approve"}),
      h.deps
    ), (error: unknown) => error instanceof HttpsError);
    assert.notEqual(
      h.firestore.get("eventBookings/event-1_runner-2")?.hostApprovalStatus,
      "approved"
    );
  });

test("decideEventJoinRequestHandler books approved free requests", async () => {
  const h = harness({
    "events/event-1": event({priceInPaise: 0, waitlistedCount: 1}),
    "eventBookings/event-1_runner-2": participation("runner-2"),
  });

  const result = await decideEventJoinRequestHandler(
    request({eventId: "event-1", userId: "runner-2", decision: "approve"}),
    h.deps
  );

  assert.deepEqual(result, {decision: "approved", booked: true});
  assert.deepEqual(h.signUpCalls, [{
    eventId: "event-1",
    userId: "runner-2",
    options: {hasHostApproval: true},
  }]);
});

test("an approval stands when the guest's phone can't be reached", async () => {
  const h = harness({
    "events/event-1": event({priceInPaise: 25000}),
    "eventBookings/event-1_runner-2": participation("runner-2"),
    ...guestInstallation("runner-2", "gone"),
  });
  const result = await decideEventJoinRequestHandler(
    request({eventId: "event-1", userId: "runner-2", decision: "approve"}),
    {...h.deps, sendNotification: async (push) => {
      h.notifications.push(push);
      throw Object.assign(new Error("gone"),
        {code: "messaging/registration-token-not-registered"});
    }});
  assert.deepEqual(result, {decision: "approved", booked: false});
  assert.equal(h.notifications.length, 1);
});

test("decideEventJoinRequestHandler declines active requests", async () => {
  const h = harness({
    "events/event-1": event({
      waitlistedCount: 1,
      waitlistedCohortCounts: {menInterestedInWomen: 1},
    }),
    "eventBookings/event-1_runner-2": participation("runner-2"),
  });

  const result = await decideEventJoinRequestHandler(
    request({eventId: "event-1", userId: "runner-2", decision: "decline"}),
    h.deps
  );

  assert.deepEqual(result, {decision: "declined", booked: false});
  assert.equal(h.firestore.get("events/event-1")?.waitlistedCount, 0);
  // Cohort totals live in the server-only eventCohortCounts (#2493).
  assert.deepEqual(
    h.firestore.get("eventCohortCounts/event-1")?.waitlistedCohortCounts,
    {menInterestedInWomen: 0}
  );
  assert.equal(
    h.firestore.get("eventBookings/event-1_runner-2")?.status,
    "cancelled"
  );
  assert.equal(
    h.firestore.get("eventBookings/event-1_runner-2")
      ?.hostApprovalStatus,
    "declined"
  );
  assert.equal(rosterRow(h, "runner-2")?.status, "cancelled");
  assert.equal(rosterRow(h, "runner-2")?.booking, undefined);
});

/** The account's roster row, found through its booking's link. */
function rosterRow(h: {firestore: {get: (path: string) => unknown}},
  uid: string) {
  const pointer = h.firestore.get(`eventBookings/event-1_${uid}`) as
    {attendeeId?: string} | undefined;
  return h.firestore.get(`eventAttendees/${pointer?.attendeeId}`) as
    {status?: string; booking?: {hostApprovalStatus?: unknown}} | undefined;
}

test("decideEventJoinRequestHandler rejects non-hosts", async () => {
  const h = harness({
    "eventBookings/event-1_runner-2": participation("runner-2"),
  });

  await assert.rejects(
    () => decideEventJoinRequestHandler(
      request({
        eventId: "event-1",
        userId: "runner-2",
        decision: "approve",
      }, "runner-1"),
      h.deps
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied"
  );
});

/** Someone who asked, on the guest list, in one of the team's piles. */
function asked(uid: string, requestPile: string | null, booking = {}) {
  return {
    [`users/${uid}`]: {gender: "man", interestedInGenders: ["woman"]},
    [`eventBookings/event-1_${uid}`]: {...participation(uid),
      attendeeId: `row-${uid}`, ...booking},
    [`eventAttendees/row-${uid}`]: {eventId: "event-1", source: "catchBooking",
      organizerId: "club-1", displayName: uid, status: "waitlisted",
      linkedUid: uid, requestPile},
  };
}

test("sorting requests answers nobody and never shows on their booking",
  async () => {
    const h = harness({...asked("one", null), ...asked("two", "maybe"),
      ...asked("in", null, {status: "signedUp",
        hostApprovalStatus: "approved"}),
      "eventBookings/event-1_new": participation("new")});
    const sorted = await sortEventRequestsHandler(request({eventId: "event-1",
      guests: [{userId: "one", pile: "letIn"}, {userId: "two", pile: null},
        {userId: "in", pile: "notNow"}, {userId: "new", pile: "letIn"},
        {userId: "gone", pile: "letIn"}]}), h.deps);
    assert.deepEqual(sorted.guests.map((guest) => guest.outcome),
      ["saved", "saved", "decided", "unavailable", "decided"]);
    assert.equal(h.firestore.get("eventAttendees/row-one")?.requestPile,
      "letIn");
    assert.equal(h.firestore.get("eventAttendees/row-two")?.requestPile, null);
    const booking = h.firestore.get("eventBookings/event-1_one");
    assert.equal(booking?.hostApprovalStatus, "pending");
    assert.equal("requestPile" in booking!, false);
    assert.deepEqual(h.notifications, []);
    await assert.rejects(sortEventRequestsHandler(request({
      eventId: "event-1", guests: [{userId: "one", pile: "maybe"}]},
    "runner-1"), h.deps), {code: "permission-denied"});
  });

test("answering the piles gives each request its own result", async () => {
  const h = harness({
    "events/event-1": event({priceInPaise: 25000, waitlistedCount: 6,
      capacityLimit: 12}),
    ...asked("yes", "letIn"), ...asked("no", "notNow"),
    ...asked("moved", "maybe"),
    ...asked("done", null, {hostApprovalStatus: "approved"}),
    ...asked("left", "letIn", {status: "cancelled"}),
  });
  const answered = await answerEventRequestsHandler(request({
    eventId: "event-1", guests: [{userId: "yes", pile: "letIn"},
      {userId: "moved", pile: "letIn"}, {userId: "done", pile: "letIn"},
      {userId: "left", pile: "letIn"}, {userId: "no", pile: "notNow"}],
  }), h.deps);
  assert.deepEqual(answered.guests.map((guest) => guest.outcome),
    ["sent", "moved", "answered", "unavailable", "sent"]);
  const stored = (uid: string) =>
    h.firestore.get(`eventBookings/event-1_${uid}`)?.hostApprovalStatus;
  assert.equal(stored("yes"), "approved");
  assert.equal(stored("no"), "declined");
  assert.equal(stored("moved"), "pending");
  // Answered, so out of the piles.
  assert.equal(h.firestore.get("eventAttendees/row-yes")?.requestPile, null);
  assert.equal(h.firestore.get("eventAttendees/row-no")?.requestPile, null);
});

test("a full event answers the ones it can and says who has no place",
  async () => {
    const h = harness({
      "events/event-1": event({priceInPaise: 25000, waitlistedCount: 2,
        capacityLimit: 12, bookedCount: 12}),
      ...asked("yes", "letIn"), ...asked("no", "notNow"),
    });
    const answered = await answerEventRequestsHandler(request({
      eventId: "event-1", guests: [{userId: "yes", pile: "letIn"},
        {userId: "no", pile: "notNow"}]}), h.deps);
    assert.deepEqual(answered.guests.map((guest) => guest.outcome),
      ["full", "sent"]);
    assert.equal(h.firestore.get("eventAttendees/row-yes")?.requestPile,
      "letIn");
  });

/** The event's ready seat ledger, built from its fixture's counters. */
function seatLedgerFor(
  docs: Record<string, FakeData | undefined>,
  eventId = "event-1"
): Record<string, FakeData> {
  const key = `eventSeatLedgers/${eventId}`;
  if (key in docs) return {};
  const eventDoc = docs[`events/${eventId}`] ?? {};
  return {[key]: {eventId, state: "ready",
    capacity: eventDoc.capacityLimit ?? null,
    occupied: Number(eventDoc.bookedCount ?? 0), checkoutHeld: 0,
    temporaryHeld: 0, revision: 1, capacityRevision: 1,
    policyVersion: "v2", policyHash: "test", migrationRevision: 1}};
}

function harness(overrides: Record<string, FakeData | undefined> = {}) {
  const docs: Record<string, FakeData | undefined> = {
    "events/event-1": event(),
    "organizers/club-1": {
      hostUserId: "host-1",
      hostUserIds: ["host-1"],
      hostProfiles: [],
    },
    "users/runner-2": {
      gender: "man",
      interestedInGenders: ["woman"],
      prefsRunStatusUpdates: true,
    },
    ...overrides,
  };
  const firestore = new FakeFirestore({...docs, ...seatLedgerFor(docs)});
  const signUpCalls: Array<{
    eventId: string;
    userId: string;
    options?: {hasHostApproval?: boolean};
  }> = [];
  const notifications: FcmParams[] = [];
  return {
    firestore,
    signUpCalls,
    notifications,
    deps: {
      firestore: () =>
        firestore as unknown as FirebaseFirestore.Firestore,
      checkRateLimit: async () => undefined,
      serverTimestamp: () =>
        ({__op: "serverTimestamp"} as unknown as
          FirebaseFirestore.FieldValue),
      signUpForEvent: async (
        _db: FirebaseFirestore.Firestore,
        eventId: string,
        userId: string,
        _paymentId?: string,
        options?: {hasHostApproval?: boolean}
      ) => {
        signUpCalls.push({eventId, userId, options});
      },
      sendNotification: async (push: FcmParams) => {
        notifications.push(push);
      },
    },
  };
}

function request(
  data: FakeData,
  uid = "host-1"
): CallableRequest<unknown> {
  return {
    auth: {uid, token: {}} as CallableRequest["auth"],
    data,
  } as CallableRequest<unknown>;
}

function event(overrides: FakeData = {}): FakeData {
  return {
    organizerId: "club-1",
    status: "active",
    startTime: timestamp("2026-05-02T06:00:00.000Z"),
    endTime: timestamp("2026-05-02T07:00:00.000Z"),
    meetingPoint: "Carter Road",
    distanceKm: 5,
    capacityLimit: 12,
    priceInPaise: 0,
    currency: "INR",
    bookedCount: 0,
    waitlistedCount: 1,
    genderCounts: {},
    cohortCounts: {},
    waitlistedCohortCounts: {menInterestedInWomen: 1},
    constraints: {minAge: 0, maxAge: 99},
    eventPolicy: manualApprovalPolicy(overrides.priceInPaise as number ?? 0),
    ...overrides,
  };
}

function participation(uid: string): FakeData {
  return {
    eventId: "event-1",
    organizerId: "club-1",
    uid,
    status: "waitlisted",
    cohortAtSignup: "menInterestedInWomen",
    hostApprovalStatus: "pending",
  };
}

function manualApprovalPolicy(basePriceInPaise: number): FakeData {
  return {
    version: 1,
    admission: {
      format: "manualApproval",
      capacityLimit: 12,
      waitlistPolicy: {mode: "rankedOffer", offerWindowMinutes: 20},
      inviteRequired: false,
      membershipRequired: false,
      manualApprovalRequired: true,
      privateAccessPolicy: {
        mode: "none",
        inviteCodeHint: null,
        privateLinkEnabled: false,
      },
      cohortCapacityLimits: {},
      balancedRatioPolicy: null,
    },
    pricing: {
      basePriceInPaise,
      cohortAdjustmentsInPaise: {},
      demandPricingRules: [],
    },
    cancellation: {policyId: "standard"},
    settlement: {hostPayoutTiming: "afterEventCompletion"},
  };
}

function timestamp(isoString: string): FirebaseFirestore.Timestamp {
  return admin.firestore.Timestamp.fromDate(new Date(isoString));
}
