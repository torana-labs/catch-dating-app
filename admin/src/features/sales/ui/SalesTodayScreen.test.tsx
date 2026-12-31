import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {SalesTodayScreen, type SalesTodayModel} from "./SalesTodayScreen";

afterEach(cleanup);

const draw = (messages: SalesTodayModel["messages"], overrides: Partial<SalesTodayModel> = {}, selectedTaskId: string | null = null) =>
  render(<SalesTodayScreen selectedTaskId={selectedTaskId} onSelect={vi.fn()} model={{
  loadState: "ready", scope: "week", setScope: vi.fn(), kind: null, setKind: vi.fn(), rows: [], counts: {due: 0, week: 0, later: 0, kinds: {}},
  selected: null, nextTask: null, position: null, account: null, names: new Map(), messages, ...overrides} as unknown as SalesTodayModel} />);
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

it("puts website leads on Today by their follow-up day, and opens the lead", () => {
  const onOpen = vi.fn();
  const day = 86_400_000;
  const lead = (itemId: string, days: number) => ({itemId, title: `Lead ${itemId}`, assigneeName: "Riya Sharma",
    followUpAt: new Date(Date.now() + days * day).toISOString()});
  const leads = {rows: [lead("late", -3), lead("soon", 2), lead("far", 30)], isFailed: false, retry: vi.fn(), onOpen};
  draw(null, {leads});
  expect(screen.getByText("Overdue · Riya Sharma")).toBeTruthy();
  expect(screen.queryByText("Nothing due")).toBeNull();
  expect(screen.queryByText("Lead far")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: /Lead soon/u}));
  expect(onOpen).toHaveBeenCalledWith("soon");
  cleanup();
  draw(null, {leads, scope: "later"});
  expect(screen.getByText("Lead far")).toBeTruthy();
  cleanup();
  draw(null, {leads: {...leads, rows: [], isFailed: true}});
  expect(screen.getByText("Leads to follow up could not be loaded")).toBeTruthy();
  expect(screen.queryByText("Nothing due")).toBeNull();
});

it("says when the messages in hand could not be loaded", () => {
  const retryInHand = vi.fn();
  draw({approvals: {approvals: [], waiting: 0}, approvalsFailed: false, retryApprovals: vi.fn(), inHand: [], inHandFailed: true, retryInHand, onOpen: vi.fn()});
  expect(screen.getByText("Messages to send could not be loaded")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retryInHand).toHaveBeenCalled();
});

it("never says nothing is due, or counts 0, when tasks could not be loaded", () => {
  const retry = vi.fn();
  draw(null, {loadState: "error", retry}, "t1");
  expect(screen.getByText("Tasks could not be loaded")).toBeTruthy();
  expect(screen.getByText("This task could not be loaded")).toBeTruthy();
  expect(screen.queryByText(/Nothing due|Pick a task|^0$/u)).toBeNull();
  fireEvent.click(screen.getAllByRole("button", {name: "Try again"})[0]!);
  expect(retry).toHaveBeenCalled();
});

it("says a task's host could not be loaded instead of waiting forever", () => {
  const retryAccount = vi.fn();
  const task = {taskId: "t1", organizerId: "harbor", kind: "reply", title: "Answer them", dueAt: null, ownerUid: "riya", status: "open",
    revision: 1} as unknown as NonNullable<SalesTodayModel["selected"]>;
  draw(null, {rows: [task], selected: task, accountFailed: true, retryAccount}, "t1");
  expect(screen.getByText("This host's history could not be loaded")).toBeTruthy();
  expect(screen.queryByText("…")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retryAccount).toHaveBeenCalled();
});
