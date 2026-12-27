import {getEmulatorFirestore} from
  "../../../../platform/testing/emulatorFirestore";
import assert from "node:assert/strict";
import test from "node:test";
import {randomUUID} from "node:crypto";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Firestore, Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {eventStaffGrantId} from
  "../../../../platform/access/eventOperatorAuthority";
import {contractFixture} from "../../../../platform/testing/contractFixtures";
import {EventAccountabilityStore} from "./accountabilityStore";
import {EventCheckpointStore} from "./checkpointStore";
import {EventDepartureRosterStore} from "./departureRosterStore";
import {getEventGroupDutiesHandler} from "./groupDutyBoardHandlers";
import {EventGroupDutyBoardStore} from "./groupDutyBoardStore";
import type {GroupDuty} from "./groupDutyPolicy";
import {EventGroupProgressStore} from "./groupProgressStore";
import {ProgressFirestore, progressFixtureManager as manager,
  seedJoiningProgress} from "./groupProgressTestFixtures";
import {EventGroupStaffStore} from "./groupStaffStore";
import {GuestAssistanceStore} from "./guestAssistanceStore";
import {EventMembershipStore} from "./membershipStore";

const start = 1_000_000;
const until = start + 100_000;

/** Two pace groups with one checked-in guest each, and one staff member. */
async function harness(real?: Firestore) {
  const fake = new ProgressFirestore();
  const db = real ?? fake as unknown as Firestore;
  const id = randomUUID();
  const context = {mode: "live" as const, organizerId: "o-" + id,
    eventId: "e-" + id};
  const seed = await seedJoiningProgress(db, context, start, 3_000_000);
  const put = async (path: string, value: object) => {
    if (real) await db.doc(path).set(value);
    else fake.write(path, value as Record<string, unknown>);
  };
  const eventPath = "events/" + context.eventId;
  const event = {...seed.event, eventFormat: {version: 1,
    activityKind: "socialRun", interactionModel: "pacePods", activityDetails: {
      routePlan: {version: 2, movementMode: "run", routeShape: "loop",
        groupStrategy: "paceGroups", stopCadence: "hostedStops",
        stopKinds: ["regroup"], roleKinds: ["pacer", "sweep"],
        path: [{latitude: 22.7, longitude: 75.8},
          {latitude: 22.8, longitude: 75.8}],
        paceGroups: ["easy", "fast"].map((group, sortOrder) =>
          ({id: group, label: "Group " + group, sortOrder}))}}}};
  await put(eventPath, event);
  const clock = {now: start};
  const tick = () => clock.now;
  const membership = new EventMembershipStore(db, tick);
  const guests = new GuestAssistanceStore(db, tick);
  const staff = new EventGroupStaffStore(db, tick);
  const uid = "crew-" + id;
  const guest = async (name: string, groupId: string | null,
    checkedIn = true) => {
    const attendeeId = name.toLowerCase() + "-" + id;
    await put("eventAttendees/" + attendeeId, {
      ...contractFixture("event_attendee_doc"), eventId: context.eventId,
      organizerId: context.organizerId, displayName: name,
      searchName: name.toLowerCase(), phoneE164: "+919876500011",
      status: checkedIn ? "checkedIn" : "registered", linkedUid: null,
      checkedInAt: checkedIn ? Timestamp.fromMillis(start - 100) : null,
      checkedInBy: checkedIn ? manager : null, attendanceRevision: 7,
      createdAt: Timestamp.fromMillis(start - 1000),
      updatedAt: Timestamp.fromMillis(start - 100)});
    if (groupId) {
      await guests.startEpisode(context, attendeeId, "begin-" + name, null);
      const view = (await membership.get(manager, {context, attendeeId})).view;
      await membership.transfer(manager, {expectedSourceHash: view.sourceHash,
        command: {kind: "transferGroup", context, eventId: context.eventId,
          operationId: randomUUID(), payload: {attendeeId,
            episodeId: view.episodeId,
            expectedMembershipRevision: view.revision,
            expectedParticipationRevision: view.participationRevision,
            decision: {kind: "place", groupId}}}});
    }
    return attendeeId;
  };
  const target = {uid, displayName: "Crew", phoneLastFour: "1234"};
  const change = async (groupId: string,
    decision: {kind: "assign"; duty: GroupDuty["duty"];
      expiresAtMillis: number} | {kind: "remove"}) => {
    const view = (await staff.get(manager, target, {context, groupId})).view;
    await staff.set(manager, target, {context, groupId,
      phoneNumber: "+919999991234", expectedUid: uid,
      expectedRevision: view.revision, expectedSourceHash: view.sourceHash,
      requestId: randomUUID(), decision});
  };
  const assign = (groupId: string, duty: GroupDuty["duty"],
    expiresAtMillis = until) =>
    change(groupId, {kind: "assign", duty, expiresAtMillis});
  return {fake, db, context, event, eventPath, put, clock, tick, uid, guest,
    assign, change, staffPath: "eventStaffGrants/" +
      eventStaffGrantId(context.eventId, uid),
    board: new EventGroupDutyBoardStore(db, tick)};
}
const refused = {code: "permission-denied"};

