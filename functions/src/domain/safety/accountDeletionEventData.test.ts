import assert from "node:assert/strict";
import test from "node:test";
import {requestViewEventsForParticipation} from
  "../../surfaces/host/hostReadModels/requestViewTriggers";
import {outcomeUnitId, pairLabelWithoutAccount, playerUnitId,
  removeNameFromContests} from
  "./accountDeletionEventData";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {personEntryId} from "../live/eventSuccess/contestStore";
import {deleteRunnerOneWith, type FakeDocumentData} from
  "./accountDeletionTestHarness";
import {syncOrganizerFollowerStatsHandler} from
  "../organizers/syncOrganizerFollowerStats";
import {accountDeletionContextSteps} from "../../entries/safety/wiring/accountDeletion";

const deleteRunnerOne = (seed: Record<string, FakeDocumentData>) =>
  deleteRunnerOneWith(seed, accountDeletionContextSteps);

// One test per collection of #2468 group 1 (guest event and dating data).
// runner-1 is the deleted account; runner-2 and runner-3 are other guests.

const deletes = (harness: Awaited<ReturnType<typeof deleteRunnerOne>>,
  path: string) => harness.deletedPublicDocs.includes(path);
const updatesOf = (harness: Awaited<ReturnType<typeof deleteRunnerOne>>,
  path: string) => harness.updateWrites.filter((write) => write.path === path)
  .map((write) => write.data);

test("deletion erases the account's meeting history and its entry in the " +
  "histories of guests it met", async () => {
  const harness = await deleteRunnerOne({
    "organizerMeetingHistory/club-1_runner-1": {organizerId: "club-1",
      uid: "runner-1", peers: {"runner-2": {meetings: 1, lastMetAtMs: 5}}},
    "organizerMeetingHistory/club-1_runner-2": {organizerId: "club-1",
      uid: "runner-2", peers: {"runner-1": {meetings: 1, lastMetAtMs: 5},
        "runner-3": {meetings: 2, lastMetAtMs: 5}}},
    "organizerMeetingHistory/club-1_runner-3": {organizerId: "club-1",
      uid: "runner-3", peers: {"runner-2": {meetings: 2, lastMetAtMs: 5}}},
  });
  assert.ok(deletes(harness, "organizerMeetingHistory/club-1_runner-1"));
  assert.deepEqual(updatesOf(harness,
    "organizerMeetingHistory/club-1_runner-2"),
  [{peers: {"runner-3": {meetings: 2, lastMetAtMs: 5}}}]);
  assert.deepEqual(updatesOf(harness,
    "organizerMeetingHistory/club-1_runner-3"), []);
  assert.ok(!deletes(harness, "organizerMeetingHistory/club-1_runner-2"));
});

test("deletion keeps a player's court points without their name or account " +
  "in both saved results", async () => {
  const player = (uid: string, unitLabel: string, score: number) =>
    ({unitId: playerUnitId(uid), unitLabel, score});
  const rounds = [
    {roundIndex: 0, entries: [player("runner-1", "Asha", 11),
      player("runner-2", "Ravi", 7)]},
    {roundIndex: 1, entries: [player("runner-1", "Asha", 5)]},
  ];
  const harness = await deleteRunnerOne({
    "eventSuccessAssignments/event1_guided_rotations_runner-1": {
      eventId: "event1", uid: "runner-1", moduleId: "guided_rotations",
      peerUids: ["runner-2"], rotationSlots: [{roundIndex: 0,
        peerUid: "runner-2", slotId: "round-0-unit-0-a"}]},
    "eventSuccessUnitOutcomes/event1": {eventId: "event1",
      unitOutcome: "score", rounds},
    "eventSuccessStandings/event1": {eventId: "event1",
      unitOutcome: "score", rounds, entries: rounds[0].entries},
  });
  const [outcomes] = updatesOf(harness, "eventSuccessUnitOutcomes/event1");
  const [standings] = updatesOf(harness, "eventSuccessStandings/event1");
  for (const saved of [outcomes, standings]) {
    assert.doesNotMatch(JSON.stringify(saved), /runner-1|Asha/);
    const kept = (saved.rounds as typeof rounds).map((round) =>
      round.entries[0]);
    assert.deepEqual(kept.map((entry) => [entry.unitLabel, entry.score]),
      [["Deleted user", 11], ["Deleted user", 5]]);
    // One id across rounds and records, so the total still adds up.
    assert.equal(kept[0].unitId, kept[1].unitId);
    assert.deepEqual((saved.rounds as typeof rounds)[0].entries[1],
      player("runner-2", "Ravi", 7));
  }
  assert.deepEqual((standings.entries as typeof rounds[0]["entries"])[0],
    (outcomes.rounds as typeof rounds)[0].entries[0]);
  assert.equal("entries" in outcomes, false);
});

