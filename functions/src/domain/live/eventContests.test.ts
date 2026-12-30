import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventContestDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {contractValidator} from
  "../../platform/testing/contractTestValidators";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {saveEventContestMarkHandler} from "./eventContestMarks";
import {manageEventContestsHandler, reportEventContestResultHandler} from
  "./eventContests";
import {manageEventEntryHandler} from "./eventEntries";
import {getEventScreenHandler, manageEventScreenLinkHandler} from
  "./eventScreens";
import {seededRecord, seededRecords} from
  "../../platform/testing/storedRecord";

const valid = {
  board: contractValidator("EventContestDocument"),
  entry: contractValidator("EventEntryDocument"),
  mark: contractValidator("EventContestMarkDocument"),
  link: contractValidator("EventScreenLinkDocument"),
  mine: contractValidator("ManageEventEntryCallableResponse"),
  screen: contractValidator("GetEventScreenCallableResponse"),
};
const MINUTE = 60_000;
const START = Date.UTC(2027, 0, 9, 8);
const END = START + 8 * 60 * MINUTE;
type Data = Record<string, unknown>;

const PEOPLE = {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true};
const PAIRS = {kind: "pair", minMembers: 1, maxMembers: 2, placeSolo: true};
const TEAMS = {kind: "team", minMembers: 1, maxMembers: 4, placeSolo: true};
const KNOCKOUT = {kind: "knockout", thirdPlace: false, matchMinutes: 20,
  changeoverMinutes: 5};
const POOLS = {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 1,
  thirdPlace: true, matchMinutes: 20, changeoverMinutes: 5};
const TURNS = {kind: "turns", turnMinutes: 5, changeoverMinutes: 1};
const MATCH = {kind: "match", allowDraw: false};
const JUDGED = {kind: "judged", minimumMark: 1, maximumMark: 10};

function event({players, progression = KNOCKOUT, result = MATCH,
  entry = PEOPLE, courts = 2, groups, docs: extra = {}}: {
  players: number; progression?: object; result?: object; entry?: object;
  courts?: number; groups?: string[][]; docs?: Record<string, Data>;
}) {
  const docs: Record<string, Data> = seededRecords({
    "events/event": {organizerId: "org", status: "active",
      startTime: Timestamp.fromMillis(START), endTime: Timestamp.fromMillis(END),
      eventFormat: {version: 1, activityKind: "openActivity",
        interactionModel: "teamRotations"}},
    "organizers/org": {hostUserId: "host", hostUserIds: [], hostProfiles: []},
    "eventSuccessPlans/event": {eventId: "event", organizerId: "org",
      status: "setup", selectedModuleIds: ["micro_pods"], entry, progression,
      result, structureConfig: {unitKind: "pods", resourceCapacity:
        {concurrentUnits: courts, resourceLabelId: "court",
          seatsPerUnit: null}, unitSize:
        (entry as {maxMembers?: number}).maxMembers ?? 2}},
  });
  for (let index = 0; index < players; index++) {
    docs[`eventAttendees/a${index}`] = seededRecord(`eventAttendees/a${index}`, {eventId: "event", organizerId: "org",
      linkedUid: `p${index}`, displayName: `Player ${index}`,
      status: "registered", arrivalGroup: null, partySize: 1,
      registeredAt: Timestamp.fromMillis(index + 1)});
  }
  groups?.forEach((uids, unitIndex) => uids.forEach((uid) => {
    docs[`eventSuccessAssignments/event_micro_pods_${uid}`] = seededRecord(`eventSuccessAssignments/event_micro_pods_${uid}`, {
      eventId: "event", organizerId: "org", uid, moduleId: "micro_pods",
      unitIndex, peerUids: uids.filter((other) => other !== uid)});
  }));
  for (const judge of ["judge1", "judge2"]) {
    docs[`eventStaffGrants/event__${judge}`] = seededRecord(`eventStaffGrants/event__${judge}`, {eventId: "event",
      organizerId: "org", uid: judge, status: "active", role: "judge",
      permissions: ["scoreContests"],
      expiresAt: Timestamp.fromMillis(END),
      operatorExpiresAt: Timestamp.fromMillis(END)});
  }
  const store = new AudienceTestStore({...docs, ...extra} as never);
  const clock = {now: START - 60 * MINUTE};
  let ids = 0;
  const deps = {
    firestore: () => store.asFirestore(),
    now: () => Timestamp.fromMillis(clock.now),
    newEntryId: () => `entry${++ids}`,
    newToken: () => (++ids).toString(16).padStart(40, "0"),
    checkRateLimit: async () => undefined,
  };
  const request = (uid: string, data: object) => ({auth: {uid, token: {}},
    data: {eventId: "event", ...data}}) as CallableRequest<unknown>;
  const board = () => store.docs["eventContests/event"] as unknown as
    EventContestDocument;
  const sidesOf = (contestId: string): string[] => board().contests
    .find(({id}) => id === contestId)?.sides
    .flatMap(({entryId}) => entryId ?? []) ?? [];
  const checked = <T>(answer: T): T => {
    assert.ok(valid.board(board()), JSON.stringify(valid.board.errors));
    return answer;
  };
  return {
    store, clock, board,
    host: async (action: string, input: {contestId?: string} & Data = {}) =>
      checked(await manageEventContestsHandler(request("host", {action,
        ...input.contestId ? {sideEntryIds: sidesOf(input.contestId)} : {},
        ...input}), deps)),
    player: async (uid: string, contestId: string, scores: number[],
      sideEntryIds = sidesOf(contestId)) =>
      checked(await reportEventContestResultHandler(
        request(uid, {contestId, sideEntryIds, scores}), deps)),
    judge: (uid: string, contestId: string, mark: number, note?: string) =>
      saveEventContestMarkHandler(request(uid, {entryId: sidesOf(contestId)[0],
        mark, ...note === undefined ? {} : {note}}), deps),
    playingAs: async (uid: string) => {
      const answer = await manageEventEntryHandler(
        request(uid, {action: "view"}), deps);
      assert.ok(valid.mine(answer), JSON.stringify(valid.mine.errors));
      return answer.playing;
    },
    screenLink: async (action: string, uid = "host") =>
      (await manageEventScreenLinkHandler(request(uid, {action}), deps)).token,
    screen: async (token: string | null) => {
      const answer = await getEventScreenHandler(
        {data: {eventId: "event", token}} as CallableRequest<unknown>, deps);
      assert.ok(valid.screen(answer), JSON.stringify(valid.screen.errors));
      return answer;
    },
    sidesOf,
    contest: (id: string) => {
      const found = board().contests.find((contest) => contest.id === id);
      assert.ok(found, id);
      return found;
    },
    nameOf: (entryId: string | null) => board().entries
      .find((entry) => entry.entryId === entryId)?.name,
  };
}

