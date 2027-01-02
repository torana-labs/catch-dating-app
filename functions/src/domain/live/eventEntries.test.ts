import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {HttpsError} from "firebase-functions/v2/https";
import {contractValidator} from
  "../../platform/testing/contractTestValidators";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {manageEventEntryHandler} from "./eventEntries";
import {generateEventSuccessPodsHandler} from
  "./eventSuccess/generateEventSuccessPods";

const validateEventEntryDocument = contractValidator("EventEntryDocument");
const now = Timestamp.fromMillis(Date.UTC(2027, 0, 8, 8));
const start = Timestamp.fromMillis(Date.UTC(2027, 0, 9, 8));
const end = Timestamp.fromMillis(Date.UTC(2027, 0, 10, 8));

interface Guest {
  uid: string;
  /** Booked in the app; everyone else booked on the web. */
  app?: boolean;
  row?: object;
}

function event(guests: Guest[], patch: {event?: object; plan?: object} = {}) {
  const docs: Record<string, object> = {
    "events/event": {organizerId: "org", status: "active", startTime: start,
      endTime: end, eventFormat: {version: 1, activityKind: "openActivity",
        interactionModel: "teamRotations"}, ...patch.event},
    "organizers/org": {hostUserId: "host", hostUserIds: [], hostProfiles: []},
    "eventSuccessPlans/event": {eventId: "event", organizerId: "org",
      status: "setup", selectedModuleIds: ["micro_pods"],
      liveControlRevision: 0, structureConfig: {unitKind: "teams",
        unitSize: 4},
      entry: {kind: "team", minMembers: 2, maxMembers: 4, placeSolo: true},
      ...patch.plan},
  };
  guests.forEach(({uid, app, row}, index) => {
    docs[`eventAttendees/a_${uid}`] = {eventId: "event", organizerId: "org",
      linkedUid: uid, displayName: uid, status: "registered",
      arrivalGroup: null, checkedInAt: null,
      registeredAt: Timestamp.fromMillis(index + 1), ...row};
    if (app) {
      docs[`eventBookings/event_${uid}`] = {eventId: "event", uid,
        status: "signedUp"};
    } else {
      docs[`eventRuntimeParticipants/event_${uid}`] = {eventId: "event", uid,
        accessStatus: "ready", eventAttendeeId: `a_${uid}`,
        runtimeProfile: {displayName: uid, gender: null,
          interestedInGenders: [], relationshipGoal: null, dateOfBirth: null,
          paceBand: null, skillBand: null}};
    }
  });
  const store = new AudienceTestStore(docs as never);
  const request = (uid: string, data: object) =>
    ({auth: {uid, token: {}}, data}) as CallableRequest<unknown>;
  let ids = 0;
  const call = (uid: string, action: string, input: object = {}) =>
    manageEventEntryHandler(request(uid,
      {eventId: "event", action, ...input}), {
      firestore: () => store.asFirestore(), now: () => now,
      newEntryId: () => `Entry${++ids}`, checkRateLimit: async () => undefined,
    });
  return {
    store, call,
    groupOf: async (uid: string) => {
      await generateEventSuccessPodsHandler(request("host",
        {eventId: "event"}), {firestore: () => store.asFirestore(),
        serverTimestamp: () => now as unknown as FirebaseFirestore.FieldValue,
        checkRateLimit: async () => undefined});
      const made = store.docs[`eventSuccessAssignments/event_micro_pods_${uid}`];
      return [uid, ...(made as {peerUids: string[]}).peerUids].sort();
    },
  };
}

const refused = (reason: string) => (error: unknown) =>
  error instanceof HttpsError &&
  (error.details as {reason?: string} | undefined)?.reason === reason;

test("a team of three from the app and a web guest who came alone end up " +
  "together", async () => {
  const day = event([{uid: "asha", app: true}, {uid: "dev", app: true},
    {uid: "mira", app: true}, {uid: "kabir"}]);
  const made = await day.call("asha", "start", {name: " Juniper  Labs "});
  assert.deepEqual(made.mine, {entryId: "Entry1", name: "Juniper Labs",
    memberNames: ["asha"], openPlaces: 3});
  // A link shows the team's name and open places, never who is in it.
  const link = await day.call("dev", "view", {entryId: "Entry1"});
  assert.equal(link.mine, null);
  assert.deepEqual(link.invited,
    {entryId: "Entry1", name: "Juniper Labs", openPlaces: 3});
  await day.call("dev", "join", {entryId: "Entry1"});
  const joined = await day.call("mira", "join", {entryId: "Entry1"});
  assert.deepEqual(joined.mine?.memberNames, ["asha", "dev", "mira"]);
  assert.equal(validateEventEntryDocument(
    day.store.docs["eventEntries/Entry1"]), true);
  assert.deepEqual(await day.groupOf("kabir"),
    ["asha", "dev", "kabir", "mira"]);
});

test("an open event makes teams because its setup says so, never its type",
  async () => {
    const open = {eventFormat: {version: 1, activityKind: "openActivity",
      interactionModel: "openFormat"}};
    const guests = ["asha", "dev", "mira", "kabir"].map((uid) => ({uid}));
    assert.deepEqual(await event(guests, {event: open}).groupOf("asha"),
      ["asha", "dev", "kabir", "mira"]);
    const nobody = {event: open, plan: {entry: undefined,
      structureConfig: {unitKind: "wholeGroup"}}};
    await assert.rejects(event(guests, nobody).groupOf("asha"),
      /does not select an assignment algorithm/u);
  });

