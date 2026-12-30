import {randomBytes} from "node:crypto";
import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {callable} from "../../platform/callables/callable";
import {eventGuests, eventManagers} from "../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from
  "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {EventContestsCallableResponse} from
  "../../platform/generated/eventContestsCallableResponse";
import type {EventContestDocument, EventEntryDocument, EventSuccessPlanDocument} from "../../platform/generated/firestoreAdminTypes";
import type {ManageEventContestsCallablePayload} from
  "../../platform/generated/manageEventContestsCallablePayload";
import type {ReportEventContestResultCallablePayload} from
  "../../platform/generated/reportEventContestResultCallablePayload";
import {validateManageEventContestsCallablePayload} from
  "../../platform/generated/validators/manageEventContestsInput";
import {validateReportEventContestResultCallablePayload} from
  "../../platform/generated/validators/reportEventContestResultInput";
import {requireScheduledEvent, type ScheduledEventDocument} from
  "../events/configuredEvent";
import {resolveEventSuccessResourceCapacity} from
  "../formats/assignmentTopology";
import {contestProgressionFor, type ContestProgression,
  eventRunSettingsFor} from
  "../formats/eventRunSettings";
import {engineInputsForPlan} from "./eventSuccess/assignmentPrimitiveControls";
import {type AttendeeRow, type ContestDraw, drawPeople, drawTeams,
  type SavedEntry} from
  "./eventSuccess/contestDraw";
import {combinedMark} from "./eventSuccess/contestStandings";
import {
  type Contest, type ContestBoard, contestOf, entriesPlayedBy, entryNameOf,
  hasBegun, loadContestBoard, refuse, replan, requireSameSides, saveContestBoard,
  winnerOf, withContest,
} from "./eventSuccess/contestStore";
import {holdsPlace, placesOf} from "./eventSuccess/entryGroups";
import {GROUPS_KIND} from "./eventSuccess/groupingInputs";
import {groupingRecords, wholeGrouping} from "./eventSuccess/groupingWrites";
import {requireEventManager} from "./eventSuccess/liveControl";
import {loadSelectedEventSuccessLayout, resourceUnits} from
  "./eventSuccess/spatialLayout";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../platform/generated/validators/eventAttendeeDocument";
import {validateEventContestMarkDocument} from
  "../../platform/generated/validators/eventContestMarkDocument";
import {validateEventEntryDocument} from
  "../../platform/generated/validators/eventEntryDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateEventSuccessPlanDocument} from
  "../../platform/generated/validators/eventSuccessPlanDocument";
import {validateEventSuccessAssignmentDocument} from
  "../../platform/generated/validators/eventSuccessAssignmentDocument";

// manageEventContests: the host draws the matches or stage turns, sends them
// on, settles scores and reveals the judges' marks.
// reportEventContestResult: the people in a match enter its score themselves.
// Every change goes through replan, so the schedule is always whole.

const MAX_ENTRIES = 128;
const MAX_ATTENDEES = 1000;
/** Up to 50 judges on up to 128 turns, with room to notice too many. */
const MAX_MARKS = 6400;
const MINUTE = 60_000;

type Action = ManageEventContestsCallablePayload;
type Transaction = FirebaseFirestore.Transaction;

export interface EventContestDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  newEntryId: () => string;
  checkRateLimit: typeof defaultCheckRateLimit;
}

const defaultDeps: EventContestDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  newEntryId: () => randomBytes(16).toString("hex"),
  checkRateLimit: defaultCheckRateLimit,
};

interface State {
  db: FirebaseFirestore.Firestore;
  tx: Transaction;
  eventId: string;
  event: ScheduledEventDocument;
  plan: EventSuccessPlanDocument;
  previous: EventContestDocument | null;
  now: FirebaseFirestore.Timestamp;
}