const refused = (reason: string) => (error: unknown) =>
  error instanceof HttpsError &&
  (error.details as {reason?: string} | undefined)?.reason === reason;
const denied = (error: unknown) =>
  error instanceof HttpsError && error.code === "permission-denied";

test("a guest learns who they play as, once the matches are shown",
  async () => {
    const alone = event({players: 3});
    await alone.host("draw");
    assert.deepEqual(await alone.playingAs("p1"), []);
    await alone.host("show");
    const [mine] = await alone.playingAs("p1");
    assert.deepEqual([mine.name, mine.memberNames], ["Player 1", ["Player 1"]]);
    assert.equal(alone.nameOf(mine.entryId), "Player 1");
    assert.deepEqual(await alone.playingAs("nobody"), []);

    // Someone placed in a pair by the draw sees it too, and who with.
    const pairs = event({players: 4, entry: PAIRS,
      groups: [["p0", "p3"], ["p1", "p2"]]});
    await pairs.host("draw");
    await pairs.host("show");
    const [pair] = await pairs.playingAs("p3");
    assert.deepEqual([...pair.memberNames].sort(), ["Player 0", "Player 3"]);
    assert.deepEqual(await pairs.playingAs("p0"), [pair]);
    assert.notEqual((await pairs.playingAs("p1"))[0].entryId, pair.entryId);
  });

