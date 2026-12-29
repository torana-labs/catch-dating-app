// The shape of a knockout: which contests there are and what fills each side.
// It depends only on how many entries go in, so the whole bracket can be shown
// and timed before anyone knows who is in it.

/** What fills one side of a knockout match. */
export type KnockoutSide =
  | {seed: number}
  | {fromContestId: string; takes: "winner" | "loser"};

export interface KnockoutMatch {
  id: string;
  roundIndex: number;
  /** Its position in the round. The match for third place follows the final. */
  order: number;
  sides: readonly [KnockoutSide, KnockoutSide];
  /** The place its loser finishes in. */
  loserPlace: number;
  isThirdPlace: boolean;
}

/**
 * A single-elimination bracket for seeds 0 (strongest) to [entryCount] - 1.
 * The two strongest can meet only in the final. When the count is not a power
 * of two, the strongest go straight to the second round.
 */
export function knockoutBracket(
  entryCount: number,
  {thirdPlace}: {thirdPlace: boolean}
): KnockoutMatch[] {
  if (entryCount < 2) return [];
  const matches: KnockoutMatch[] = [];
  let sides: Array<KnockoutSide | null> = seedPositions(entryCount)
    .map((seed) => seed < entryCount ? {seed} : null);
  for (let roundIndex = 0; sides.length > 1; roundIndex += 1) {
    const loserPlace = sides.length / 2 + 1;
    sides = Array.from({length: sides.length / 2}, (_, order) => {
      const [a, b] = [sides[order * 2], sides[order * 2 + 1]];
      // Only the first round has empty places, and never two together.
      if (a === null || b === null) return a ?? b;
      const id = `knockout-${roundIndex}-${order}`;
      matches.push({
        id, roundIndex, order, sides: [a, b], loserPlace, isThirdPlace: false,
      });
      return {fromContestId: id, takes: "winner"};
    });
  }
  const final = matches[matches.length - 1];
  // Three entries have one semi-final, whose loser is already third.
  if (thirdPlace && entryCount >= 4) {
    matches.push({
      id: "knockout-third",
      roundIndex: final.roundIndex,
      order: 1,
      sides: [0, 1].map((order) => ({
        fromContestId: `knockout-${final.roundIndex - 1}-${order}`,
        takes: "loser",
      })) as unknown as readonly [KnockoutSide, KnockoutSide],
      loserPlace: 4,
      isThirdPlace: true,
    });
  }
  return matches;
}

/**
 * Reorders seeds so that entries from one pool don't meet again in the first
 * round where that can be avoided. Entries only trade places with others who
 * finished in the same place in their pool, so nobody loses a better seed.
 */
export function avoidPoolRematches(
  seeds: readonly string[],
  poolOf: ReadonlyMap<string, number>,
  placeOf: ReadonlyMap<string, number>
): string[] {
  const best = [...seeds];
  const pairs = knockoutBracket(seeds.length, {thirdPlace: false})
    .flatMap(({sides: [a, b]}) =>
      "seed" in a && "seed" in b ? [[a.seed, b.seed] as const] : []);
  const rematches = () => pairs.filter(([a, b]) =>
    poolOf.get(best[a]) === poolOf.get(best[b])).length;
  let count = rematches();
  // Each trade kept removes a rematch, so this ends.
  for (let improved = true; improved && count > 0;) {
    improved = false;
    for (const pair of pairs) {
      const lower = Math.max(...pair);
      for (let other = 0; other < best.length; other += 1) {
        if (placeOf.get(best[other]) !== placeOf.get(best[lower])) continue;
        [best[lower], best[other]] = [best[other], best[lower]];
        const next = rematches();
        if (next < count) {
          count = next;
          improved = true;
        } else {
          [best[lower], best[other]] = [best[other], best[lower]];
        }
      }
    }
  }
  return best;
}

/** Bracket positions for the next power of two: 0, 3, 1, 2 for four. */
function seedPositions(entryCount: number): number[] {
  let positions = [0];
  while (positions.length < entryCount) {
    const last = positions.length * 2 - 1;
    positions = positions.flatMap((seed) => [seed, last - seed]);
  }
  return positions;
}