test("deletion clears the account from entries and results, and erases the " +
  "marks it gave", async () => {
  const harness = await deleteRunnerOne({
    "eventEntries/solo": {eventId: "event1", kind: "person", name: "Asha",
      captainUid: "runner-1"},
    "eventEntries/team": {eventId: "event1", kind: "team", name: "Juniper",
      captainUid: "runner-1"},
    "eventEntries/other": {eventId: "event1", kind: "person", name: "Ravi",
      captainUid: "runner-2"},
    "eventContestMarks/one_runner-1": {eventId: "event1",
      scorerUid: "runner-1", mark: 8, note: "Clear demo."},
    "eventContestMarks/one_runner-2": {eventId: "event1",
      scorerUid: "runner-2", mark: 6, note: null},
  });
  assert.deepEqual(updatesOf(harness, "eventEntries/solo"),
    [{captainUid: null, name: "Deleted user"}]);
  assert.deepEqual(updatesOf(harness, "eventEntries/team"),
    [{captainUid: null}]);
  assert.deepEqual(updatesOf(harness, "eventEntries/other"), []);
  assert.ok(deletes(harness, "eventContestMarks/one_runner-1"));
  assert.ok(!deletes(harness, "eventContestMarks/one_runner-2"));
});

test("deletion renames the account's half of rank pair labels after the " +
  "main writes", async () => {
  const slot = (peerUid: string) => ({roundIndex: 0, peerUid,
    slotId: "round-0-unit-0-a"});
  const harness = await deleteRunnerOne({
    "eventSuccessAssignments/event1_guided_rotations_runner-1": {
      eventId: "event1", uid: "runner-1", moduleId: "guided_rotations",
      peerUids: ["runner-2"], rotationSlots: [slot("runner-2")]},
    "eventSuccessStandings/event1": {eventId: "event1",
      unitOutcome: "rank", rounds: [{roundIndex: 0, entries: [
        {unitId: "round_0_round-0-unit-0-a", unitLabel: "Asha + Ravi"},
        {unitId: "round_0_round-0-unit-1-a", unitLabel: "Mira + Dev"},
      ]}], entries: [
        {unitId: "round_0_round-0-unit-0-a", unitLabel: "Asha + Ravi"}]},
  });
  const [standings] = updatesOf(harness, "eventSuccessStandings/event1");
  // runner-1 sorts before runner-2, so it is the first name.
  assert.deepEqual(standings.entries,
    [{unitId: "round_0_round-0-unit-0-a", unitLabel: "Deleted user + Ravi"}]);
  assert.deepEqual((standings.rounds as Array<{entries: unknown}>)[0].entries,
    [{unitId: "round_0_round-0-unit-0-a", unitLabel: "Deleted user + Ravi"},
      {unitId: "round_0_round-0-unit-1-a", unitLabel: "Mira + Dev"}]);
  // The rename is the last commit, after the assignments are cleaned.
  const batches = harness.committedBatches;
  assert.deepEqual(batches[batches.length - 1],
    ["eventSuccessStandings/event1"]);
  assert.equal(pairLabelWithoutAccount("Asha", 0), "Deleted user");
  assert.equal(outcomeUnitId("round_0_a b/c"), "round_0_a_b_c");
  assert.equal(outcomeUnitId(""), "unit");
  assert.equal(outcomeUnitId("x".repeat(130)).length, 120);
});