test("the big screen opens from a link the host can turn off", async () => {
  const day = event({players: 2, docs: {}});
  assert.equal(await day.screenLink("view"), null);
  const token = await day.screenLink("turnOn");
  assert.ok(valid.link(day.store.docs["eventScreenLinks/event"]));
  assert.equal(await day.screenLink("turnOn"), token);
  assert.equal(await day.screenLink("view"), token);
  await assert.rejects(day.screenLink("turnOn", "p0"), denied);
  await day.host("draw");
  assert.equal((await day.screen(token)).board, null);
  await day.host("show");
  day.clock.now = START;
  await day.player("p0", "knockout-0-0", [11, 5]);
  // One side's score stays between the players and the host.
  const {board} = await day.screen(token);
  assert.deepEqual(board?.contests[0].reports, []);
  assert.equal(board?.contests[0].scores, null);
  await day.player("p1", "knockout-0-0", [11, 5]);
  assert.deepEqual((await day.screen(token)).board?.contests[0].scores,
    [11, 5]);

  const gone = (error: unknown) =>
    error instanceof HttpsError && error.code === "not-found";
  await assert.rejects(day.screen("0".repeat(40)), gone);
  assert.equal(await day.screenLink("turnOff"), null);
  await assert.rejects(day.screen(token), gone);
  const fresh = await day.screenLink("turnOn");
  assert.notEqual(fresh, token);
  await assert.rejects(day.screen(token), gone);
});

test("the big screen shows places after the reveal, never marks", async () => {
  const day = event({players: 2, progression: TURNS, result: JUDGED});
  const token = await day.screenLink("turnOn");
  await day.host("draw");
  day.clock.now = END - 11 * MINUTE;
  await day.host("call", {contestId: "turn-0"});
  await day.judge("judge1", "turn-0", 7);
  await day.host("call", {contestId: "turn-1"});
  await day.judge("judge1", "turn-1", 9);
  assert.deepEqual((await day.screen(token)).board?.placings, []);
  await day.host("reveal");
  const {board} = await day.screen(token);
  assert.deepEqual(board?.placings.map(({entryId, place}) =>
    [day.nameOf(entryId), place]), [["Player 1", 1], ["Player 0", 2]]);
  assert.ok(board?.contests.every(({scores}) => scores === null));
});

test("players score their own matches and the bracket moves on", async () => {
  const day = event({players: 4});
  assert.deepEqual(await day.host("draw"),
    {eventId: "event", revision: 1, minutesOver: 0, leftOut: 0});
  assert.deepEqual(day.board().entries.map(({name}) => name),
    ["Player 0", "Player 1", "Player 2", "Player 3"]);
  // Guests can't trace an entry to an account, or score before it is shown.
  assert.ok(!JSON.stringify(day.board()).includes("p0"));
  const alone = day.store.docs[
    `eventEntries/${day.board().entries[0].entryId}`] as Data;
  assert.ok(valid.entry(alone), JSON.stringify(valid.entry.errors));
  assert.deepEqual([alone.kind, alone.captainUid], ["person", "p0"]);
  await assert.rejects(day.player("p0", "knockout-0-0", [11, 5]), denied);
  await day.host("show");

  day.clock.now = START;
  await day.host("call", {contestId: "knockout-0-0"});
  await day.host("call", {contestId: "knockout-0-1"});
  assert.deepEqual(day.board().contests.map(({status, resourceUnitId}) =>
    [status, resourceUnitId]), [["called", "court-1"], ["called", "court-2"],
    ["waiting", "court-1"]]);
  const names = day.contest("knockout-0-0").sides
    .map(({entryId}) => day.nameOf(entryId));
  assert.deepEqual(names, ["Player 0", "Player 3"]);

  day.clock.now = START + 12 * MINUTE;
  await assert.rejects(day.player("p1", "knockout-0-0", [11, 5]), denied);
  await day.player("p0", "knockout-0-0", [11, 5]);
  assert.equal(day.contest("knockout-0-0").status, "reported");
  assert.equal(day.contest("knockout-1-0").status, "waiting");
  // The other side entering the same score agrees with it.
  await day.player("p3", "knockout-0-0", [11, 5]);
  assert.equal(day.contest("knockout-0-0").status, "final");
  assert.equal(day.contest("knockout-0-0").endsAtMillis,
    START + 12 * MINUTE);

  // Two different scores wait for the host.
  await day.player("p1", "knockout-0-1", [11, 9]);
  await day.player("p2", "knockout-0-1", [9, 11]);
  assert.equal(day.contest("knockout-0-1").status, "disputed");
  assert.equal(day.contest("knockout-0-1").reports.length, 2);
  await day.host("record", {contestId: "knockout-0-1", scores: [9, 11]});
  assert.deepEqual(day.contest("knockout-1-0").sides
    .map(({entryId}) => day.nameOf(entryId)), ["Player 0", "Player 2"]);

  await day.host("call", {contestId: "knockout-1-0"});
  // A pair of semi-finals can't be rewritten once the final has begun.
  await assert.rejects(day.host("record",
    {contestId: "knockout-0-0", scores: [5, 11]}), refused("resultMismatch"));
  await day.host("record", {contestId: "knockout-0-0", scores: [11, 6]});
  await assert.rejects(day.player("p0", "knockout-1-0", [7, 7]),
    refused("needsWinner"));
  await day.host("record", {contestId: "knockout-1-0", scores: [11, 8]});
  assert.deepEqual(day.board().placings.map(({entryId, place}) =>
    [day.nameOf(entryId), place]),
  [["Player 0", 1], ["Player 2", 2], ["Player 3", 3], ["Player 1", 3]]);
  await assert.rejects(day.player("p0", "knockout-1-0", [11, 3]),
    refused("final"));
});

