import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {MemoryRouter, Route, Routes} from "react-router";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

type Watch = {next: (value: unknown) => void; fail: (error: Error) => void};
const firebase = vi.hoisted(() => ({
  watchEventProgressionKind: vi.fn(), watchEventBoard: vi.fn(), watchOwnEventMarks: vi.fn(), watchWebsiteAccountAuthState: vi.fn(),
  manageWebsiteEventEntry: vi.fn(), reportEventContestResult: vi.fn(), saveEventContestMark: vi.fn(), getEventScreen: vi.fn(),
  signOutWebsiteAccount: vi.fn(),
}));
vi.mock("../../../shared/firebase/firebase", () => firebase);
vi.mock("../../account/ui/SignInSheet", () => ({SignInButton: ({label}: {label: string}) => <span>{label}</span>}));
import {eventScreenCopy, guestMatchesCopy as guestCopy, judgeCopy} from "../../../content/eventMatches";
import {at, boardNow, entry, matchBoard, stageBoard} from "../../../stories/fixtures/eventMatches";
import {EventScreenPage} from "./EventScreenPage";
import {GuestMatches} from "./GuestMatches";
import {JudgeScoringPage} from "./JudgeScoringPage";

let boards: Watch[] = [];
const refused = Object.assign(new Error("no"), {code: "permission-denied"});
const open = (page: React.ReactNode, path = "/", at = "/") => render(
  <QueryClientProvider client={new QueryClient()}><MemoryRouter initialEntries={[at]}><Routes><Route element={page} path={path} /></Routes></MemoryRouter></QueryClientProvider>);
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});

beforeEach(() => {
  vi.useFakeTimers({now: boardNow, toFake: ["Date", "setTimeout", "clearTimeout", "setInterval", "clearInterval"], shouldAdvanceTime: true});
  window.localStorage.clear();
  boards = [];
  for (const mock of Object.values(firebase)) mock.mockReset();
  firebase.watchEventBoard.mockImplementation(async (_event: string, next: Watch["next"], fail: Watch["fail"]) => {
    boards.push({next, fail}); return () => undefined;
  });
  firebase.watchEventProgressionKind.mockImplementation(async (_event: string, next: Watch["next"]) => { next("knockout"); return () => undefined; });
  firebase.watchOwnEventMarks.mockImplementation(async (_event: string, _uid: string, next: Watch["next"]) => { next({}); return () => undefined; });
  firebase.watchWebsiteAccountAuthState.mockImplementation((next: Watch["next"]) => {
    next({uid: "judge", phoneNumber: "+919999900000"}); return () => undefined;
  });
  firebase.manageWebsiteEventEntry.mockResolvedValue({playing: [{entryId: entry("Loud Cardigans"), name: "Loud Cardigans", memberNames: ["Asha", "Dev"]}]});
  firebase.reportEventContestResult.mockResolvedValue({});
  firebase.saveEventContestMark.mockResolvedValue({});
});
afterEach(() => { cleanup(); vi.useRealTimers(); });
const board = async (index: number, value: unknown) => {
  await waitFor(() => expect(boards.length).toBeGreaterThan(index));
  act(() => boards[index]!.next(value));
};

it("lets a guest in once the host shows the matches, then sends their score with both sides", async () => {
  open(<GuestMatches eventId="sunday" format="courts" uid="asha" />);
  await waitFor(() => expect(boards).toHaveLength(1));
  act(() => boards[0]!.fail(refused));
  expect(await screen.findByText(guestCopy.notYet.match.title)).toBeTruthy();
  await act(() => vi.advanceTimersByTimeAsync(20_000));
  // Asking again is not news.
  expect(screen.getByText(guestCopy.notYet.match.title)).toBeTruthy();
  await board(1, matchBoard);
  const first = await screen.findByRole("textbox", {name: "Loud Cardigans"}).catch(() => screen.getByRole("spinbutton", {name: "Loud Cardigans"}));
  fireEvent.change(first, {target: {value: "9"}});
  fireEvent.click(button(guestCopy.send));
  expect(screen.getByText(guestCopy.bothScores)).toBeTruthy();
  fireEvent.change(screen.getByLabelText("Tall Teapots"), {target: {value: "11"}});
  fireEvent.click(button(guestCopy.send));
  await waitFor(() => expect(firebase.reportEventContestResult).toHaveBeenCalledExactlyOnceWith({eventId: "sunday", contestId: "k-1-0",
    sideEntryIds: [entry("Loud Cardigans"), entry("Tall Teapots")], scores: [9, 11]}));
});

