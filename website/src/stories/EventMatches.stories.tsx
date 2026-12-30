import {CatchPaneLayout, CatchRoot, CatchStack} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ComponentProps} from "react";
import {expect, within} from "storybook/test";
import {eventScreenCopy, guestMatchesCopy, judgeCopy} from "../content/eventMatches";
import type {GuestMatchesController} from "../features/eventMatches/controllers/useGuestMatches";
import type {EventScreenController} from "../features/eventMatches/controllers/useEventScreen";
import type {JudgeScoringController} from "../features/eventMatches/controllers/useJudgeScoring";
import {judgeSheet} from "../features/eventMatches/model/judging";
import type {PendingSend} from "../features/eventMatches/model/pendingSends";
import {EventScreenView} from "../features/eventMatches/ui/EventScreenPage";
import {GuestMatchesView} from "../features/eventMatches/ui/GuestMatches";
import {JudgeScoringView} from "../features/eventMatches/ui/JudgeScoringPage";
import type {EventBoardRecord, EventContestMarks} from "../shared/firebase/firebase";
import {at, boardNow, entry, matchBoard, poolBoard, revealedBoard, stageBeforeBoard, stageBoard, withContest} from "./fixtures/eventMatches";

// An event's matches and stage turns: the guest's part of the live page, the
// judge's page and the big screen. Drawn to the approved step 7 boards; every
// name is made up.
const noop = () => undefined;
const viewports = {
  matchesPhone: {name: "Matches · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  matchesScreen: {name: "Big screen · 1920", styles: {width: "1920px", height: "1080px"}, type: "desktop"},
} as const;
const meta = {
  title: "Marketing Website/Event matches",
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "matchesPhone", isRotated: false}},
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

const guestStates = ["next-match", "enter-score", "confirm-score", "waiting", "disputed", "unsent", "pools", "stage-turn", "final-place",
  "empty", "loading", "offline", "failed"];
const judgeStates = ["signed-out", "not-a-judge", "nobody-on-stage", "on-stage", "marked", "unsent", "revealed", "loading", "offline", "failed"];
const screenStates = ["bracket", "pools", "stage-order", "final-places", "empty", "loading", "offline", "gone", "failed"];

const pair = (name: string, ...memberNames: string[]) => [{entryId: entry(name), name, memberNames}];
const guest = (over: Partial<GuestMatchesController>, format: ComponentProps<typeof GuestMatchesView>["format"] = "courts"): Story => {
  const playing = over.playing ?? pair("Loud Cardigans", "Asha Rao", "Dev Menon");
  const controller: GuestMatchesController = {
    eventId: "sunday-doubles", board: matchBoard, mine: new Set(playing.map(({entryId}) => entryId)), playing, now: boardNow,
    offlineSince: null, queue: {sends: [], busy: false, problem: "", send: noop}, stage: "match", status: "ready", retry: noop, ...over,
  };
  return {render: () => (
    <CatchRoot format={format ?? undefined} theme="night">
      <CatchPaneLayout main={<CatchStack gap={16}><GuestMatchesView controller={controller} format={format} /></CatchStack>} pattern="reading" />
    </CatchRoot>
  )};
};
const reported = (...reports: Array<[string, number[]]>) => withContest(matchBoard, "k-1-0",
  {status: reports.length > 1 ? "disputed" : "reported", reports: reports.map(([name, scores]) => ({entryId: entry(name), scores})) as never});
const onStage: Partial<GuestMatchesController> = {board: stageBoard, stage: "turn", playing: [{entryId: "team-4", name: "Quiet Printer", memberNames: ["Asha Rao", "Dev Menon"]}]};

export const NextMatch: Story = {
  ...guest({board: poolBoard, playing: pair("Tall Teapots", "Asha Rao", "Dev Menon")}),
  parameters: {catchComponent: {id: "event_guest_matches", states: guestStates}},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByText(guestMatchesCopy.nextMatch)).toBeVisible();
  },
};
export const EnterScore: Story = guest({});
export const ConfirmScore: Story = guest({board: reported(["Tall Teapots", [9, 11]])});
export const WaitingForThem: Story = guest({board: reported(["Loud Cardigans", [11, 9]])});
export const ScoresDiffer: Story = guest({board: reported(["Loud Cardigans", [11, 9]], ["Tall Teapots", [9, 11]])});
const unsent: PendingSend = {kind: "score", id: "one", payload: {eventId: "sunday-doubles", contestId: "k-1-0",
  sideEntryIds: [entry("Loud Cardigans"), entry("Tall Teapots")], scores: [11, 9]}};
