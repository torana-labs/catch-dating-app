import type {
  EventContestDocument,
  EventRunUpdateDocument,
  EventSuccessAssignmentDocument,
} from "../../../platform/generated/firestoreAdminTypes";

// What a change to a running event gives its guests to hear. Pure: it
// compares two versions of one record and says who is due what. Whether a
// guest has already heard it is settled in tellGuests.

type Contest = EventContestDocument["contests"][number];
export type RunMessage = Extract<EventRunUpdateDocument["kind"],
  "start" | "upNext" | "results">;

export interface DueUpdate extends
  Pick<EventRunUpdateDocument, "entryId" | "contestId" | "roundIndex"> {
  kind: RunMessage;
  /** Names what happened. One guest hears of one occurrence once. */
  occurrence: string;
}

/** What an event's matches or stage turns give each entry to hear. */
export function boardUpdatesDue(
  before: EventContestDocument | undefined,
  after: EventContestDocument,
  chosen: ReadonlySet<RunMessage>
): DueUpdate[] {
  if (after.shownAt === null) return [];
  const playing = after.entries.filter(({withdrawn}) => !withdrawn);
  const upNext = chosen.has("upNext") ? nextOn(before, after) : [];
  // Someone sent on right away needn't hear when they start.
  const sentOn = new Set(upNext.map(({entryId}) => entryId));
  const known = new Set(before?.shownAt ?
    before.entries.map(({entryId}) => entryId) : []);
  const start = !chosen.has("start") ? [] : playing
    .filter(({entryId}) => !known.has(entryId) && !sentOn.has(entryId))
    .map(({entryId}) => about("start", "start", {entryId}));
  const results = !chosen.has("results") || !isDecided(after) ||
    before !== undefined && isDecided(before) ? [] :
    playing.map(({entryId}) => about("results", "results", {entryId}));
  return [...start, ...upNext, ...results];
}

/** Everyone in a match just called; for a turn, also whoever follows it. */
function nextOn(
  before: EventContestDocument | undefined, after: EventContestDocument
): DueUpdate[] {
  const earlier = new Map(before?.contests.map((contest) =>
    [contest.id, contest]));
  const called = after.contests.filter((contest) => {
    const was = earlier.get(contest.id);
    return contest.status === "called" && (was?.status !== "called" ||
      was.resourceUnitId !== contest.resourceUnitId);
  });
  return called.flatMap((contest) => {
    const following = contest.stage === "turn" ? turnAfter(after, contest) :
      undefined;
    return [contest, ...following ? [following] : []].flatMap((next) =>
      next.sides.flatMap(({entryId}) => entryId === null ? [] :
        [about("upNext", `upNext:${next.id}:${next.stage === "turn" ? "" :
          next.resourceUnitId}`, {entryId, contestId: next.id})]));
  });
}

/** The turn that is planned to follow this one. */
function turnAfter({contests}: EventContestDocument, turn: Contest):
  Contest | undefined {
  return contests
    .filter(({stage, status, order}) => stage === "turn" &&
      status === "scheduled" && order > turn.order)
    .sort((a, b) => a.order - b.order)[0];
}

/** Whether nothing is left to play, or the judges' marks are out. */
export function isDecided(
  {contests, result, revealedAt}: EventContestDocument
): boolean {
  if (result.kind === "judged") return revealedAt !== null;
  return result.kind === "match" && contests.length > 0 &&
    contests.every(({status}) => status === "final" ||
      status === "walkover" || status === "cancelled");
}

/** What one guest's group or round gives them to hear. */
export function groupUpdateDue(
  before: EventSuccessAssignmentDocument | undefined,
  after: EventSuccessAssignmentDocument,
  chosen: ReadonlySet<RunMessage>
): DueUpdate | null {
  if (after.moduleId === "micro_pods") {
    return before === undefined && chosen.has("start") ?
      about("start", "start", {}) : null;
  }
  const round = latestRound(after);
  if (!chosen.has("upNext") || round === null ||
      before !== undefined && (latestRound(before) ?? -1) >= round) {
    return null;
  }
  return about("upNext", `upNext:round-${round}`, {roundIndex: round});
}

function latestRound({rotationSlots, sitOutSlots}:
  EventSuccessAssignmentDocument): number | null {
  const rounds = [...rotationSlots ?? [], ...sitOutSlots ?? []]
    .map(({roundIndex}) => roundIndex);
  return rounds.length === 0 ? null : Math.max(...rounds);
}

function about(kind: RunMessage, occurrence: string,
  subject: Partial<Pick<DueUpdate, "entryId" | "contestId" | "roundIndex">>):
  DueUpdate {
  return {kind, occurrence, entryId: null, contestId: null, roundIndex: null,
    ...subject};
}