test("one person can't be on two courts, nor two matches on one", async () => {
  const day = event({players: 4, progression: {kind: "pools", poolSize: 4,
    matchMinutes: 20, changeoverMinutes: 5}});
  await day.host("draw");
  day.clock.now = START;
  const [first] = day.board().contests;
  await day.host("call", {contestId: first.id});
  const busy = new Set(first.sides.map(({entryId}) => entryId));
  const clash = day.board().contests.find(({id, sides}) => id !== first.id &&
    sides.some(({entryId}) => busy.has(entryId)))!;
  const apart = day.board().contests.find(({sides}) =>
    sides.every(({entryId}) => !busy.has(entryId)))!;
  await assert.rejects(day.host("call", {contestId: clash.id}),
    refused("stillPlaying"));
  await assert.rejects(day.host("call",
    {contestId: apart.id, resourceUnitId: first.resourceUnitId}),
  refused("courtBusy"));
  await assert.rejects(day.host("draw"), refused("begun"));
});

test("a no-show sends the other side through until its next match begins",
  async () => {
    const day = event({players: 4});
    await day.host("draw");
    day.clock.now = START;
    await day.host("call", {contestId: "knockout-0-0"});
    const [, absent] = day.contest("knockout-0-0").sides;
    await day.host("withdraw", {entryId: absent.entryId});
    assert.equal(day.contest("knockout-0-0").status, "walkover");
    await day.host("restore", {entryId: absent.entryId});
    assert.equal(day.contest("knockout-0-0").status, "scheduled");

    await day.host("withdraw", {entryId: absent.entryId});
    await day.host("record", {contestId: "knockout-0-1", scores: [4, 2]});
    await day.host("call", {contestId: "knockout-1-0"});
    await assert.rejects(day.host("restore", {entryId: absent.entryId}),
      refused("resultMismatch"));
  });

test("nothing starts before the time guests were given, until the host " +
  "brings the day forward", async () => {
  const day = event({players: 4, courts: 1});
  await day.host("draw");
  const given = day.contest("knockout-0-1").startsAtMillis;
  assert.equal(given, START + 25 * MINUTE);
  day.clock.now = START;
  await day.host("call", {contestId: "knockout-0-0"});
  day.clock.now = START + 5 * MINUTE;
  await day.host("record", {contestId: "knockout-0-0", scores: [11, 0]});
  assert.equal(day.contest("knockout-0-1").startsAtMillis, given);
  await day.host("bringForward");
  assert.equal(day.contest("knockout-0-1").startsAtMillis,
    START + 10 * MINUTE);
  await day.host("move", {contestId: "knockout-0-1",
    startsAtMillis: START + 60 * MINUTE, resourceUnitId: "court-1"});
  assert.equal(day.contest("knockout-0-1").startsAtMillis,
    START + 60 * MINUTE);
  assert.equal(day.contest("knockout-1-0").startsAtMillis,
    START + 85 * MINUTE);
});