it("leaves an event that moves on another way as it was", async () => {
  firebase.watchEventProgressionKind.mockImplementation(async (_event: string, next: Watch["next"]) => { next("rounds"); return () => undefined; });
  open(<GuestMatches eventId="sunday" format={null} otherwise="Round one" uid="asha" />);
  expect(await screen.findByText("Round one")).toBeTruthy();
  expect(firebase.watchEventBoard).not.toHaveBeenCalled();
});

it("keeps the team a judge is marking open when the next one goes on stage", async () => {
  open(<JudgeScoringPage />, "/judge/:eventId", "/judge/demo");
  await board(0, stageBoard);
  fireEvent.change(await screen.findByLabelText(judgeCopy.note), {target: {value: "Clear"}});
  await board(0, {...stageBoard, contests: stageBoard.contests.map((row, index) => index === 2 ? {...row, status: "reported"} :
    index === 3 ? {...row, status: "called", startsAtMillis: at(0)} : row)});
  expect(screen.getByRole("heading", {level: 1, name: "Second Kettle"})).toBeTruthy();
  fireEvent.click(button(judgeCopy.save));
  expect(screen.getByText(judgeCopy.markHint(1, 10))).toBeTruthy();
  fireEvent.click(screen.getByRole("radio", {name: "8"}));
  fireEvent.click(button(judgeCopy.save));
  await waitFor(() => expect(firebase.saveEventContestMark).toHaveBeenCalledExactlyOnceWith({eventId: "demo", entryId: "team-2", mark: 8, note: "Clear"}));
  expect(screen.getByRole("heading", {level: 1, name: "Lost Umbrellas"})).toBeTruthy();
});

it("tells someone the host hasn't added which number to ask for", async () => {
  open(<JudgeScoringPage />, "/judge/:eventId", "/judge/demo");
  await waitFor(() => expect(boards).toHaveLength(1));
  act(() => boards[0]!.fail(refused));
  expect(await screen.findByText(judgeCopy.notJudgeBody("+919999900000"))).toBeTruthy();
  fireEvent.click(button(judgeCopy.checkAgain));
  await board(1, stageBoard);
  expect(await screen.findByRole("heading", {level: 1, name: "Second Kettle"})).toBeTruthy();
});

it("keeps the big screen's last picture through a lost connection, and says when a link is dead", async () => {
  firebase.getEventScreen.mockResolvedValueOnce({title: "Sunday Doubles", board: matchBoard});
  firebase.getEventScreen.mockRejectedValue(Object.assign(new Error("offline"), {code: "functions/unavailable"}));
  open(<EventScreenPage />, "/screen/:eventId/:token", "/screen/sunday/secret");
  expect(await screen.findByRole("heading", {level: 1, name: "Sunday Doubles"})).toBeTruthy();
  expect(firebase.getEventScreen).toHaveBeenCalledWith({eventId: "sunday", token: "secret"});
  await act(() => vi.advanceTimersByTimeAsync(65_000));
  expect(screen.getByRole("heading", {level: 1, name: "Sunday Doubles"})).toBeTruthy();
  expect(screen.getByText(/This screen is offline/u)).toBeTruthy();
  firebase.getEventScreen.mockRejectedValue(Object.assign(new Error("gone"), {code: "functions/not-found"}));
  await act(() => vi.advanceTimersByTimeAsync(16_000));
  expect(await screen.findByText(eventScreenCopy.goneTitle)).toBeTruthy();
});
