import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventContestDocument, EventEntryDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {ContestProgression} from "../../formats/eventRunSettings";
import {planContests, type SavedContest} from "./contestPlan";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateEventEntryDocument} from
  "../../../platform/generated/validators/eventEntryDocument";
import {validateEventContestDocument} from
  "../../../platform/generated/validators/eventContestDocument";

// An event's matches or stage turns as saved, and the one way they change:
// someone edits a contest or an entry, then everything not begun is planned
// again. Nothing half-planned is ever saved.

export type Contest = EventContestDocument["contests"][number];
/** The saved record without what the server stamps when it saves. */
export type ContestBoard = Omit<EventContestDocument,
  "revision" | "createdAt" | "updatedAt">;

export function contestBoardRef(
  db: FirebaseFirestore.Firestore, eventId: string
): FirebaseFirestore.DocumentReference {
  return db.collection("eventContests").doc(eventId);
}

export async function loadContestBoard(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  eventId: string
): Promise<EventContestDocument | null> {
  const snap = await tx.get(contestBoardRef(db, eventId));
  return snap.exists ?
    readRecord(snap, validateEventContestDocument) : null;
}

/** The entries these bookings play as, which only the draw sets. */
export async function entriesPlayedBy(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  eventId: string,
  attendeeIds: readonly string[]
): Promise<Array<{id: string; entry: EventEntryDocument}>> {
  const snaps = await Promise.all(attendeeIds.map((attendeeId) =>
    tx.get(db.collection("eventEntries")
      .where("attendeeIds", "array-contains", attendeeId).limit(20))));
  const entries = new Map(snaps.flatMap(({docs}) => docs.map((doc) =>
    [doc.id, readRecord(doc, validateEventEntryDocument)] as const)));
  return [...entries].map(([id, entry]) => ({id, entry}))
    .filter(({entry}) => entry.eventId === eventId);
}

/** Saves the board and says which version it is now. */
export function saveContestBoard(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  board: ContestBoard,
  previous: EventContestDocument | null,
  now: Timestamp
): EventContestDocument {
  const saved: EventContestDocument = {
    ...board,
    revision: (previous?.revision ?? 0) + 1,
    createdAt: previous?.createdAt ?? now,
    updatedAt: now,
  };
  tx.set(contestBoardRef(db, board.eventId), saved);
  return saved;
}

export function refuse(reason: string, message: string): HttpsError {
  return new HttpsError("failed-precondition", message, {reason});
}

/**
 * The entry id of someone who plays alone, the same each time the draw is
 * made. Guests can read it, so it must not lead back to a booking. [seat]
 * counts the people on one booking.
 */
export function personEntryId(attendeeId: string, seat = 0): string {
  const digest = createHash("sha256").update(`${attendeeId}/${seat}`)
    .digest("hex");
  return `person_${digest.slice(0, 24)}`;
}

/** Whether anyone has played, presented or been sent on yet. */
export function hasBegun({contests}: Pick<ContestBoard, "contests">): boolean {
  return contests.some(({status}) =>
    status === "called" || status === "reported" || status === "disputed" ||
    status === "final");
}

export function contestOf(board: ContestBoard, id: string | undefined):
  Contest {
  const contest = board.contests.find((candidate) => candidate.id === id);
  if (!contest) {
    throw new HttpsError("not-found", "This match isn't in the schedule.");
  }
  return contest;
}

/** Refuses to act on a match that isn't the one on the person's screen. */
export function requireSameSides(
  {sides}: Contest, seen: readonly string[] | undefined
): void {
  const known = sides.flatMap(({entryId}) => entryId ?? []);
  if (seen === undefined || seen.length !== known.length ||
      !known.every((entryId, index) => entryId === seen[index])) {
    throw refuse("changed",
      "This match has changed. Look at it again, then try once more.");
  }
}