test("pairs keep the entry they signed up with, and new ones get a record",
  async () => {
    const day = event({players: 5, entry: PAIRS,
      groups: [["p0", "p1"], ["p2", "p3"]], docs: seededRecords({
        "eventEntries/juniper": {eventId: "event", organizerId: "org",
          kind: "pair", name: "Juniper", captainUid: "p1", memberCount: 1,
          seed: null, status: "open", createdAt: Timestamp.fromMillis(1),
          updatedAt: Timestamp.fromMillis(1)},
      })});
    (day.store.docs["eventAttendees/a1"] as Data).arrivalGroup = "juniper";
    assert.equal((await day.host("draw")).leftOut, 1);
    assert.deepEqual(day.board().entries, [
      {entryId: "juniper", name: "Juniper", withdrawn: false},
      {entryId: "entry1", name: "Pair 1", withdrawn: false}]);
    for (const id of ["juniper", "entry1"]) {
      const entry = day.store.docs[`eventEntries/${id}`] as Data;
      assert.ok(valid.entry(entry), JSON.stringify(valid.entry.errors));
      assert.equal(entry.status, "locked");
      assert.equal(entry.memberCount, 2);
    }
    assert.deepEqual(["juniper", "entry1"].map((id) =>
      (day.store.docs[`eventEntries/${id}`] as Data).attendeeIds),
    [["a0", "a1"], ["a2", "a3"]]);
    // Who came with whom stays what the guests said.
    assert.equal((day.store.docs["eventAttendees/a2"] as Data).arrivalGroup,
      null);
    // Drawing again keeps every entry, in the order the host asks for.
    await day.host("draw", {entryIds: ["entry1", "juniper"]});
    assert.deepEqual(day.board().entries.map(({entryId}) => entryId),
      ["entry1", "juniper"]);
    await assert.rejects(day.host("draw", {entryIds: ["juniper"]}),
      refused("entriesChanged"));
    // Either partner can enter the score.
    await day.host("show");
    await assert.rejects(day.player("p0", "knockout-0-0", [3, 11]),
      refused("notBegun"));
    day.clock.now = START;
    await day.player("p0", "knockout-0-0", [3, 11]);
    await day.player("p2", "knockout-0-0", [3, 11]);
    assert.equal(day.contest("knockout-0-0").status, "final");
  });

test("pairs must be made before they are drawn", async () => {
  const day = event({players: 4, entry: PAIRS});
  await assert.rejects(day.host("draw"), refused("noGroups"));
});

test("judges mark turns in private until the host reveals them", async () => {
  const day = event({players: 6, entry: TEAMS, progression: TURNS,
    result: JUDGED, groups: [["p0", "p1"], ["p2", "p3"], ["p4", "p5"]]});
  await day.host("draw");
  // Three turns of five minutes, a minute apart, end when the event does.
  assert.equal(day.board().startsAtMillis, END - 17 * MINUTE);
  assert.equal(day.board().endsAtMillis, END);
  await assert.rejects(day.judge("judge1", "turn-0", 8), refused("notBegun"));
  day.clock.now = END - 17 * MINUTE;
  await day.host("call", {contestId: "turn-0"});
  await day.judge("judge1", "turn-0", 8, "Clear demo.");
  await day.judge("judge2", "turn-0", 9);
  await assert.rejects(day.judge("p0", "turn-0", 10), denied);
  await assert.rejects(day.judge("judge1", "turn-0", 11),
    refused("markRange"));
  // Calling the next team ends the turn before it; late marks still count.
  await day.host("call", {contestId: "turn-1"});
  assert.equal(day.contest("turn-0").status, "reported");
  await day.judge("judge1", "turn-0", 7);
  const saved = day.store.docs[
    `eventContestMarks/event__${day.sidesOf("turn-0")[0]}__judge1`];
  assert.ok(valid.mark(saved), JSON.stringify(valid.mark.errors));
  await day.judge("judge1", "turn-1", 9.5);
  assert.ok(day.board().contests.every(({scores}) => scores === null));
  assert.deepEqual(day.board().placings, []);

  await assert.rejects(day.host("reveal"), refused("marksMissing"));
  await day.host("reveal", {withoutAllMarks: true});
  assert.deepEqual(day.board().contests.map(({scores}) => scores),
    [[8], [9.5], null]);
  assert.deepEqual(day.board().placings.map(({entryId, place}) =>
    [day.nameOf(entryId), place]), [["Team 2", 1], ["Team 1", 2]]);
  await assert.rejects(day.judge("judge1", "turn-1", 2), refused("revealed"));
});