export const ScoreNotSent: Story = guest({offlineSince: at(-2), queue: {sends: [unsent], busy: false, problem: "", send: noop}});
export const StageTurn: Story = guest(onStage, null);
export const FinalPlace: Story = guest({...onStage, board: revealedBoard}, null);
export const NoMatchYet: Story = guest({status: "notYet", board: null});
export const MatchesLoading: Story = guest({status: "loading", board: null});
export const MatchesFailed: Story = guest({status: "failed", board: null});

const judge = (over: Partial<JudgeScoringController> & {marks?: EventContestMarks; sends?: PendingSend[]}): Story => {
  const {marks = {"team-0": {mark: 7, note: null}}, sends = [], ...rest} = over;
  const board = (rest.board ?? stageBoard) as EventBoardRecord;
  const controller: JudgeScoringController = {
    phase: "ready", phone: "+919999900000", board, sheet: judgeSheet(board, marks, sends), now: boardNow, offlineSince: null,
    busy: false, problem: "", save: noop, retry: noop, changeAccount: noop, ...rest,
  };
  return {render: () => <JudgeScoringView controller={controller} />};
};
export const JudgeOnStage: Story = {
  ...judge({}),
  parameters: {catchRoute: {id: "event_judging", path: "/judge/:eventId/", reviewStates: judgeStates,
    stateCoverage: {storybook: judgeStates, manual: []}}},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("button", {name: judgeCopy.save})).toBeEnabled();
  },
};
export const JudgeWideRange: Story = judge({board: {...stageBoard, result: {kind: "judged", minimumMark: 0, maximumMark: 100}}});
export const JudgeMarked: Story = judge({marks: {"team-2": {mark: 8, note: null}}});
export const JudgeMarkNotSent: Story = judge({offlineSince: at(-1), sends: [{kind: "mark", id: "one",
  payload: {eventId: "demo-day", entryId: "team-2", mark: 8}}]});
export const JudgeNobodyYet: Story = judge({board: stageBeforeBoard, marks: {}});
export const JudgeRevealed: Story = judge({board: revealedBoard});
export const JudgeSignedOut: Story = judge({phase: "signedOut"});
export const JudgeNotAdded: Story = judge({phase: "notJudge"});
export const JudgeLoading: Story = judge({phase: "loading"});
export const JudgeFailed: Story = judge({phase: "failed"});

const screen = (board: EventBoardRecord | null, over: Partial<EventScreenController> = {}): Story => ({
  globals: {viewport: {value: "matchesScreen", isRotated: false}},
  render: () => <EventScreenView controller={{screen: {title: board?.progression.kind === "turns" ? "Kettle Demo Day" : "Sunday Doubles", board},
    now: boardNow, offlineSince: null, status: "ready", ...over}} />,
});
export const ScreenBracket: Story = {
  ...screen(matchBoard),
  parameters: {catchRoute: {id: "event_screen", path: "/screen/:eventId/:token/", reviewStates: screenStates,
    stateCoverage: {storybook: screenStates, manual: []}}},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("heading", {level: 1, name: "Sunday Doubles"})).toBeVisible();
  },
};
export const ScreenPools: Story = screen(poolBoard);
export const ScreenStageOrder: Story = screen(stageBoard);
export const ScreenFinalPlaces: Story = screen(revealedBoard);
export const ScreenComingSoon: Story = {...screen(null), play: async ({canvasElement}) => {
  await expect(within(canvasElement).getByText(eventScreenCopy.soon.title)).toBeVisible();
}};
export const ScreenOffline: Story = screen(matchBoard, {offlineSince: at(-4)});
export const ScreenGone: Story = screen(null, {status: "gone", screen: null});
export const ScreenFailed: Story = screen(null, {status: "failed", screen: null});
export const ScreenLoading: Story = screen(null, {status: "loading", screen: null});
