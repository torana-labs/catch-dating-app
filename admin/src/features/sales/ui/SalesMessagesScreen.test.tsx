import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {useState} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {SalesApproval} from "../api/salesApprovalsRepository";
import {useSalesApprovalsController} from "../controllers/useSalesApprovalsController";
import type {SalesOutreachController} from "../controllers/useSalesOutreachController";
import {SalesMessagesScreen} from "./SalesMessagesScreen";

const repository = vi.hoisted(() => ({listSalesApprovals: vi.fn(), reviewSalesApproval: vi.fn()}));
vi.mock("../api/salesApprovalsRepository", () => repository);

const message = (id: string, name: string, overrides: Partial<SalesApproval> = {}): SalesApproval => ({draftId: `draft-${id}`, organizerId: `org-${id}`,
  organizerName: name, contactName: null, channel: "instagram_dm", recipient: `${id}.club`, subject: null, text: `Hello ${name}.`,
  sendText: `Hello ${name}.\n\nhttps://example.com/${id}`, contentHash: id.repeat(64), edited: false, purpose: "first_message",
  evidence: [{claim: "They host monthly", sources: [{sourceRef: `https://example.com/events-${id}`, observedAt: "2026-12-18T09:00:00.000Z",
    excerpt: "First Friday"}]}], problem: null, createdAt: "2026-12-20T09:00:00.000Z", ...overrides});
const outreach = {status: {data: {waiting: 1, unconfirmed: {count: 1, items: []}}}, items: []} as unknown as SalesOutreachController;
let waiting: SalesApproval[];

afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  waiting = [message("a", "Lantern Club"), message("b", "Harbor Walks")];
  repository.listSalesApprovals.mockImplementation(async () => ({approvals: waiting, waiting: waiting.length, moreWaiting: false}));
  repository.reviewSalesApproval.mockImplementation(async ({draftId}: {draftId: string}) => {
    waiting = waiting.filter((row) => row.draftId !== draftId);
  });
});

function Harness({onError, first}: {onError: (message: string | null) => void; first: string | null}) {
  const [selected, setSelected] = useState(first);
  const approvals = useSalesApprovalsController({selectedDraftId: selected, onSelect: setSelected, onError, onNotice: vi.fn()});
  return <SalesMessagesScreen approvals={approvals} outreach={outreach} view="approve" onView={vi.fn()} selectedDraftId={selected}
    onSelect={setSelected} />;
}
const draw = (first: string | null = "draft-a", onError = vi.fn()) => {
  const {wrapper} = createQueryHarness();
  render(<Harness onError={onError} first={first} />, {wrapper});
  return onError;
};
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});

