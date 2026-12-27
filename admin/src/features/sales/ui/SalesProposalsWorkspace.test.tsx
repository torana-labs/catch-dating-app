import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {useState} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {SalesProposal} from "../api/salesProposalsRepository";
import type {SalesOutreachController} from "../controllers/useSalesOutreachController";
import {useSalesApprovalsController} from "../controllers/useSalesApprovalsController";
import {useSalesProposalsController} from "../controllers/useSalesProposalsController";
import {SalesMessagesScreen} from "./SalesMessagesScreen";

const repository = vi.hoisted(() => ({listSalesProposals: vi.fn(), reviewSalesProposal: vi.fn()}));
vi.mock("../api/salesProposalsRepository", () => repository);
vi.mock("../api/salesApprovalsRepository", () => ({
  listSalesApprovals: async () => ({approvals: [], waiting: 0, moreWaiting: false}), reviewSalesApproval: vi.fn()}));

const card = (id: string, name: string, overrides: Partial<SalesProposal> = {}): SalesProposal => ({proposalId: `proposal-${id}`,
  organizerId: `org-${id}`, organizerName: name, city: "Mumbai", recipient: `${id}.example`, addsHandle: true,
  person: {name: "Asha Menon", role: "Founder", isNew: true}, observation: `${name} meets weekly.`,
  text: `${name} meets weekly.\n\nOur page takes bookings.`, contentHash: id.repeat(64), problems: [], started: false,
  evidence: [{claimKey: "recurrence", signalId: null, sourceRef: `https://example.com/${id}`, observedAt: "2026-12-18T09:00:00.000Z",
    confidence: "high", excerpt: "Every Tuesday", inferred: false, supports: true, accepted: false}],
  createdAt: "2026-12-20T09:00:00.000Z", ...overrides});
const outreach = {status: {}, items: []} as unknown as SalesOutreachController;
let waiting: SalesProposal[];

afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  waiting = [card("a", "Lantern Club"), card("b", "Harbor Walks")];
  repository.listSalesProposals.mockImplementation(async () => ({proposals: waiting, waiting: waiting.length, moreWaiting: false}));
  repository.reviewSalesProposal.mockImplementation(async ({proposalId}: {proposalId: string}) => {
    waiting = waiting.filter((row) => row.proposalId !== proposalId);
  });
});

function Harness({canDecide, onError}: {canDecide: boolean; onError: (message: string | null) => void}) {
  const [selected, setSelected] = useState<string | null>("proposal-a");
  const shared = {onSelect: setSelected, onError, onNotice: vi.fn()};
  const approvals = useSalesApprovalsController({selectedDraftId: selected, ...shared});
  const proposals = useSalesProposalsController({canDecide, selectedId: selected, ...shared});
  return <SalesMessagesScreen approvals={approvals} proposals={proposals} outreach={outreach} view="approve" onView={vi.fn()}
    selectedDraftId={selected} onSelect={setSelected} />;
}
const draw = (canDecide = true, onError = vi.fn()) => {
  const {wrapper} = createQueryHarness();
  render(<Harness canDecide={canDecide} onError={onError} />, {wrapper});
  return onError;
};
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});

it("approves the host, its evidence and its exact words in one decision, then opens the next host", async () => {
  draw();
  expect(await screen.findByText("Our page takes bookings.")).toBeTruthy();
  expect(screen.getByText("@a.example on Instagram, saved on the host when you approve")).toBeTruthy();
  expect(screen.getByText("Asha Menon, Founder")).toBeTruthy();
  expect(screen.getByText("Every Tuesday")).toBeTruthy();
  expect(screen.getByText("Then Harbor Walks · 1 left")).toBeTruthy();
  fireEvent.click(button("Approve"));
  await screen.findByText("@b.example on Instagram, saved on the host when you approve");
  expect(repository.reviewSalesProposal).toHaveBeenCalledTimes(1);
  expect(repository.reviewSalesProposal.mock.calls[0]?.[0]).toMatchObject({proposalId: "proposal-a", decision: "approve",
    recipient: "a.example", expectedContentHash: "a".repeat(64)});
  await waitFor(() => expect(button("Approve").disabled).toBe(false));
  fireEvent.click(button("Approve"));
  expect(await screen.findByText("Nothing to approve")).toBeTruthy();
});