export async function manageEventContestsHandler(
  request: CallableRequest<unknown>,
  deps: EventContestDeps = defaultDeps
): Promise<EventContestsCallableResponse> {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<ManageEventContestsCallablePayload>(
    request, validateManageEventContestsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "manageEventContests",
    {maxRequests: 120, windowMs: 60 * 1000});
  await requireEventManager(db, payload.eventId, uid);
  return db.runTransaction(async (tx) => {
    const state = await loadContestState(db, tx, payload.eventId, deps.now());
    if (payload.action === "draw") {
      const {board, leftOut} = await draw(state, payload, deps.newEntryId);
      return {...save(state, board), leftOut};
    }
    const board = drawnBoard(state);
    return save(state, payload.action === "reveal" ?
      await reveal(state, board, payload.withoutAllMarks === true) :
      apply(state, board, payload));
  });
}

export const manageEventContests = callable({
  name: "manageEventContests",
  policy: eventManagers,
  input: validateManageEventContestsCallablePayload,
  handler: (request) => manageEventContestsHandler(request),
});

export async function reportEventContestResultHandler(
  request: CallableRequest<unknown>,
  deps: EventContestDeps = defaultDeps
): Promise<EventContestsCallableResponse> {
  const uid = requireAuth(request);
  const payload =
    validateCallableWithAjv<ReportEventContestResultCallablePayload>(
      request, validateReportEventContestResultCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "reportEventContestResult",
    {maxRequests: 30, windowMs: 60 * 1000});
  return db.runTransaction(async (tx) => {
    const [state, mine] = await Promise.all([
      loadContestState(db, tx, payload.eventId, deps.now()),
      entriesOf(db, tx, payload.eventId, uid),
    ]);
    return save(state, report(state, mine, payload));
  });
}

export const reportEventContestResult = callable({
  name: "reportEventContestResult",
  policy: eventGuests,
  input: validateReportEventContestResultCallablePayload,
  handler: (request) => reportEventContestResultHandler(request),
});

/** The event, how it runs and its matches so far. */
export async function loadContestState(
  db: FirebaseFirestore.Firestore,
  tx: Transaction,
  eventId: string,
  now: FirebaseFirestore.Timestamp
): Promise<State> {
  const [eventSnap, planSnap, previous] = await Promise.all([
    tx.get(db.collection("events").doc(eventId)),
    tx.get(db.collection("eventSuccessPlans").doc(eventId)),
    loadContestBoard(db, tx, eventId),
  ]);
  if (!eventSnap.exists || !planSnap.exists) {
    throw new HttpsError("not-found", "This event is no longer available.");
  }
  const event = requireScheduledEvent(
    readRecord(eventSnap, validateEventDocument));
  if (event.status === "cancelled") {
    throw refuse("cancelled", "This event has been cancelled.");
  }
  const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
  return {db, tx, eventId, event, plan, previous, now};
}

export function drawnBoard({previous}: Pick<State, "previous">): ContestBoard {
  if (previous === null) {
    throw refuse("notDrawn", "The schedule hasn't been made yet.");
  }
  const {revision, createdAt, updatedAt, ...board} = previous;
  void revision;
  void createdAt;
  void updatedAt;
  return board;
}

function save(state: State, board: ContestBoard):
  EventContestsCallableResponse {
  const {db, tx, previous, now, event} = state;
  const saved = saveContestBoard(db, tx, board, previous, now);
  return {
    eventId: state.eventId,
    revision: saved.revision,
    minutesOver: Math.max(0, Math.ceil(
      (saved.endsAtMillis - event.endTime.toMillis()) / MINUTE)),
  };
}

