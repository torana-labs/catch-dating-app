// Who is ahead, worked out from decided contests alone. Nothing here reads or
// writes a record, so the same results always give the same table.

/** One decided match. A walkover has a winner and no scores. */
export interface DecidedMatch {
  entryIds: readonly [string, string];
  scores: readonly [number, number] | null;
  /** Null is a draw. */
  winnerEntryId: string | null;
}

export interface PoolRow {
  entryId: string;
  place: number;
  played: number;
  won: number;
  drawn: number;
  lost: number;
  scored: number;
  conceded: number;
  /** Two for a win, one for a draw. */
  points: number;
  /** Nothing but the draw order puts this entry above or below another. */
  separatedByDraw: boolean;
}

type Tally = Omit<PoolRow, "place" | "separatedByDraw">;

/**
 * One pool's table. Entries level on points are split by the matches between
 * them, then score difference, then points scored, then the order of the draw.
 */
export function poolTable(
  entryIds: readonly string[],
  matches: readonly DecidedMatch[]
): PoolRow[] {
  const tallies = tally(entryIds, matches);
  const between = new Map<string, number>();
  for (const points of new Set(tallies.map((row) => row.points))) {
    const level = tallies.filter((row) => row.points === points)
      .map((row) => row.entryId);
    for (const row of tally(level, matches)) {
      between.set(row.entryId, row.points);
    }
  }
  const compare = (a: Tally, b: Tally) =>
    b.points - a.points ||
    between.get(b.entryId)! - between.get(a.entryId)! ||
    difference(b) - difference(a) ||
    b.scored - a.scored;
  // Sorting is stable, so entries still level keep the order of the draw.
  const sorted = [...tallies].sort(compare);
  return sorted.map((row, index) => ({
    ...row,
    place: index + 1,
    separatedByDraw: [sorted[index - 1], sorted[index + 1]]
      .some((next) => next !== undefined && compare(row, next) === 0),
  }));
}

/**
 * The entries that go through, best first. Every pool winner comes before any
 * runner-up. Pools can differ in size, so entries from different pools compare
 * by their average match.
 */
export function advancingEntries(
  tables: ReadonlyArray<readonly PoolRow[]>,
  advancePerPool: number,
  withdrawn: ReadonlySet<string> = new Set()
): string[] {
  const perMatch = (row: PoolRow, value: number) =>
    row.played === 0 ? 0 : value / row.played;
  const going = tables.map((table) => table
    .filter((row) => !withdrawn.has(row.entryId)).slice(0, advancePerPool));
  return Array.from({length: advancePerPool}, (_, place) => going
    .flatMap((table) => table[place] ?? [])
    .sort((a, b) =>
      perMatch(b, b.points) - perMatch(a, a.points) ||
      perMatch(b, difference(b)) - perMatch(a, difference(a)) ||
      perMatch(b, b.scored) - perMatch(a, a.scored)
    )
    .map((row) => row.entryId)
  ).flat();
}

/** The mean of the judges' marks, so an absent judge costs nobody. */
export function combinedMark(marks: readonly number[]): number | null {
  if (marks.length === 0) return null;
  const mean = marks.reduce((sum, mark) => sum + mark, 0) / marks.length;
  return Math.round(mean * 100) / 100;
}

/** Highest score first. Entries on the same score share a place. */
export function rankByScore(
  scores: ReadonlyArray<{entryId: string; score: number}>
): Array<{entryId: string; place: number}> {
  return [...scores].sort((a, b) => b.score - a.score).map(({entryId, score}) =>
    ({entryId, place: scores.filter((other) => other.score > score).length + 1})
  );
}

function tally(
  entryIds: readonly string[],
  matches: readonly DecidedMatch[]
): Tally[] {
  const rows = new Map<string, Tally>(entryIds.map((entryId) => [entryId, {
    entryId, played: 0, won: 0, drawn: 0, lost: 0, scored: 0, conceded: 0,
    points: 0,
  }]));
  for (const {entryIds: sides, scores, winnerEntryId} of matches) {
    // A table of some entries counts only the matches between them.
    if (!sides.every((entryId) => rows.has(entryId))) continue;
    sides.forEach((entryId, side) => {
      const row = rows.get(entryId)!;
      row.played += 1;
      if (winnerEntryId === null) row.drawn += 1;
      else if (winnerEntryId === entryId) row.won += 1;
      else row.lost += 1;
      row.points = row.won * 2 + row.drawn;
      row.scored += scores?.[side] ?? 0;
      row.conceded += scores?.[1 - side] ?? 0;
    });
  }
  return [...rows.values()];
}

function difference(row: Tally): number {
  return row.scored - row.conceded;
}
