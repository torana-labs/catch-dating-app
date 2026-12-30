import {describe, expect, it, vi} from "vitest";

vi.mock("../../../shared/firebase/firebase", () => ({}));
import {at, boardNow, contest, entry, matchBoard, poolBoard, revealedBoard, stageBoard, withContest} from "../../../stories/fixtures/eventMatches";
import {contestName, contestStageOf, decidesMatch, finalPlaces, knockoutRounds, minutesLeft, sideName, typedScores} from "./eventBoard";
import {pageOf, screenSide} from "./eventScreen";
import {guestHero, scoreTasks, turnsBefore} from "./guestMatches";
import {judgeSheet, markChoices, typedMark} from "./judging";
import type {PendingSend} from "./pendingSends";

const mine = new Set([entry("Loud Cardigans")]);
const semi = (over: Parameters<typeof withContest>[2]) => withContest(matchBoard, "k-1-0", over);
const reports = (...rows: Array<[string, number[]]>) => rows.map(([name, scores]) => ({entryId: entry(name), scores})) as never;

describe("an event's board", () => {
  it("shows matches or turns by how the event moves on, and nothing for the rest", () => {
    expect((["continuous", "rounds", "pools", "knockout", "poolsThenKnockout", "turns"] as const).map(contestStageOf))
      .toEqual([null, null, "match", "match", "match", "turn"]);
  });

  it("names a side by who plays, or by the court that decides it", () => {
    const [third, final] = matchBoard.contests.slice(-2);
    expect(contestName(matchBoard, final!)).toBe("Winner, Court 1 v Winner, Court 2");
    expect(sideName(matchBoard, third!.sides[0]!)).toBe("Loser, Court 1");
    expect(sideName(semi({status: "scheduled"}), final!.sides[0]!)).toBe("To be decided");
  });

  it("counts down from when a match really began, past zero when it runs over", () => {
    const on = matchBoard.contests.find(({id}) => id === "k-1-0")!;
    expect(minutesLeft(matchBoard, on, boardNow)).toBe(8);
    expect(minutesLeft(matchBoard, on, at(14))).toBe(-6);
    expect(minutesLeft(matchBoard, {...on, status: "scheduled"}, boardNow)).toBeNull();
  });

  it("names rounds from the final back and keeps third place apart", () => {
    const {rounds, thirdPlace} = knockoutRounds(matchBoard);
    expect(rounds.map(({name, contests}) => [name, contests.length])).toEqual([["Quarterfinals", 4], ["Semifinals", 2], ["Final", 1]]);
    expect(thirdPlace?.id).toBe("knockout-third");
  });

  it("takes only two whole scores, and a draw only where the event allows one", () => {
    expect(typedScores(["11", " 9 "])).toEqual([11, 9]);
    for (const typed of [["11", ""], ["1.5", "2"], ["-1", "2"], ["10000", "1"]]) expect(typedScores(typed)).toBeNull();
    expect(decidesMatch(matchBoard, [5, 5])).toBe(false);
    expect(decidesMatch({...matchBoard, result: {kind: "match", allowDraw: true}}, [5, 5])).toBe(true);
  });
});