/** Everyone's matches, from the people who hold a place right now. */
async function draw(
  state: State,
  payload: Action,
  newEntryId: () => string
): Promise<{board: ContestBoard; leftOut: number}> {
  const {db, tx, eventId, event, plan, previous, now} = state;
  if (previous !== null && hasBegun(previous)) {
    throw refuse("begun", "The first match has already begun, so the draw " +
      "can't be made again.");
  }
  const settingsPlan = plan as Parameters<typeof engineInputsForPlan>[0];
  const run = eventRunSettingsFor(settingsPlan, event.eventFormat);
  const progression = contestProgressionFor(run);
  if (progression === null) {
    throw refuse("noMatches",
      "This event isn't set up for matches or stage turns.");
  }
  const {entry: settings} = engineInputsForPlan(
    settingsPlan, event.eventFormat);
  const alone = settings.kind === "person";
  const [attendeeSnap, groupSnap, entrySnap, layout] = await Promise.all([
    tx.get(db.collection("eventAttendees").where("eventId", "==", eventId)
      .limit(MAX_ATTENDEES + 1)),
    alone ? null : tx.get(groupingRecords(
      db, "eventSuccessAssignments", eventId, GROUPS_KIND)),
    tx.get(db.collection("eventEntries")
      .where("eventId", "==", eventId).limit(MAX_ATTENDEES + 1)),
    loadSelectedEventSuccessLayout(db, event.organizerId, plan),
  ]);
  if (attendeeSnap.size > MAX_ATTENDEES ||
      entrySnap.size > MAX_ATTENDEES) {
    throw refuse("tooMany", "This event has too many guests for a draw.");
  }
  const attendees = attendeeSnap.docs.map((doc): AttendeeRow =>
    ({id: doc.id, row: readRecord(doc, validateEventAttendeeDocument)}));
  const saved = entrySnap.docs.map((doc) =>
    ({id: doc.id, entry: readRecord(doc, validateEventEntryDocument)}));
  const groups = groupSnap === null ? [] : groupsOf(wholeGrouping(groupSnap));
  if (!alone && groups.length === 0) {
    throw refuse("noGroups", `Make the ${settings.kind}s and show them to ` +
      "guests first.");
  }
  const drawn = alone ? drawPeople(attendees, saved) :
    drawTeams({attendees, groups, saved, settings, newEntryId});
  const entries = inOrder(drawn, payload.entryIds);
  if (entries.length > MAX_ENTRIES) {
    throw refuse("tooMany",
      `A draw can have at most ${MAX_ENTRIES} entries.`);
  }
  const left = new Set(previous?.entries.filter((entry) => entry.withdrawn)
    .map((entry) => entry.entryId));
  const capacity = resolveEventSuccessResourceCapacity(plan);
  const resources = progression.kind === "turns" ?
    [{id: "stage-1", label: "Stage"}] :
    resourceUnits(layout,
      capacity?.concurrentUnits ?? layout?.units.length ?? 0,
      capacity?.resourceLabelId);
  if (resources.length === 0) {
    throw refuse("nowhereToPlay", "Say how many courts there are first.");
  }
  const board = replan({
    eventId,
    organizerId: event.organizerId,
    shownAt: previous?.shownAt ?? null,
    revealedAt: null,
    progression,
    result: run.result,
    startsAtMillis: payload.startsAtMillis ??
      firstStart(event, progression, entries.length),
    endsAtMillis: 0,
    entries: entries.map(({entryId, name}) =>
      ({entryId, name, withdrawn: left.has(entryId)})),
    resources,
    knockoutSeeds: null,
    contests: [],
    pools: [],
    placings: [],
  }, now.toMillis(), {newTimes: true});
  saveEntries(state, settings.kind, entries, saved);
  return {board, leftOut: drawn.leftOut};
}

/** Matches start with the event. Stage turns finish with it. */
function firstStart(
  event: ScheduledEventDocument, progression: ContestProgression,
  count: number
): number {
  const start = event.startTime.toMillis();
  if (progression.kind !== "turns") return start;
  const {turnMinutes, changeoverMinutes} = progression;
  const minutes = count * (turnMinutes + changeoverMinutes) - changeoverMinutes;
  return Math.max(start, event.endTime.toMillis() - minutes * MINUTE);
}

function groupsOf(
  assignments: FirebaseFirestore.QueryDocumentSnapshot[]
): string[][] {
  const groups = new Map<number, string[]>();
  for (const doc of assignments) {
    const {uid, unitIndex} = readRecord(doc,
      validateEventSuccessAssignmentDocument);
    const index = unitIndex ?? 0;
    groups.set(index, [...groups.get(index) ?? [], uid]);
  }
  return [...groups].sort(([a], [b]) => a - b).map(([, uids]) => uids.sort());
}

function inOrder(
  {entries}: ContestDraw, order: readonly string[] | undefined
): ContestDraw["entries"] {
  if (order === undefined) return entries;
  const byId = new Map(entries.map((entry) => [entry.entryId, entry]));
  if (order.length !== entries.length ||
      !order.every((entryId) => byId.has(entryId))) {
    throw refuse("entriesChanged",
      "Who takes part has changed. Refresh, then set the order again.");
  }
  return order.map((entryId) => byId.get(entryId)!);
}