test("nothing a guest can change lets them score for the other side",
  async () => {
    const day = event({players: 4, entry: PAIRS,
      groups: [["p0", "p1"], ["p2", "p3"]]});
    await day.host("draw");
    await day.host("show");
    day.clock.now = START;
    await day.player("p0", "knockout-0-0", [11, 0]);
    // A team name typed at the door lands in this field.
    (day.store.docs["eventAttendees/a0"] as Data).arrivalGroup =
      day.sidesOf("knockout-0-0")[1];
    await day.player("p0", "knockout-0-0", [11, 0]);
    assert.equal(day.contest("knockout-0-0").status, "reported");
    await day.player("p3", "knockout-0-0", [11, 0]);
    assert.equal(day.contest("knockout-0-0").status, "final");
  });

test("a redraw keeps marks with the people they were for", async () => {
  const day = event({players: 2, progression: TURNS, result: JUDGED});
  await day.host("draw");
  const [first, second] = day.board().entries.map(({entryId}) => entryId);
  await day.host("call", {contestId: "turn-0"});
  await day.judge("judge1", "turn-0", 10);
  await day.host("reopen", {contestId: "turn-0"});
  await day.host("draw", {entryIds: [second, first]});
  await day.host("call", {contestId: "turn-0"});
  await assert.rejects(day.host("reveal"), refused("marksMissing"));
  await day.host("reveal", {withoutAllMarks: true});
  assert.deepEqual(day.board().placings, [{entryId: first, place: 1}]);
});

test("moving the event moves the next draw, and changing its setup can't " +
  "lose a score", async () => {
  const day = event({players: 4});
  await day.host("draw");
  (day.store.docs["events/event"] as Data).startTime =
    Timestamp.fromMillis(START - 30 * MINUTE);
  await day.host("draw");
  assert.equal(day.board().startsAtMillis, START - 30 * MINUTE);
  day.clock.now = START;
  await day.host("record", {contestId: "knockout-0-0", scores: [11, 5]});
  Object.assign(day.store.docs["eventSuccessPlans/event"] as Data,
    {progression: {kind: "pools", poolSize: 4, matchMinutes: 20,
      changeoverMinutes: 5}});
  await day.host("bringForward");
  assert.deepEqual(day.contest("knockout-0-0").scores, [11, 5]);
});

test("two no-shows in one match can come back in either order", async () => {
  const day = event({players: 4});
  await day.host("draw");
  day.clock.now = START;
  await day.host("record", {contestId: "knockout-0-1", scores: [11, 5]});
  const [a, b] = day.sidesOf("knockout-0-0");
  await day.host("withdraw", {entryId: a});
  await day.host("withdraw", {entryId: b});
  assert.equal(day.contest("knockout-1-0").status, "walkover");
  assert.equal(day.board().placings.filter(({place}) => place === 1).length, 1);
  await day.host("restore", {entryId: a});
  assert.equal(day.contest("knockout-1-0").status, "scheduled");
  await day.host("restore", {entryId: b});
  assert.equal(day.contest("knockout-0-0").status, "scheduled");
});

test("a score meant for another match is refused", async () => {
  const day = event({players: 4});
  await day.host("draw");
  const seen = day.sidesOf("knockout-0-0");
  const order = day.board().entries.map(({entryId}) => entryId);
  await day.host("draw", {entryIds: [order[1], order[0], ...order.slice(2)]});
  day.clock.now = START;
  for (const sideEntryIds of [seen, undefined]) {
    await assert.rejects(day.host("record", {contestId: "knockout-0-0",
      scores: [11, 5], sideEntryIds}), refused("changed"));
  }
});

test("a pair with too many people is refused, and one person has one place",
  async () => {
    const docs = seededRecords({"eventAttendees/a0b": {eventId: "event",
      organizerId: "org", linkedUid: "p0", displayName: "Player 0",
      status: "registered", arrivalGroup: null, partySize: 1,
      registeredAt: Timestamp.fromMillis(99)}});
    const day = event({players: 4, docs});
    await day.host("draw");
    assert.equal(day.board().entries.length, 4);
    const pairs = event({players: 4, entry: PAIRS,
      groups: [["p0", "p1"], ["p2", "p3"]]});
    (pairs.store.docs["eventAttendees/a0"] as Data).partySize = 2;
    await assert.rejects(pairs.host("draw"), refused("entryTooBig"));
  });

test("the last stage turn can be finished", async () => {
  const day = event({players: 1, progression: TURNS, result: {kind: "none"}});
  await day.host("draw");
  await assert.rejects(day.host("finish", {contestId: "turn-0"}),
    refused("notOnStage"));
  await day.host("call", {contestId: "turn-0"});
  day.clock.now += 4 * MINUTE;
  await day.host("finish", {contestId: "turn-0"});
  assert.equal(day.contest("turn-0").status, "reported");
  assert.equal(day.contest("turn-0").endsAtMillis, day.clock.now);
});