export function entryNameOf(board: ContestBoard, entryId: string | null):
  string {
  return board.entries.find((entry) => entry.entryId === entryId)?.name ??
    "Someone";
}

/** Who won, or a refusal when the match can't end level. */
export function winnerOf(
  contest: Contest, scores: readonly number[],
  {result}: Pick<ContestBoard, "result">
): string | null {
  if (scores[0] === scores[1]) {
    if (result.kind === "match" && result.allowDraw) return null;
    throw refuse("needsWinner", "One side needs a higher score to win.");
  }
  return contest.sides[scores[0] > scores[1] ? 0 : 1].entryId;
}

/** One contest changed, the rest as they were. */
export function withContest(
  board: ContestBoard, id: string, change: Partial<Contest>
): ContestBoard {
  return {...board, contests: board.contests.map((contest) =>
    contest.id === id ? {...contest, ...change} : contest)};
}

/**
 * Plans everything that has not begun around everything that has. [newTimes]
 * gives people new times; without it, nothing starts before the time they
 * already have.
 */
export function replan(
  board: ContestBoard,
  now: number,
  {newTimes = false}: {newTimes?: boolean} = {}
): ContestBoard {
  // The draw refuses every progression that has no contests.
  const progression = board.progression as ContestProgression;
  const previous = new Map(board.contests.map((contest) =>
    [contest.id, contest]));
  const plan = planContests({
    progression,
    entries: board.entries.map(({entryId, withdrawn}) =>
      ({id: entryId, withdrawn})),
    resourceUnitIds: board.resources.map(({id}) => id),
    startsAt: board.startsAtMillis,
    // The host sees how far past the end it runs; that never blocks a result.
    endsAt: Number.MAX_SAFE_INTEGER,
    now,
    saved: board.contests.flatMap(savedContest),
    wishes: board.contests.map((contest) => ({
      id: contest.id,
      notBefore: newTimes ? null : contest.notBeforeMillis,
      resourceUnitId: contest.chosenResourceUnitId,
    })),
    knockoutSeeds: board.knockoutSeeds,
  });
  if (plan.problems.length > 0) {
    throw refuse(plan.problems[0].code,
      [...new Set(plan.problems.map(({message}) => message))].join(" "));
  }
  const contests = plan.contests.map((planned): Contest => {
    const before = previous.get(planned.id);
    const {startsAt, endsAt, scores, sides, status, ...contest} = planned;
    return {
      ...contest,
      status: status === "reported" && before?.status === "disputed" ?
        "disputed" : status,
      sides: sides.map((side) => ({...side})),
      scores: scores && [...scores],
      startsAtMillis: startsAt,
      endsAtMillis: endsAt,
      notBeforeMillis: before === undefined ||
        newTimes && (status === "scheduled" || status === "waiting") ?
        startsAt : before.notBeforeMillis,
      chosenResourceUnitId: before?.chosenResourceUnitId ?? null,
      reports: before?.reports ?? [],
    };
  });
  const knockoutBegan = contests.some((contest) =>
    contest.stage === "knockout" && hasBegun({contests: [contest]}));
  return {
    ...board,
    contests,
    pools: plan.pools.map((rows) => ({rows})),
    placings: plan.placings,
    knockoutSeeds: knockoutBegan ?
      board.knockoutSeeds ?? plan.knockoutSeeds : null,
    endsAtMillis: plan.endsAt,
  };
}

function savedContest(contest: Contest): SavedContest[] {
  const {id, status, sides, resourceUnitId, scores, winnerEntryId} = contest;
  if (status === "waiting" || status === "scheduled" ||
      status === "cancelled") {
    return [];
  }
  return [{
    id, resourceUnitId, scores, winnerEntryId,
    status: status === "disputed" ? "reported" : status,
    entryIds: sides.flatMap(({entryId}) => entryId ?? []),
    startsAt: contest.startsAtMillis,
    endsAt: contest.endsAtMillis,
  }];
}