/** Keeps each entry's record in step with the draw. */
function saveEntries(
  {db, tx, eventId, event, now}: State,
  kind: EventEntryDocument["kind"],
  entries: ContestDraw["entries"],
  saved: readonly SavedEntry[]
): void {
  const collection = db.collection("eventEntries");
  const alone = kind === "person";
  entries.forEach(({entryId, name, existing, members}, index) => {
    const uids = members.flatMap(({row}) => row.linkedUid ?? []);
    const captain = existing?.captainUid ?? null;
    tx.set(collection.doc(entryId), {
      eventId,
      organizerId: event.organizerId,
      kind: existing?.kind ?? kind,
      name,
      captainUid: alone ? uids[0] ?? null :
        captain !== null && uids.includes(captain) ? captain : null,
      memberCount: alone ? 1 : Math.min(20,
        members.reduce((sum, {row}) => sum + placesOf(row), 0)),
      attendeeIds: members.map(({id}) => id),
      seed: index + 1,
      status: "locked",
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    } satisfies EventEntryDocument);
  });
  const playing = new Set(entries.map(({entryId}) => entryId));
  for (const {id, entry} of saved) {
    if (playing.has(id) || entry.status === "withdrawn") continue;
    tx.update(collection.doc(id),
      {status: "withdrawn", memberCount: 0, attendeeIds: [], seed: null,
        updatedAt: now});
  }
}

/** Every host action on matches that exist already. */
function apply(state: State, board: ContestBoard, payload: Action):
  ContestBoard {
  const now = state.now.toMillis();
  const chosen = () => {
    const contest = contestOf(board, payload.contestId);
    requireSameSides(contest, payload.sideEntryIds);
    return contest;
  };
  switch (payload.action) {
  case "show":
    return {...board, shownAt: board.shownAt ?? state.now};
  case "bringForward":
    // From now, or from the start of an event that hasn't begun.
    return replan({...board, startsAtMillis: Math.min(board.startsAtMillis,
      Math.max(now, state.event.startTime.toMillis()))}, now,
    {newTimes: true});
  case "call":
    return call(state, board, chosen(), payload);
  case "finish": {
    const contest = chosen();
    if (contest.stage !== "turn" || contest.status !== "called") {
      throw refuse("notOnStage", "They aren't on stage.");
    }
    return replan(withContest(board, contest.id,
      {status: "reported", endsAtMillis: now}), now);
  }
  case "move": {
    const contest = chosen();
    if (contest.status !== "scheduled" && contest.status !== "waiting") {
      throw refuse("begun", "This one has already begun.");
    }
    return replan(withContest(board, contest.id, {
      notBeforeMillis: payload.startsAtMillis ?? contest.notBeforeMillis,
      chosenResourceUnitId: payload.resourceUnitId === undefined ?
        contest.chosenResourceUnitId :
        resourceOf(board, payload.resourceUnitId),
    }), now);
  }
  case "record": {
    const contest = chosen();
    if (payload.scores === undefined) {
      throw new HttpsError("invalid-argument", "Enter both scores.");
    }
    requireScorable(board, contest);
    return replan(settle(board, contest, payload.scores, now), now);
  }
  case "reopen":
    return reopen(board, chosen(), now);
  case "withdraw":
  case "restore":
    return setWithdrawn(board, payload.entryId,
      payload.action === "withdraw", now);
  default:
    throw new HttpsError("invalid-argument", "Choose what to do.");
  }
}

function resourceOf(board: ContestBoard, id: string): string {
  if (!board.resources.some((resource) => resource.id === id)) {
    throw new HttpsError("invalid-argument", "This court isn't in the event.");
  }
  return id;
}