/** Every key anywhere in a value. */
function keys(value: unknown): string[] {
  if (Array.isArray(value)) return value.flatMap(keys);
  if (value === null || typeof value !== "object") return [];
  return Object.entries(value).flatMap(([key, child]) =>
    [key, ...keys(child)]);
}

test("staff see their own group and nothing about another", async () => {
  const h = await harness();
  const asha = await h.guest("Asha", "easy");
  const vikram = await h.guest("Vikram", "fast");
  const unplaced = await h.guest("Noor", null);
  await h.assign("easy", "lead");
  const before = h.fake.entries();
  const board = await h.board.get(h.uid, {context: h.context});
  assert.deepEqual(h.fake.entries(), before);
  assert.equal(board.eventTitle, h.event.name);
  assert.equal(board.eventEndsAt, 3_000_000);
  assert.deepEqual(board.groups.map((g) => [g.groupId, g.label, g.duty,
    g.validUntil]), [["easy", "Group easy", "lead", until]]);
  assert.deepEqual(board.groups[0].guests.map((g) =>
    [g.attendeeId, g.displayName]), [[asha, "Asha"]]);
  assert.equal(board.groups[0].progress.departureAuthority.kind, "canConfirm");
  const text = JSON.stringify(board);
  for (const hidden of [vikram, "Vikram", unplaced, "Noor", "Group fast"]) {
    assert.equal(text.includes(hidden), false, hidden);
  }
});

test("a guest is a name and a visit: no contact, payment or answer",
  async () => {
    const h = await harness();
    const asha = await h.guest("Asha", "easy");
    const row = h.fake.read("eventAttendees/" + asha)!;
    const board = async () => (await h.board.get(h.uid,
      {context: h.context})).groups[0];
    await h.assign("easy", "sweep");
    const group = await board();
    assert.deepEqual(Object.keys(group.guests[0]).sort(),
      ["accountability", "attendeeId", "displayName"]);
    const text = JSON.stringify(group);
    assert.equal(text.includes(String(row.phoneE164)), false);
    assert.deepEqual(keys(group).filter((key) =>
      /phone|email|payment|amount|price|ticket|answer|response|note|uid$/i
        .test(key)), ["actorUid"]);
  });

test("staff of the whole event see every checked-in guest", async () => {
  const h = await harness();
  await h.guest("Vikram", "fast");
  await h.guest("Asha", null);
  await h.guest("Noor", null, false);
  await h.assign("event:whole", "sweep");
  const board = await h.board.get(h.uid, {context: h.context});
  assert.deepEqual(board.groups.map((g) => g.label), [null]);
  assert.deepEqual(board.groups[0].guests.map((g) => g.displayName),
    ["Asha", "Vikram"]);
  assert.equal(board.groups[0].progress.departureAuthority.kind, "readOnly");
});

test("people without a live duty are refused", async () => {
  const h = await harness();
  await h.guest("Asha", "easy");
  const read = (uid = h.uid) => h.board.get(uid, {context: h.context});
  await assert.rejects(read(), refused);
  await h.assign("easy", "lead");
  await h.assign("fast", "sweep", start + 10);
  assert.equal((await read()).groups.length, 2);
  await assert.rejects(read("someone-else"), refused);
  // A manager holds no duty; the live console is theirs.
  await assert.rejects(read(manager), refused);
  // One duty ending takes only its own group away.
  h.clock.now = start + 10;
  assert.deepEqual((await read()).groups.map((g) => g.groupId), ["easy"]);
  await h.change("easy", {kind: "remove"});
  await assert.rejects(read(), refused);
});

test("check-in permissions alone open no group, nor does a revoked record",
  async () => {
    const h = await harness();
    await h.assign("easy", "lead");
    const staff = h.fake.read(h.staffPath)!;
    await h.put(h.staffPath, {...staff, groupDuties: [],
      permissions: ["viewRoster", "setAttendance"],
      operatorExpiresAt: staff.expiresAt});
    await assert.rejects(h.board.get(h.uid, {context: h.context}), refused);
    await h.put(h.staffPath, {...staff, status: "revoked", revokedBy: manager,
      revokedAt: Timestamp.fromMillis(start)});
    await assert.rejects(h.board.get(h.uid, {context: h.context}), refused);
  });

