import type {EventBoard, EventBoardRecord} from "../../shared/firebase/firebase";

type Contest = EventBoard["contests"][number];
const minute = 60_000;

/** The fixtures' clock: a match on now began ten minutes ago. Every team and court is made up. */
export const boardNow = Date.UTC(2027, 1, 14, 6, 38);
export const at = (minutes: number) => boardNow + minutes * minute;

const names = ["Loud Cardigans", "Tall Teapots", "Lob Goblins", "Spare Socks", "Wobbly Ducks", "Two Left Feet", "Brisk Otters", "Pair 12"];
const entries = names.map((name, index) => ({entryId: `entry-${index}`, name, withdrawn: false}));
export const entry = (name: string) => `entry-${names.indexOf(name)}`;

export function contest(id: string, over: Partial<Contest> & {who: Array<string | {from: string; takes: "winner" | "loser"}>}): Contest {
  const {who, ...rest} = over;
  return {
    id, stage: "knockout", poolIndex: null, roundIndex: 0, order: 0, status: "scheduled", resourceUnitId: "court-1",
    startsAtMillis: at(14), endsAtMillis: at(34), notBeforeMillis: null, chosenResourceUnitId: null, reports: [], scores: null,
    winnerEntryId: null, ...rest,
    sides: who.map((side) => typeof side === "string" ? {entryId: entry(side), fromContestId: null, takes: null} :
      {entryId: null, fromContestId: side.from, takes: side.takes}),
  } as Contest;
}

const played = (id: string, order: number, who: [string, string], scores: [number, number]): Contest => contest(id, {
  who, order, scores, status: "final", resourceUnitId: `court-${order + 1}`, startsAtMillis: at(-40), endsAtMillis: at(-20),
  winnerEntryId: entry(who[scores[0] > scores[1] ? 0 : 1]),
});

const semi = contest("k-1-0", {who: ["Loud Cardigans", "Tall Teapots"], roundIndex: 1, order: 4, status: "called", startsAtMillis: at(-10)});

/** A tournament in its semifinals. */
export const matchBoard: EventBoardRecord = {
  progression: {kind: "knockout", thirdPlace: true, matchMinutes: 18, changeoverMinutes: 2},
  result: {kind: "match", allowDraw: false}, startsAtMillis: at(-120), revealedAt: null, entries,
  resources: [1, 2, 3, 4].map((court) => ({id: `court-${court}`, label: `Court ${court}`})),
  contests: [
    played("k-0-0", 0, ["Loud Cardigans", "Pair 12"], [11, 6]), played("k-0-1", 1, ["Wobbly Ducks", "Tall Teapots"], [8, 11]),
    played("k-0-2", 2, ["Lob Goblins", "Two Left Feet"], [11, 9]), played("k-0-3", 3, ["Spare Socks", "Brisk Otters"], [11, 4]),
    semi,
    contest("k-1-1", {who: ["Lob Goblins", "Spare Socks"], roundIndex: 1, order: 5, status: "called", resourceUnitId: "court-2", startsAtMillis: at(-9)}),
    contest("knockout-third", {who: [{from: "k-1-0", takes: "loser"}, {from: "k-1-1", takes: "loser"}], roundIndex: 2, order: 6, status: "waiting"}),
    contest("k-2-0", {who: [{from: "k-1-0", takes: "winner"}, {from: "k-1-1", takes: "winner"}], roundIndex: 2, order: 7, status: "waiting", startsAtMillis: at(34)}),
  ],
  pools: [], placings: [],
};

/** The same board with one contest changed. */
export function withContest(board: EventBoardRecord, id: string, change: Partial<Contest>): EventBoardRecord {
  return {...board, contests: board.contests.map((row) => row.id === id ? {...row, ...change} : row)};
}

const poolRow = (name: string, place: number, won: number) => ({entryId: entry(name), place, played: 3, won, drawn: 0, lost: 3 - won,
  scored: won * 11, conceded: 20, points: won * 2, separatedByDraw: false});

/** Pools still on, the top two going through. */
export const poolBoard: EventBoardRecord = {
  ...matchBoard,
  progression: {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2, thirdPlace: false, matchMinutes: 18, changeoverMinutes: 2},
  contests: [
    contest("p-0-0", {who: ["Loud Cardigans", "Wobbly Ducks"], stage: "pool", poolIndex: 0, status: "called", startsAtMillis: at(-10)}),
    contest("p-0-1", {who: ["Loud Cardigans", "Brisk Otters"], stage: "pool", poolIndex: 0, order: 2, resourceUnitId: "court-4", startsAtMillis: at(14)}),
    contest("p-1-0", {who: ["Tall Teapots", "Pair 12"], stage: "pool", poolIndex: 1, order: 1, resourceUnitId: "court-2", startsAtMillis: at(12)}),
  ],
  pools: [
    {rows: [poolRow("Loud Cardigans", 1, 3), poolRow("Lob Goblins", 2, 2), poolRow("Wobbly Ducks", 3, 1), poolRow("Brisk Otters", 4, 0)]},
    {rows: [poolRow("Tall Teapots", 1, 3), poolRow("Spare Socks", 2, 2), poolRow("Two Left Feet", 3, 1), poolRow("Pair 12", 4, 0)]},
  ],
};

const teams = ["Night Bus", "Paper Boats", "Second Kettle", "Lost Umbrellas", "Quiet Printer", "Toast Office", "Slow Lift", "Odd Socks",
  "Borrowed Pens", "Rain Check"];
const turn = (index: number, status: Contest["status"], startsAtMillis: number): Contest => ({
  ...contest(`turn-${index}`, {who: [], stage: "turn", roundIndex: index, order: index, status, resourceUnitId: "stage", startsAtMillis,
    endsAtMillis: startsAtMillis + 5 * minute}), sides: [{entryId: `team-${index}`, fromContestId: null, takes: null}],
});

/** Teams on stage one after another, marked by judges. The third is on. */
export const stageBoard: EventBoardRecord = {
  progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 1}, result: {kind: "judged", minimumMark: 1, maximumMark: 10},
  startsAtMillis: at(-15), revealedAt: null, entries: teams.map((name, index) => ({entryId: `team-${index}`, name, withdrawn: false})),
  resources: [{id: "stage", label: "Main stage"}],
  contests: teams.map((_, index) => turn(index, index < 2 ? "reported" : index === 2 ? "called" : "scheduled", at(-15 + index * 6))),
  pools: [], placings: [],
};

/** The host has not sent anyone on yet. */
export const stageBeforeBoard: EventBoardRecord = {
  ...stageBoard, contests: stageBoard.contests.map((row, index) => ({...row, status: "scheduled", startsAtMillis: at(10 + index * 6)})),
};

/** Every mark is in and the host has revealed the places. */
export const revealedBoard: EventBoardRecord = {
  ...stageBoard, revealedAt: {seconds: 1},
  contests: stageBoard.contests.map((row, index) => ({...row, status: "final", scores: [Math.round(92 - index * 7) / 10]})),
  placings: teams.map((_, index) => ({entryId: `team-${index}`, place: index + 1})),
};