/** Sends a match or a turn on now. Calling a turn ends the one before it. */
function call(
  {now: at}: State, board: ContestBoard, contest: Contest, payload: Action
): ContestBoard {
  const now = at.toMillis();
  if (board.revealedAt !== null) {
    throw refuse("revealed", "The results are already out.");
  }
  if (contest.status !== "scheduled") {
    throw refuse("notReady", contest.status === "waiting" ?
      "Earlier matches decide who plays this one." :
      "This one has already begun.");
  }
  const resourceUnitId = payload.resourceUnitId === undefined ?
    contest.resourceUnitId! : resourceOf(board, payload.resourceUnitId);
  let next: ContestBoard = {...board, shownAt: board.shownAt ?? at};
  for (const other of board.contests) {
    if (other.status !== "called") continue;
    if (contest.stage === "turn") {
      next = withContest(next, other.id,
        {status: "reported", endsAtMillis: now});
      continue;
    }
    const playing = contest.sides.find(({entryId}) =>
      other.sides.some((side) => side.entryId === entryId));
    const court = board.resources.find(({id}) => id === other.resourceUnitId);
    if (playing) {
      throw refuse("stillPlaying",
        `${entryNameOf(board, playing.entryId)} is still playing on ` +
        `${court?.label ?? "another court"}.`);
    }
    if (other.resourceUnitId === resourceUnitId) {
      throw refuse("courtBusy", `${court?.label ?? "This court"} still has a ` +
        "match on. Enter its score, or choose another court.");
    }
  }
  return replan(withContest(next, contest.id, {
    status: "called", resourceUnitId, startsAtMillis: now, endsAtMillis: null,
  }), now);
}

/** Whether this match can have a score at all right now. */
function requireScorable(board: ContestBoard, contest: Contest): void {
  if (contest.stage === "turn") {
    throw refuse("judged", "Judges mark stage turns.");
  }
  if (contest.status === "waiting") {
    throw refuse("notReady", "Earlier matches decide who plays this one.");
  }
  if (contest.status === "walkover" || contest.status === "cancelled") {
    throw refuse("walkover",
      "Someone in this match left the event, so it has no score.");
  }
  requirePoolsOpen(board, contest);
}

/** The knockout was drawn from the pools, so they can't change under it. */
function requirePoolsOpen(board: ContestBoard, contest: Contest): void {
  if (contest.stage === "pool" && board.knockoutSeeds !== null) {
    throw refuse("knockoutBegun",
      "The knockout has begun, so pool results can't change.");
  }
}

/** The final score. A match nobody called keeps no court or time. */
function settle(
  board: ContestBoard, contest: Contest, scores: number[],
  now: number
): ContestBoard {
  return withContest(board, contest.id, {
    ...ended(contest, now),
    status: "final", scores, winnerEntryId: winnerOf(contest, scores, board),
    reports: [],
  });
}

function ended(contest: Contest, now: number): Partial<Contest> {
  return contest.status === "called" ? {endsAtMillis: now} :
    contest.status === "scheduled" ?
      {resourceUnitId: null, startsAtMillis: null, endsAtMillis: null} : {};
}

/** Puts a match or turn back in the schedule, as if it never began. */
function reopen(
  board: ContestBoard, contest: Contest, now: number
): ContestBoard {
  if (!hasBegun({contests: [contest]})) {
    throw refuse("notBegun", "This one hasn't begun.");
  }
  if (board.revealedAt !== null) {
    throw refuse("revealed", "The results are already out.");
  }
  requirePoolsOpen(board, contest);
  return replan(withContest(board, contest.id, {
    status: "scheduled", scores: null, winnerEntryId: null, reports: [],
    resourceUnitId: null, startsAtMillis: null, endsAtMillis: null,
  }), now);
}

/** Takes an entry out, or brings it back while no later match depends on it. */
function setWithdrawn(
  board: ContestBoard, entryId: string | undefined, withdrawn: boolean,
  now: number
): ContestBoard {
  if (!board.entries.some((entry) => entry.entryId === entryId)) {
    throw new HttpsError("not-found", "They aren't in this draw.");
  }
  if (board.revealedAt !== null) {
    throw refuse("revealed", "The results are already out.");
  }
  const changed = {...board, entries: board.entries.map((entry) =>
    entry.entryId === entryId ? {...entry, withdrawn} : entry)};
  for (const contest of withdrawn ? [] : board.contests) {
    const missed = contest.status === "walkover" ||
      contest.status === "cancelled";
    if (missed && contest.sides.some((side) => side.entryId === entryId)) {
      requirePoolsOpen(board, contest);
    }
  }
  return replan(changed, now);
}