describe("a guest's matches", () => {
  it("leads with the match on now, then the next one, then the final place", () => {
    expect(guestHero(matchBoard, mine)).toMatchObject({kind: "onNow", contest: {id: "k-1-0"}});
    expect(guestHero(poolBoard, new Set([entry("Brisk Otters")]))).toMatchObject({kind: "next", contest: {id: "p-0-1"}});
    expect(guestHero(revealedBoard, new Set(["team-4"]))).toMatchObject({kind: "place", place: 5});
    expect(guestHero(stageBoard, new Set(["team-0"]))).toMatchObject({kind: "turnDone"});
    expect(guestHero(matchBoard, new Set([entry("Pair 12")]))).toEqual({kind: "nothingNext"});
    expect(guestHero(matchBoard, new Set())).toEqual({kind: "notPlaying"});
  });

  it("counts the turns still ahead of a guest, the one on stage included", () => {
    expect(turnsBefore(stageBoard, stageBoard.contests[4]!)).toBe(2);
  });

  it("asks for a score, a yes to theirs, or patience, by who has sent what", () => {
    const kind = (board: typeof matchBoard, sends: PendingSend[] = [], now = boardNow) => scoreTasks(board, mine, sends, now).map((task) => task.kind);
    expect(kind(matchBoard)).toEqual(["enter"]);
    expect(kind(semi({status: "reported", reports: reports(["Tall Teapots", [9, 11]])}))).toEqual(["confirm"]);
    expect(kind(semi({status: "reported", reports: reports(["Loud Cardigans", [11, 9]])}))).toEqual(["sent"]);
    expect(kind(semi({status: "disputed", reports: reports(["Loud Cardigans", [11, 9]], ["Tall Teapots", [9, 11]])}))).toEqual(["disputed"]);
    expect(kind(semi({status: "final", scores: [11, 9]}))).toEqual([]);
    // Players may start before the host sends them on, but not before the time.
    expect(kind(semi({status: "scheduled", startsAtMillis: at(5)}))).toEqual([]);
    expect(kind(semi({status: "scheduled", startsAtMillis: at(5)}), [], at(5))).toEqual(["enter"]);
    expect(kind(matchBoard, [{kind: "score", id: "one", payload: {eventId: "e", contestId: "k-1-0", sideEntryIds: ["a", "b"], scores: [1, 2]}}]))
      .toEqual(["unsent"]);
    expect(kind({...matchBoard, result: {kind: "none"}})).toEqual([]);
  });
});

describe("a judge's sheet", () => {
  it("holds whoever has been on, the latest first, and puts an unsent mark over the saved one", () => {
    const sheet = judgeSheet(stageBoard, {"team-2": {mark: 4, note: "Calm"}},
      [{kind: "mark", id: "one", payload: {eventId: "e", entryId: "team-2", mark: 8}}])!;
    expect(sheet.begun.map(({entryId, mark, unsent}) => [entryId, mark, unsent])).toEqual([["team-2", 8, true], ["team-1", null, false], ["team-0", null, false]]);
    expect(sheet.onStage?.entryId).toBe("team-2");
    expect(sheet.next?.id).toBe("turn-3");
    expect(judgeSheet(matchBoard, {}, [])).toBeNull();
    expect(judgeSheet(revealedBoard, {}, [])?.revealed).toBe(true);
  });

  it("offers buttons for a short range and a checked number for a long one", () => {
    expect(markChoices({minimum: 1, maximum: 5})).toEqual([1, 2, 3, 4, 5]);
    expect(markChoices({minimum: 0, maximum: 100})).toBeNull();
    expect(["7", "11", "", "7.5"].map((value) => typedMark(value, {minimum: 1, maximum: 10}))).toEqual([7, null, null, null]);
  });
});

describe("the big screen", () => {
  it("shows pools while they are on, then the bracket with third place under the final", () => {
    expect(screenSide(poolBoard, 0)).toEqual({kind: "pools", pools: [0, 1]});
    const side = screenSide(matchBoard, 0);
    expect(side.kind === "bracket" && side.rounds.map(({name, contests}) => [name, contests.length]))
      .toEqual([["Quarterfinals", 4], ["Semifinals", 2], ["Final", 2]]);
    expect(screenSide(revealedBoard, 0)).toEqual({kind: "places"});
    expect(finalPlaces(revealedBoard)[0]).toMatchObject({name: "Night Bus", place: 1, mark: 9.2});
  });

  it("turns the page on a list too long for the screen", () => {
    const rows = [1, 2, 3, 4, 5];
    expect([0, 20_000, 40_000, 60_000].map((now) => pageOf(rows, 2, now))).toEqual([[1, 2], [3, 4], [5], [1, 2]]);
  });

  it("starts a long stage order beside whoever is on", () => {
    const turns = Array.from({length: 30}, (_, index) => ({...contest(`turn-${index}`, {who: [], stage: "turn", order: index}),
      status: index < 20 ? "reported" as const : "scheduled" as const}));
    const side = screenSide({...stageBoard, contests: turns}, 0);
    expect(side.kind === "turns" && [side.turns[0]?.position, side.turns.length]).toEqual([17, 14]);
  });
});