test("only the event's hosts can run it, and only when it has matches",
  async () => {
    const day = event({players: 4});
    await assert.rejects(day.host("show"), refused("notDrawn"));
    await assert.rejects(manageEventContestsHandler({auth: {uid: "p0",
      token: {}}, data: {eventId: "event", action: "draw"}} as never, {
      firestore: () => day.store.asFirestore(), now: () => Timestamp.now(),
      newEntryId: () => "x", checkRateLimit: async () => undefined}), denied);
    const rounds = event({players: 4, progression: {kind: "rounds"},
      result: {kind: "none"}});
    await assert.rejects(rounds.host("draw"), refused("noMatches"));
  });

test("whole events end with one winner, whoever leaves or disagrees",
  async () => {
    const shapes: Array<[number, object, number]> = [
      [2, KNOCKOUT, 1], [5, KNOCKOUT, 2], [13, {...KNOCKOUT,
        thirdPlace: true}, 3], [8, POOLS, 2], [11, POOLS, 3], [16, POOLS, 4],
    ];
    for (const [players, progression, courts] of shapes) {
      for (let seed = 1; seed <= 3; seed++) {
        const label = `${players} players, seed ${seed}`;
        let state = players * 1000 + seed;
        const roll = (below: number) => {
          state = (state * 1103515245 + 12345) % 2147483648;
          return Math.floor(state / 2147483648 * below);
        };
        const day = event({players, progression, courts});
        await day.host("draw");
        await day.host("show");
        day.clock.now = START;
        let left = 0;
        for (let step = 0; ; step++) {
          assert.ok(step < 400, label);
          const {contests, entries} = day.board();
          const called = contests.filter(({status}) => status === "called");
          const next = contests.filter(({status}) => status === "scheduled")
            .sort((a, b) => a.startsAtMillis! - b.startsAtMillis!)[0];
          if (called.length === 0 && next === undefined) break;
          if (roll(15) === 0 && left < players - 2) {
            const staying = entries.filter(({withdrawn}) => !withdrawn);
            await day.host("withdraw",
              {entryId: staying[roll(staying.length)].entryId});
            left++;
          } else if (next && (called.length === 0 || roll(2) === 0) &&
              !called.some(({resourceUnitId, sides}) =>
                resourceUnitId === next.resourceUnitId ||
                sides.some(({entryId}) => next.sides.some((side) =>
                  side.entryId === entryId)))) {
            day.clock.now = Math.max(day.clock.now, next.startsAtMillis!);
            await day.host("call", {contestId: next.id});
          } else {
            const match = called[0];
            day.clock.now += (3 + roll(25)) * MINUTE;
            const scores = roll(2) ? [11, roll(10)] : [roll(10), 11];
            const uids = match.sides.map(({entryId}) =>
              `p${day.nameOf(entryId)!.split(" ")[1]}`);
            await day.player(uids[0], match.id, scores);
            await day.player(uids[1], match.id,
              roll(5) === 0 ? [scores[1], scores[0]] : scores);
            if (day.contest(match.id).status === "disputed") {
              await day.host("record", {contestId: match.id, scores});
            }
          }
          assertNobodyIsInTwoPlaces(day.board(), label);
        }
        assert.ok(day.board().contests.every(({status}) =>
          ["final", "walkover", "cancelled"].includes(status)), label);
        assert.equal(day.board().placings.filter(({place}) => place === 1)
          .length, 1, label);
      }
    }
  });

function assertNobodyIsInTwoPlaces(
  {contests}: EventContestDocument, label: string
): void {
  const timed = contests.filter(({startsAtMillis}) => startsAtMillis !== null);
  for (const [index, a] of timed.entries()) {
    for (const b of timed.slice(index + 1)) {
      const together = a.startsAtMillis! < b.endsAtMillis! &&
        b.startsAtMillis! < a.endsAtMillis!;
      const shared = a.resourceUnitId === b.resourceUnitId ||
        a.sides.some(({entryId}) => entryId !== null &&
          b.sides.some((side) => side.entryId === entryId));
      assert.ok(!together || !shared, `${label}: ${a.id} and ${b.id}`);
    }
  }
}