test("deletion erases the account's assignments and every peer slot that " +
  "pairs a guest with it", async () => {
  const harness = await deleteRunnerOne({
    "eventSuccessAssignments/event1_guided_rotations_runner-1": {
      eventId: "event1", uid: "runner-1", moduleId: "guided_rotations",
      peerUids: ["runner-2"], rotationSlots: [{roundIndex: 0,
        peerUid: "runner-2"}]},
    "eventSuccessAssignments/event1_guided_rotations_runner-2": {
      eventId: "event1", uid: "runner-2", moduleId: "guided_rotations",
      peerUids: ["runner-1", "runner-3"], rotationSlots: [
        {roundIndex: 0, peerUid: "runner-1"},
        {roundIndex: 1, peerUid: "runner-3"},
        {roundIndex: 2, peerUid: "runner-3", partnerUid: "runner-3",
          opponentUids: ["runner-1", "runner-4"]},
      ], groupRotationSlots: [{roundIndex: 3,
        peerUids: ["runner-1", "runner-3"]}]},
    "eventSuccessAssignments/event1_guided_rotations_runner-3": {
      eventId: "event1", uid: "runner-3", moduleId: "guided_rotations",
      peerUids: ["runner-2"], rotationSlots: []},
  });
  assert.ok(deletes(harness,
    "eventSuccessAssignments/event1_guided_rotations_runner-1"));
  assert.deepEqual(updatesOf(harness,
    "eventSuccessAssignments/event1_guided_rotations_runner-2"), [{
    peerUids: ["runner-3"],
    rotationSlots: [{roundIndex: 1, peerUid: "runner-3"}],
    groupRotationSlots: [{roundIndex: 3, peerUids: ["runner-3"]}],
  }]);
  assert.deepEqual(updatesOf(harness,
    "eventSuccessAssignments/event1_guided_rotations_runner-3"), []);
});

test("deletion erases the account's assignment drafts and its slots in " +
  "peers' drafts", async () => {
  const harness = await deleteRunnerOne({
    "eventSuccessAssignmentDrafts/event1_guided_rotations_runner-1": {
      eventId: "event1", uid: "runner-1", roundIndex: 1,
      assignment: {uid: "runner-1", peerUids: ["runner-2"]}},
    "eventSuccessAssignmentDrafts/event1_guided_rotations_runner-2": {
      eventId: "event1", uid: "runner-2", roundIndex: 1,
      assignment: {uid: "runner-2", label: "Round 2",
        peerUids: ["runner-1"], rotationSlots: [{roundIndex: 1,
          peerUid: "runner-1"}]}},
  });
  assert.ok(deletes(harness,
    "eventSuccessAssignmentDrafts/event1_guided_rotations_runner-1"));
  assert.deepEqual(updatesOf(harness,
    "eventSuccessAssignmentDrafts/event1_guided_rotations_runner-2"), [{
    assignment: {uid: "runner-2", label: "Round 2", peerUids: [],
      rotationSlots: []},
  }]);
});

test("deletion drops Host plan constraints and overrides naming the account",
  async () => {
    const harness = await deleteRunnerOne({
      "eventBookings/event1_runner-1": {eventId: "event1", uid: "runner-1",
        status: "deleted"},
      "eventSuccessPlans/event1": {eventId: "event1", affinityConstraints: [
        {aUid: "runner-1", bUid: "runner-2", kind: "together"},
        {aUid: "runner-2", bUid: "runner-3", kind: "apart"},
      ], spatialOverrides: [
        {uid: "runner-3", targetPeerUid: "runner-1"},
        {uid: "runner-2", targetPeerUid: "runner-3"},
      ]},
      "eventSuccessPlans/event2": {eventId: "event2", affinityConstraints: [
        {aUid: "runner-2", bUid: "runner-3", kind: "apart"}]},
    });
    assert.deepEqual(updatesOf(harness, "eventSuccessPlans/event1"), [{
      affinityConstraints: [{aUid: "runner-2", bUid: "runner-3",
        kind: "apart"}],
      spatialOverrides: [{uid: "runner-2", targetPeerUid: "runner-3"}],
    }]);
    assert.deepEqual(updatesOf(harness, "eventSuccessPlans/event2"), []);
    assert.ok(!deletes(harness, "eventSuccessPlans/event1"));
  });