it("approves the exact text and recipient on screen, then opens the next one until none are left", async () => {
  draw();
  expect(await screen.findByText("https://example.com/a")).toBeTruthy();
  expect(screen.getByText("They host monthly")).toBeTruthy();
  expect(screen.getByText("Then Harbor Walks · 1 left")).toBeTruthy();
  fireEvent.click(button("Approve"));
  await screen.findByText("https://example.com/b");
  expect(repository.reviewSalesApproval.mock.calls[0]?.[0]).toMatchObject({draftId: "draft-a", expectedContentHash: "a".repeat(64),
    recipient: "a.club", factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"});
  await waitFor(() => expect(button("Approve").disabled).toBe(false));
  await screen.findByText("This is the last one");
  fireEvent.click(button("Approve"));
  expect(await screen.findByText("Nothing to approve")).toBeTruthy();
  expect(repository.reviewSalesApproval).toHaveBeenCalledTimes(2);
});

it("sends a message back only with a reason, which goes with it", async () => {
  draw();
  await screen.findByText("https://example.com/a");
  expect(button("Send back").disabled).toBe(true);
  fireEvent.change(screen.getByLabelText("To send it back, say why"), {target: {value: " Name their next event "}});
  fireEvent.click(button("Send back"));
  await waitFor(() => expect(repository.reviewSalesApproval.mock.calls[0]?.[0]).toMatchObject({draftId: "draft-a", decision: "reject",
    reason: "Name their next event", expectedContentHash: "a".repeat(64)}));
  await screen.findByText("https://example.com/b");
  // A reason written for one message never carries over to the next.
  expect((screen.getByLabelText("To send it back, say why") as HTMLInputElement).value).toBe("");
});

it("an edited message stays open and still needs approving", async () => {
  repository.reviewSalesApproval.mockImplementation(async ({text}: {text: string}) => {
    waiting = [message("a", "Lantern Club", {text, sendText: `${text}\n\nhttps://example.com/a`, contentHash: "c".repeat(64), edited: true}), waiting[1]!];
  });
  draw();
  await screen.findByText("https://example.com/a");
  fireEvent.click(button("Edit"));
  expect(button("Save").disabled).toBe(true);
  expect(screen.queryByRole("button", {name: "Approve"})).toBeNull();
  fireEvent.change(screen.getByRole("textbox", {name: /^Message/u}), {target: {value: "Hi Lantern Club."}});
  fireEvent.click(button("Save"));
  expect(await screen.findByText("Hi Lantern Club.")).toBeTruthy();
  expect(repository.reviewSalesApproval.mock.calls[0]?.[0]).toMatchObject({decision: "edit", text: "Hi Lantern Club."});
  expect(await screen.findByText("Edited since they were drafted")).toBeTruthy();
  repository.reviewSalesApproval.mockResolvedValue(undefined);
  await waitFor(() => expect(button("Approve").disabled).toBe(false));
  fireEvent.click(button("Approve"));
  await waitFor(() => expect(repository.reviewSalesApproval.mock.calls[1]?.[0]).toMatchObject({expectedContentHash: "c".repeat(64)}));
});

it("a message that can't be approved says why and offers only to edit or send it back", async () => {
  waiting = [message("a", "Lantern Club", {problem: "The evidence is out of date."})];
  draw();
  expect((await screen.findByRole("alert")).textContent).toBe("This can't be approved now. The evidence is out of date.");
  expect(button("Approve").disabled).toBe(true);
});

it("shows whether the message carries a tracked link before it is approved", async () => {
  waiting = [message("a", "Lantern Club", {link: "https://example.com/go/Ab3dEf6hIj9k", linkNotice: null}),
    message("b", "Harbor Walks", {link: null, linkNotice: "too_long"}), message("c", "Quiet Hour", {link: null, linkNotice: null}), message("d", "Tide Club")];
  draw();
  expect(await screen.findByText("At the end of the message. Opens are recorded once it's approved.")).toBeTruthy();
  fireEvent.click(button("Next message"));
  expect(await screen.findByText("None. The message is too long to add one.")).toBeTruthy();
  fireEvent.click(button("Next message"));
  expect(await screen.findByText("None. Opens aren't recorded for this message.")).toBeTruthy();
  fireEvent.click(button("Next message"));
  await screen.findByText("https://example.com/d");
  expect(screen.queryByText("Tracked link")).toBeNull();
});

it("a refused approval keeps the message open, says why and shows what is there now", async () => {
  repository.reviewSalesApproval.mockImplementation(async () => {
    waiting = [message("a", "Lantern Club", {recipient: "new.example"}), waiting[1]!];
    throw new Error("The recipient changed since you opened this message.");
  });
  const onError = draw();
  await screen.findByText("https://example.com/a");
  fireEvent.click(button("Approve"));
  await waitFor(() => expect(onError).toHaveBeenLastCalledWith("The recipient changed since you opened this message."));
  expect((await screen.findAllByText("@new.example on Instagram")).length).toBeGreaterThan(0);
});

it("tells a failed read from an empty queue", async () => {
  repository.listSalesApprovals.mockRejectedValue(new Error("Offline"));
  draw(null);
  expect(await screen.findByText("Messages could not be loaded")).toBeTruthy();
  expect(screen.queryByText("Nothing to approve")).toBeNull();
  repository.listSalesApprovals.mockResolvedValue({approvals: [], waiting: 0, moreWaiting: false});
  fireEvent.click(button("Try again"));
  expect(await screen.findByText("Nothing to approve")).toBeTruthy();
});

it("says an open message could not be loaded, never that it was already decided", async () => {
  repository.listSalesApprovals.mockRejectedValue(new Error("Offline"));
  draw("draft-a");
  expect(await screen.findByText("This message could not be loaded")).toBeTruthy();
  expect(screen.queryByText(/isn't waiting any more|Pick a message/u)).toBeNull();
  repository.listSalesApprovals.mockResolvedValue({approvals: waiting, waiting: 2, moreWaiting: false});
  fireEvent.click(screen.getAllByRole("button", {name: "Try again"}).at(-1)!);
  expect(await screen.findByText("https://example.com/a")).toBeTruthy();
});