it("repeats a failed approval with the same request ID", async () => {
  repository.reviewSalesProposal.mockRejectedValueOnce(new Error("The message is still being prepared."));
  const onError = draw();
  await screen.findByText("Our page takes bookings.");
  fireEvent.click(button("Approve"));
  await waitFor(() => expect(onError).toHaveBeenCalledWith("The message is still being prepared."));
  await waitFor(() => expect(button("Approve").disabled).toBe(false));
  fireEvent.click(button("Approve"));
  await waitFor(() => expect(repository.reviewSalesProposal).toHaveBeenCalledTimes(2));
  const [first, second] = repository.reviewSalesProposal.mock.calls;
  expect(second?.[0].requestId).toBe(first?.[0].requestId);
});

it("changes only the opening line, and the message still needs approving", async () => {
  repository.reviewSalesProposal.mockImplementation(async ({observation}: {observation: string}) => {
    waiting = [card("a", "Lantern Club", {observation, text: `${observation}\n\nOur page takes bookings.`, contentHash: "c".repeat(64)}), waiting[1]!];
  });
  draw();
  await screen.findByText("Our page takes bookings.");
  fireEvent.click(button("Edit"));
  expect(button("Save").disabled).toBe(true);
  expect(screen.queryByRole("button", {name: "Approve"})).toBeNull();
  fireEvent.change(screen.getByRole("textbox", {name: /^Opening line/u}), {target: {value: "Tuesdays sound fun."}});
  fireEvent.click(button("Save"));
  await waitFor(() => expect(repository.reviewSalesProposal.mock.calls[0]?.[0]).toMatchObject({decision: "edit", observation: "Tuesdays sound fun."}));
  await waitFor(() => expect(button("Approve").disabled).toBe(false));
  fireEvent.click(button("Approve"));
  await waitFor(() => expect(repository.reviewSalesProposal.mock.calls[1]?.[0]).toMatchObject({decision: "approve", expectedContentHash: "c".repeat(64)}));
});

it("sends a host back only with a reason", async () => {
  draw();
  await screen.findByText("Our page takes bookings.");
  expect(button("Send back").disabled).toBe(true);
  fireEvent.change(screen.getByLabelText("To send it back, say why"), {target: {value: " Wrong club "}});
  fireEvent.click(button("Send back"));
  await waitFor(() => expect(repository.reviewSalesProposal.mock.calls[0]?.[0]).toMatchObject({decision: "reject", reason: "Wrong club"}));
});

it("says what stops an approval, and leaves the decision to the owner", async () => {
  waiting = [card("a", "Lantern Club", {problems: ["Another host already has this Instagram handle."]})];
  draw();
  expect(await screen.findByText("Another host already has this Instagram handle.")).toBeTruthy();
  expect(button("Approve").disabled).toBe(true);
  cleanup();
  draw(false);
  expect(await screen.findByText("Only the owner can approve a new host.")).toBeTruthy();
  expect(screen.queryByRole("button", {name: "Approve"})).toBeNull();
});

it("shows the saved handle that approving corrects", async () => {
  waiting = [card("a", "Lantern Club", {addsHandle: false, replacesHandle: "old.example"})];
  draw();
  expect(await screen.findByText(/@old\.example, the handle saved now/u)).toBeTruthy();
});

it("a list that fails to load says so and offers another try", async () => {
  repository.listSalesProposals.mockRejectedValue(new Error("offline"));
  draw();
  expect(await screen.findByText("New hosts could not be loaded")).toBeTruthy();
  // The open message may be one of the hosts that failed, and the count would miss them.
  expect(await screen.findByText("This message could not be loaded")).toBeTruthy();
  expect(screen.queryByText("This message isn't waiting any more")).toBeNull();
  expect(screen.getByRole("button", {name: "To approve"})).toBeTruthy();
});

it("says new hosts are loading instead of leaving the page blank", () => {
  repository.listSalesProposals.mockReturnValue(new Promise(() => {}));
  draw();
  expect(screen.getByLabelText("Loading new hosts")).toBeTruthy();
});