test("deletion erases First Hello missions on either side of the account",
  async () => {
    const harness = await deleteRunnerOne({
      "eventSuccessArrivalMissions/event1_runner-1": {eventId: "event1",
        observerUid: "runner-1", targetUid: "runner-2"},
      "eventSuccessArrivalMissions/event1_runner-3": {eventId: "event1",
        observerUid: "runner-3", targetUid: "runner-1"},
      "eventSuccessArrivalMissions/event1_runner-2": {eventId: "event1",
        observerUid: "runner-2", targetUid: "runner-3"},
    });
    assert.ok(deletes(harness, "eventSuccessArrivalMissions/event1_runner-1"));
    assert.ok(deletes(harness, "eventSuccessArrivalMissions/event1_runner-3"));
    assert.ok(!deletes(harness,
      "eventSuccessArrivalMissions/event1_runner-2"));
  });

test("deletion erases wingman requests made by or about the account",
  async () => {
    const harness = await deleteRunnerOne({
      "eventSuccessWingmanRequests/event1_runner-1": {eventId: "event1",
        requesterUid: "runner-1", targetUid: "runner-2"},
      "eventSuccessWingmanRequests/event1_runner-3": {eventId: "event1",
        requesterUid: "runner-3", targetUid: "runner-1"},
      "eventSuccessWingmanRequests/event1_runner-2": {eventId: "event1",
        requesterUid: "runner-2", targetUid: "runner-3"},
    });
    assert.ok(deletes(harness, "eventSuccessWingmanRequests/event1_runner-1"));
    assert.ok(deletes(harness, "eventSuccessWingmanRequests/event1_runner-3"));
    assert.ok(!deletes(harness,
      "eventSuccessWingmanRequests/event1_runner-2"));
  });

for (const collection of ["eventSuccessPreferences", "eventSuccessPresence",
  "eventSuccessDeferredCues", "eventSuccessLateArrivals",
  "eventRuntimeClaimRequests", "eventRuntimeDataRequests"]) {
  test(`deletion erases the account's ${collection} rows`, async () => {
    const harness = await deleteRunnerOne({
      [`${collection}/event1_runner-1`]: {eventId: "event1",
        uid: "runner-1", resolvedByUid: "host-1"},
      [`${collection}/event2_runner-1`]: {eventId: "event2",
        uid: "runner-1"},
      [`${collection}/event1_runner-2`]: {eventId: "event1",
        uid: "runner-2"},
    });
    assert.ok(deletes(harness, `${collection}/event1_runner-1`));
    assert.ok(deletes(harness, `${collection}/event2_runner-1`));
    assert.ok(!deletes(harness, `${collection}/event1_runner-2`));
  });
}

test("deletion erases the account's venue session receipts", async () => {
  const harness = await deleteRunnerOne({
    "eventVenueSessionRedemptions/redemption-1": {eventId: "event1",
      sessionId: "session-1", uid: "runner-1", purpose: "first_hello"},
    "eventVenueSessionRedemptions/redemption-2": {eventId: "event1",
      sessionId: "session-1", uid: "runner-2", purpose: "first_hello"},
  });
  assert.ok(deletes(harness, "eventVenueSessionRedemptions/redemption-1"));
  assert.ok(!deletes(harness, "eventVenueSessionRedemptions/redemption-2"));
});