test("teams are never split or merged when groups are made", async () => {
  const names = ["a1", "a2", "b1", "b2", "s1", "s2", "s3", "s4"];
  const day = event(names.map((uid, index) => ({uid, app: index % 2 === 0})));
  for (const team of ["a", "b"]) {
    const {mine} = await day.call(`${team}1`, "start");
    await day.call(`${team}2`, "join", {entryId: mine?.entryId});
  }
  const first = await day.groupOf("a1");
  assert.equal(first.length, 4);
  assert.ok(first.includes("a2"));
  assert.ok(!first.includes("b1") && !first.includes("b2"));
});

test("a full team, a second team and a taken name are refused", async () => {
  const day = event(["asha", "dev", "mira"].map((uid) => ({uid})), {plan: {
    entry: {kind: "pair", minMembers: 2, maxMembers: 2, placeSolo: true},
    structureConfig: {unitKind: "pairs", unitSize: 2}}});
  const {mine} = await day.call("asha", "start");
  assert.equal(mine?.name, "Pair 1");
  await day.call("dev", "join", {entryId: "Entry1"});
  assert.equal(day.store.docs["eventEntries/Entry1"].status, "full");
  await assert.rejects(day.call("mira", "join", {entryId: "Entry1"}),
    refused("full"));
  await assert.rejects(day.call("dev", "start"), refused("alreadyIn"));
  await assert.rejects(day.call("mira", "start", {name: "PAIR 1"}),
    refused("nameTaken"));
  assert.equal((await day.call("mira", "start")).mine?.name, "Pair 2");
  // Joining again changes nothing, so a repeated tap is safe.
  assert.equal((await day.call("dev", "join", {entryId: "Entry1"}))
    .mine?.memberNames.length, 2);
});

test("leaving hands the team on, and the last one out closes it", async () => {
  const day = event([{uid: "asha"}, {uid: "dev"}]);
  await day.call("asha", "start");
  await day.call("dev", "join", {entryId: "Entry1"});
  assert.equal((await day.call("asha", "leave")).mine, null);
  const entry = () => day.store.docs["eventEntries/Entry1"];
  assert.equal(entry().captainUid, "dev");
  assert.equal(entry().memberCount, 1);
  await day.call("dev", "leave");
  assert.equal(entry().status, "withdrawn");
  assert.equal((await day.call("asha", "view", {entryId: "Entry1"})).invited,
    null);
  assert.equal((await day.call("dev", "leave")).mine, null);
});

test("a cancelled member frees their place", async () => {
  const day = event(["asha", "dev", "mira"].map((uid) => ({uid})), {plan: {
    entry: {kind: "pair", minMembers: 2, maxMembers: 2, placeSolo: true},
    structureConfig: {unitKind: "pairs", unitSize: 2}}});
  await day.call("asha", "start");
  await day.call("dev", "join", {entryId: "Entry1"});
  day.store.docs["eventAttendees/a_dev"].status = "cancelled";
  const {mine} = await day.call("mira", "join", {entryId: "Entry1"});
  assert.deepEqual(mine?.memberNames, ["asha", "mira"]);
  Object.assign(day.store.docs["eventAttendees/a_dev"],
    {status: "registered", registeredAt: Timestamp.fromMillis(99)});
  assert.equal((await day.call("dev", "view")).mine, null);
});

test("a block refuses in the same words as a closed team", async () => {
  const day = event([{uid: "asha"}, {uid: "dev"}]);
  await day.call("asha", "start");
  const message = async () => {
    try {
      await day.call("dev", "join", {entryId: "Entry1"});
      return null;
    } catch (error) {
      return (error as HttpsError).message;
    }
  };
  day.store.docs["blocks/asha__dev"] = {blockerUserId: "asha",
    blockedUserId: "dev"};
  const blocked = await message();
  delete day.store.docs["blocks/asha__dev"];
  day.store.docs["eventEntries/Entry1"].status = "locked";
  assert.equal(blocked, await message());
  assert.match(blocked ?? "", /isn't taking new people/u);
});

test("only guests with a place can change teams, and only before the event",
  async () => {
    const day = event([{uid: "asha"}, {uid: "wait",
      row: {status: "waitlisted"}}]);
    for (const uid of ["stranger", "wait"]) {
      await assert.rejects(day.call(uid, "start"), refused("noPlace"));
      assert.equal((await day.call(uid, "view")).holdsPlace, false);
    }
    const started = event([{uid: "asha"}], {event: {startTime: now}});
    await assert.rejects(started.call("asha", "start"), refused("closed"));
    assert.equal((await started.call("asha", "view")).open, false);
    const solo = event([{uid: "asha"}], {plan: {entry: undefined}});
    await assert.rejects(solo.call("asha", "start"), refused("notUsed"));
    assert.equal((await solo.call("asha", "view")).kind, "person");
  });

test("a link from another event opens nothing", async () => {
  const day = event([{uid: "asha"}]);
  day.store.docs["eventEntries/other"] = {eventId: "elsewhere",
    organizerId: "org", kind: "team", name: "Rowan", captainUid: null,
    memberCount: 0, seed: null, status: "open", createdAt: now,
    updatedAt: now};
  assert.equal((await day.call("asha", "view", {entryId: "other"})).invited,
    null);
  await assert.rejects(day.call("asha", "join", {entryId: "other"}),
    refused("unavailable"));
});
