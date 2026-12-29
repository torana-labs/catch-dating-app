// Puts contests on courts, or entries on a stage. A contest that has begun
// keeps its place and time; the rest start as early as they can, but never
// before the time people were given.

export interface ContestToPlace {
  id: string;
  /** Nobody can be in two places, so these can't overlap. */
  entryIds: readonly string[];
  /** Contests that must end first. */
  after: readonly string[];
  /** The time people were given. It never starts before this. */
  notBefore?: number | null;
  /** The one place it may go, when the organizer chose it. */
  onlyOn?: string | null;
}

export interface PlacedContest {
  id: string;
  resourceUnitId: string;
  startsAt: number;
  endsAt: number;
}

/** A contest that has begun or ended, where and when it really happened. */
export interface FixedContest extends PlacedContest {
  entryIds: readonly string[];
}

/**
 * Times for every contest, in milliseconds. Whatever can start soonest goes
 * next, and [contests] order decides between contests that are equally ready.
 */
export function scheduleContests({
  contests, fixed, resourceUnitIds, from, contestMs, changeoverMs,
}: {
  contests: readonly ContestToPlace[];
  fixed: readonly FixedContest[];
  resourceUnitIds: readonly string[];
  /** Nothing new starts before this. */
  from: number;
  contestMs: number;
  changeoverMs: number;
}): PlacedContest[] {
  if (resourceUnitIds.length === 0) return [];
  const unitFree = new Map(resourceUnitIds.map((id) => [id, from]));
  const entryFree = new Map<string, number>();
  const ended = new Map<string, number>();
  const occupy = (
    {id, resourceUnitId, endsAt}: PlacedContest,
    entryIds: readonly string[]
  ) => {
    const free = endsAt + changeoverMs;
    unitFree.set(resourceUnitId,
      Math.max(unitFree.get(resourceUnitId) ?? from, free));
    for (const entryId of entryIds) {
      entryFree.set(entryId, Math.max(entryFree.get(entryId) ?? from, free));
    }
    ended.set(id, free);
  };
  const placesFor = (onlyOn: string | null | undefined) =>
    onlyOn && unitFree.has(onlyOn) ? [onlyOn] : resourceUnitIds;
  for (const contest of fixed) occupy(contest, contest.entryIds);

  const waiting = [...contests];
  const placed: PlacedContest[] = [];
  while (waiting.length > 0) {
    const pending = new Set(waiting.map(({id}) => id));
    let chosen = -1;
    let startsAt = Infinity;
    waiting.forEach(({entryIds, after, notBefore, onlyOn}, index) => {
      if (after.some((id) => pending.has(id))) return;
      const ready = Math.max(
        Math.min(...placesFor(onlyOn).map((id) => unitFree.get(id)!)),
        notBefore ?? from,
        ...entryIds.map((id) => entryFree.get(id) ?? from),
        ...after.map((id) => ended.get(id) ?? from)
      );
      if (ready < startsAt) {
        chosen = index;
        startsAt = ready;
      }
    });
    if (chosen < 0) throw new Error("Contests wait on each other in a circle.");
    const [contest] = waiting.splice(chosen, 1);
    // The organizer lists the main court first, so it is used when it can be.
    const resourceUnitId = placesFor(contest.onlyOn)
      .find((id) => unitFree.get(id)! <= startsAt)!;
    const place = {
      id: contest.id, resourceUnitId, startsAt, endsAt: startsAt + contestMs,
    };
    occupy(place, contest.entryIds);
    placed.push(place);
  }
  return placed;
}