test("a deleted waitlisted participation refreshes the Host request view",
  () => {
    // Account deletion marks the participation deleted
    // (accountDeletionSeats); the request view trigger re-evaluates the
    // event and drops the account's row.
    assert.deepEqual(requestViewEventsForParticipation(
      {eventId: "event1", uid: "runner-1", status: "waitlisted"},
      {eventId: "event1", uid: "runner-1", status: "deleted"}), ["event1"]);
  });

test("deletion deletes the account's follow edges only", async () => {
  const harness = await deleteRunnerOne({
    "organizerFollows/club-1_runner-1": {organizerId: "club-1",
      uid: "runner-1", status: "active"},
    "organizerFollows/club-2_runner-1": {organizerId: "club-2",
      uid: "runner-1", status: "inactive"},
    "organizerFollows/club-1_runner-2": {organizerId: "club-1",
      uid: "runner-2", status: "active"},
  });
  assert.ok(deletes(harness, "organizerFollows/club-1_runner-1"));
  assert.ok(deletes(harness, "organizerFollows/club-2_runner-1"));
  assert.ok(!deletes(harness, "organizerFollows/club-1_runner-2"));
  assert.ok(!harness.setWrites.some((write) =>
    write.path.startsWith("organizerFollows/")));
});

test("a deleted follow edge recounts the organiser's followers", async () => {
  // syncOrganizerFollowerStats runs on every organizerFollows write,
  // deletes included, and sets followerCount to the active edges left.
  const follows = [
    {organizerId: "club-1", uid: "runner-2", status: "active"},
    {organizerId: "club-1", uid: "runner-3", status: "inactive"},
  ];
  const organizer: Record<string, unknown> = {followerCount: 2};
  const firestore = {runTransaction: (run: (tx: unknown) => unknown) => run({
    get: (from: {get: () => unknown}) => from.get(),
    update: (_ref: unknown, data: Record<string, unknown>) => {
      Object.assign(organizer, data);
    },
  }), collection: (name: string) => name === "organizers" ? {
    doc: () => ({get: async () => ({exists: true})}),
  } : {
    where: (field: string, _op: string, value: unknown) => ({
      where: (field2: string, _op2: string, value2: unknown) => ({
        get: async () => ({docs: follows.filter((follow) =>
          (follow as Record<string, unknown>)[field] === value &&
          (follow as Record<string, unknown>)[field2] === value2)}),
      }),
    }),
  }} as unknown as FirebaseFirestore.Firestore;
  await syncOrganizerFollowerStatsHandler(
    {organizerId: "club-1", uid: "runner-1", status: "active"} as never,
    undefined, {firestore: () => firestore});
  assert.equal(organizer.followerCount, 1);
});

test("deletion takes the name off matches played alone, even for someone who " +
  "joined after the draw was made", async () => {
  const entry = (attendeeId: string, name: string) =>
    ({entryId: personEntryId(attendeeId), name, withdrawn: false});
  const mine = entry("a1", "Asha");
  const other = entry("a2", "Ravi");
  const store = new AudienceTestStore({
    "eventAttendees/a1": {eventId: "event1", linkedUid: "runner-1"},
    "eventAttendees/a2": {eventId: "event1", linkedUid: "runner-2"},
    // Nobody was linked when the draw was made, so there is no captain.
    [`eventEntries/${mine.entryId}`]: {eventId: "event1", kind: "person",
      name: "Asha", captainUid: null},
    "eventContests/event1": {eventId: "event1", revision: 4,
      entries: [mine, other]},
  } as never);
  await removeNameFromContests(store.asFirestore(), "runner-1");
  const board = store.docs["eventContests/event1"] as
    {entries: object[]; revision: number};
  assert.deepEqual(board.entries, [{...mine, name: "Deleted user"}, other]);
  assert.equal(board.revision, 5);
  assert.equal((store.docs[`eventEntries/${mine.entryId}`] as
    {name: string}).name, "Deleted user");
});
