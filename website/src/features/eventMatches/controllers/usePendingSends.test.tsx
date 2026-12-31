import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

const firebase = vi.hoisted(() => ({reportEventContestResult: vi.fn(), saveEventContestMark: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => firebase);
import {readPendingSends} from "../model/pendingSends";
import {usePendingSends} from "./usePendingSends";

const payload = {eventId: "one", contestId: "final", sideEntryIds: ["a", "b"], scores: [11, 9]};
const open = (uid: string | null = "asha") => renderHook(({who}) => usePendingSends("one", who, "It didn't send."), {initialProps: {who: uid}});
const offline = Object.assign(new Error("offline"), {code: "functions/unavailable"});

beforeEach(() => { window.localStorage.clear(); firebase.reportEventContestResult.mockReset(); firebase.saveEventContestMark.mockReset(); });
afterEach(cleanup);

it("keeps a score on the device until the server has it", async () => {
  firebase.reportEventContestResult.mockRejectedValue(offline);
  const {result, unmount} = open();
  act(() => result.current.send({kind: "score", payload}));
  await waitFor(() => expect(result.current.busy).toBe(false));
  expect(result.current.sends).toHaveLength(1);
  expect(result.current.problem).toBe("");
  // A reload finds it again and sends it.
  unmount();
  firebase.reportEventContestResult.mockResolvedValue({});
  const next = open();
  await waitFor(() => expect(next.result.current.sends).toEqual([]));
  expect(firebase.reportEventContestResult).toHaveBeenLastCalledWith(payload);
  expect(readPendingSends("one", "asha")).toEqual([]);
});

it("sends again when the connection is back, only the latest score for a match", async () => {
  firebase.reportEventContestResult.mockRejectedValue(offline);
  const {result} = open();
  act(() => result.current.send({kind: "score", payload}));
  await waitFor(() => expect(result.current.busy).toBe(false));
  act(() => result.current.send({kind: "score", payload: {...payload, scores: [11, 7]}}));
  await waitFor(() => expect(result.current.busy).toBe(false));
  expect(result.current.sends.map((send) => send.kind === "score" && send.payload.scores)).toEqual([[11, 7]]);
  firebase.reportEventContestResult.mockClear().mockResolvedValue({});
  act(() => { window.dispatchEvent(new Event("online")); });
  await waitFor(() => expect(result.current.sends).toEqual([]));
  expect(firebase.reportEventContestResult).toHaveBeenCalledExactlyOnceWith({...payload, scores: [11, 7]});
});

it("drops what the server refuses and says why, then sends the rest", async () => {
  firebase.reportEventContestResult.mockRejectedValue(Object.assign(new Error("This match is over."), {code: "functions/failed-precondition"}));
  firebase.saveEventContestMark.mockResolvedValue({});
  const {result} = open();
  act(() => {
    result.current.send({kind: "score", payload});
    result.current.send({kind: "mark", payload: {eventId: "one", entryId: "a", mark: 8}});
  });
  await waitFor(() => expect(result.current.sends).toEqual([]));
  expect(result.current.problem).not.toBe("");
  expect(firebase.saveEventContestMark).toHaveBeenCalledTimes(1);
});

it("never sends one person's score as someone else", async () => {
  firebase.reportEventContestResult.mockRejectedValue(offline);
  const {result, rerender} = open();
  act(() => result.current.send({kind: "score", payload}));
  await waitFor(() => expect(result.current.busy).toBe(false));
  firebase.reportEventContestResult.mockClear();
  rerender({who: "dev"});
  expect(result.current.sends).toEqual([]);
  expect(firebase.reportEventContestResult).not.toHaveBeenCalled();
  expect(readPendingSends("one", "asha")).toHaveLength(1);
});
