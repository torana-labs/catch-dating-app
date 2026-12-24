import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {SalesTodayScreen, type SalesTodayModel} from "./SalesTodayScreen";

afterEach(cleanup);

const draw = (messages: SalesTodayModel["messages"]) => render(<SalesTodayScreen selectedTaskId={null} onSelect={vi.fn()} model={{
  loadState: "ready", scope: "week", setScope: vi.fn(), kind: null, setKind: vi.fn(), rows: [], counts: {due: 0, week: 0, later: 0, kinds: {}},
  selected: null, nextTask: null, position: null, account: null, names: new Map(), messages} as unknown as SalesTodayModel} />);
const approval = (id: string) => ({draftId: `draft-${id}`, organizerName: `Club ${id}`, sendText: `Hello ${id}.\nMore.`});
const waiting = {approvals: ["a", "b", "c", "d"].map(approval), waiting: 9, moreWaiting: false} as unknown as NonNullable<SalesTodayModel["messages"]>["approvals"];

it("puts the messages waiting for approval and the ones in hand on Today", () => {
  const onOpen = vi.fn();
  draw({approvals: waiting, approvalsFailed: false, retryApprovals: vi.fn(), onOpen,
    inHand: [{draftId: "draft-z", organizerName: "Club z"}] as unknown as NonNullable<SalesTodayModel["messages"]>["inHand"]});
  expect(screen.getByText("Club a, Club b and 7 more")).toBeTruthy();
  // It opens on the oldest message, ready to decide.
  fireEvent.click(screen.getByRole("button", {name: /9 messages to approve/u}));
  expect(onOpen).toHaveBeenLastCalledWith({draftId: "draft-a"});
  fireEvent.click(screen.getByRole("button", {name: /1 message to send and report/u}));
  expect(onOpen).toHaveBeenLastCalledWith("send");
});

it("draws nothing when nothing waits, and says when it can't tell", () => {
  const retryApprovals = vi.fn();
  const none = {approvals: {approvals: [], waiting: 0, moreWaiting: false}, approvalsFailed: false, retryApprovals, inHand: [], onOpen: vi.fn()};
  draw(none);
  expect(screen.queryByText(/essages/u)).toBeNull();
  cleanup();
  draw({...none, approvals: null, approvalsFailed: true});
  expect(screen.getByText("Messages to approve could not be loaded")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retryApprovals).toHaveBeenCalled();
  cleanup();
  draw(null);
  expect(screen.queryByText(/essages/u)).toBeNull();
});