test("a changed group ends the duty that was given for it", async () => {
  const h = await harness();
  await h.assign("easy", "lead");
  const route = h.event.eventFormat.activityDetails.routePlan;
  await h.put(h.eventPath, {...h.event, eventFormat: {...h.event.eventFormat,
    activityDetails: {routePlan: {...route, paceGroups: route.paceGroups
      .map((g: {id: string}) => ({...g, label: "Renamed " + g.id}))}}}});
  await assert.rejects(h.board.get(h.uid, {context: h.context}), refused);
});

test("the board's reviews are the ones the duty commands accept", async () => {
  const h = await harness();
  const asha = await h.guest("Asha", "easy");
  const vikram = await h.guest("Vikram", "fast");
  await h.assign("easy", "lead");
  const group = async () => (await h.board.get(h.uid,
    {context: h.context})).groups[0];
  const progress = new EventGroupProgressStore(h.db, h.tick);
  const before = (await group()).progress.view;
  const roster = new EventDepartureRosterStore(h.db, h.tick);
  await assert.rejects(roster.get(h.uid, {context: h.context,
    groupId: "easy", attendeeIds: [vikram]}), {code: "failed-precondition"});
  const {selection} = await roster.get(h.uid, {context: h.context,
    groupId: "easy", attendeeIds: [asha]});
  await progress.confirmDeparture(h.uid, {
    expectedSourceHash: before.sourceHash, command: {kind: "confirmDeparture",
      context: h.context, eventId: h.context.eventId, operationId: "leave",
      payload: {groupId: "easy", expectedProgressRevision: before.revision,
        destination: before.destinations.find((d) =>
          d.target.kind === "groupCheckpoint")!.target,
        departureRoster: selection}}});
  const left = await group();
  const count = left.checkpoint!.view;
  assert.equal(count.reporterOptions, null);
  assert.equal(count.availability.kind, "ready");
  const checkpoints = new EventCheckpointStore(h.db, h.tick);
  await checkpoints.record(h.uid, {expectedSourceHash: count.sourceHash,
    command: {kind: "recordCheckpoint", context: h.context,
      eventId: h.context.eventId, operationId: "count", payload: {
        groupId: "easy", checkpointId: count.checkpointId,
        expectedProgressRevision: count.progressRevision,
        expectedCheckpointRevision: count.revision, accountedFor: [asha],
        correctionReason: null}}});
  assert.equal((await group()).checkpoint!.view.revision, 1);
  const visit = (await group()).guests[0].accountability!.view;
  const visits = new EventAccountabilityStore(h.db, h.tick);
  const result = (view: typeof visit, attendeeId: string) => ({
    groupId: view.groupId, expectedSourceHash: view.sourceHash, command: {
      kind: "resolveAccountability", context: h.context,
      eventId: h.context.eventId, operationId: "back-" + attendeeId,
      payload: {attendeeId, episodeId: view.episodeId,
        disposition: "returned"}}});
  await assert.rejects(visits.resolve(h.uid, result(visit, vikram)), refused);
  await visits.resolve(h.uid, result(visit, asha));
  assert.equal((await group()).guests[0].accountability!.view.disposition,
    "returned");
});

test("the callable needs a signed-in person and a live event scope",
  async () => {
    const h = await harness();
    await h.assign("easy", "lead");
    const deps = {db: () => h.db, rateLimit: async () => undefined,
      store: () => h.board};
    const call = (data: unknown, uid?: string) => getEventGroupDutiesHandler(
      {data, auth: uid ? {uid, token: {}} : undefined} as unknown as
        CallableRequest<unknown>, deps as never);
    await assert.rejects(call({context: h.context}),
      {code: "unauthenticated"});
    await assert.rejects(call({context: h.context, groupId: "fast"}, h.uid),
      {code: "invalid-argument"});
    assert.equal((await call({context: h.context}, h.uid)).groups.length, 1);
  });

test("real Firestore answers the same group read",
  {skip: !process.env.FIRESTORE_EMULATOR_HOST}, async () => {
    const app = initializeApp({projectId: "demo-catch-group-duties"},
      randomUUID());
    try {
      const h = await harness(getEmulatorFirestore(app));
      await h.guest("Asha", "easy");
      await h.guest("Vikram", "fast");
      await h.assign("easy", "pacer");
      const board = await h.board.get(h.uid, {context: h.context});
      assert.deepEqual(board.groups.map((g) => g.guests.map((x) =>
        x.displayName)), [["Asha"]]);
    } finally {
      await deleteApp(app);
    }
  });