/** Combines the judges' marks. Nothing shows a total before this. */
async function reveal(
  {db, tx, eventId, now}: State,
  board: ContestBoard,
  withoutAllMarks: boolean
): Promise<ContestBoard> {
  if (board.result.kind !== "judged") {
    throw refuse("notJudged", "This event has no judges' marks to reveal.");
  }
  if (board.revealedAt !== null) {
    throw refuse("revealed", "The results are already out.");
  }
  const snap = await tx.get(db.collection("eventContestMarks")
    .where("eventId", "==", eventId).limit(MAX_MARKS + 1));
  if (snap.size > MAX_MARKS) {
    throw refuse("tooMany", "This event has too many marks to combine.");
  }
  const marks = new Map<string, number[]>();
  for (const doc of snap.docs) {
    const {entryId, mark} = readRecord(doc, validateEventContestMarkDocument);
    marks.set(entryId, [...marks.get(entryId) ?? [], mark]);
  }
  const marksOf = ({sides: [{entryId}]}: Contest) =>
    marks.get(entryId ?? "") ?? [];
  const unmarked = board.contests.filter((contest) =>
    contest.status !== "cancelled" && marksOf(contest).length === 0).length;
  if (unmarked > 0 && !withoutAllMarks) {
    throw refuse("marksMissing", unmarked === 1 ?
      "One turn has no marks yet." : `${unmarked} turns have no marks yet.`);
  }
  const contests = board.contests.map((contest) => {
    if (contest.status === "cancelled") return contest;
    const mark = combinedMark(marksOf(contest));
    return {...contest, ...ended(contest, now.toMillis()),
      status: "final" as const, scores: mark === null ? null : [mark]};
  });
  return replan({...board, contests, revealedAt: now,
    shownAt: board.shownAt ?? now}, now.toMillis());
}

/** The entries this person plays for, by the draw and nothing they can set. */
async function entriesOf(
  db: FirebaseFirestore.Firestore, tx: Transaction, eventId: string,
  uid: string
): Promise<Set<string>> {
  const own = await tx.get(db.collection("eventAttendees")
    .where("eventId", "==", eventId).where("linkedUid", "==", uid).limit(5));
  const playing = await entriesPlayedBy(db, tx, eventId, own.docs
    .filter((doc) => holdsPlace(readRecord(doc, validateEventAttendeeDocument)))
    .map(({id}) => id));
  return new Set(playing.map(({id}) => id));
}

/** One side's score. The same score from both sides settles the match. */
function report(
  state: State,
  mine: ReadonlySet<string>,
  {contestId, sideEntryIds, scores}: ReportEventContestResultCallablePayload
): ContestBoard {
  const now = state.now.toMillis();
  const board = drawnBoard(state);
  const contest = contestOf(board, contestId);
  const side = contest.sides.find(({entryId}) =>
    entryId !== null && mine.has(entryId));
  if (board.shownAt === null || !side) {
    throw new HttpsError("permission-denied",
      "Only the people in a match can enter its score.");
  }
  requireSameSides(contest, sideEntryIds);
  if (contest.status === "scheduled" && now < board.startsAtMillis) {
    throw refuse("notBegun", "Scores open when the matches begin.");
  }
  if (contest.status === "final") {
    if (scores.every((score, index) => score === contest.scores?.[index])) {
      return board;
    }
    throw refuse("final", "This score is final. Ask the host to change it.");
  }
  requireScorable(board, contest);
  winnerOf(contest, scores, board);
  const theirs = contest.reports.find(({entryId}) =>
    entryId !== side.entryId);
  if (theirs?.scores.every((score, index) => score === scores[index])) {
    return replan(settle(board, contest, scores, now), now);
  }
  return replan(withContest(board, contest.id, {
    ...ended(contest, now),
    status: theirs ? "disputed" : "reported",
    reports: [...theirs ? [theirs] : [],
      {entryId: side.entryId!, scores}],
  }), now);
}
