import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import {heldSummary, useSalesOutreachController} from "../controllers/useSalesOutreachController";
import {outreachStatusLine, SalesOutreachWorkspace} from "./SalesOutreachWorkspace";

const repository = vi.hoisted(() => ({
  confirmSalesOutreach: vi.fn(), getSalesOutreachStatus: vi.fn(), nextSalesOutreach: vi.fn(),
  saveSalesOutreachPolicy: vi.fn(), saveSalesOutreachTemplates: vi.fn(), saveSalesQualificationPolicy: vi.fn(),
}));
vi.mock("../api/salesRepository", () => repository);

const policy = {timeZone: "Asia/Kolkata", rampStartsOn: "2026-12-21", startingDailyCap: 5, weeklyIncrease: 2,
  maximumDailyCap: 9, followUpDays: 4, revision: 3};
const status = {policy, quota: {date: "2026-12-21", timeZone: "Asia/Kolkata", cap: 5, used: 1, left: 4},
  waiting: 7, leased: 1, qualification: {policyId: "example-policy", version: "v1", policyHash: "a".repeat(64),
    revision: 2, rules: 1, holds: 1},
  templates: {revision: 4, items: [{templateId: "example-cta", kind: "cta" as const,
    text: "Example closing line.", offer: null}]}};
const item = {draftId: "draft-1", organizerId: "org-1", organizerName: "Example Club", opportunityId: null,
  channel: "instagram_dm" as const, recipientType: "organizer_account" as const, instagramHandle: "example.club",
  subject: null, text: "Hello, club.", contentHash: "b".repeat(64), newThread: true,
  leaseExpiresAt: "2026-12-21T10:30:00.000Z"};

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
  Object.assign(navigator, {clipboard: {writeText: vi.fn().mockResolvedValue(undefined)}});
});
afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.getSalesOutreachStatus.mockResolvedValue(status);
  repository.nextSalesOutreach.mockResolvedValue({items: [item],
    held: [{draftId: "draft-2", organizerId: "org-2", reason: "daily_cap_reached"}], quota: status.quota});
  repository.confirmSalesOutreach.mockResolvedValue({});
  repository.saveSalesOutreachPolicy.mockResolvedValue({});
  repository.saveSalesQualificationPolicy.mockResolvedValue({});
  repository.saveSalesOutreachTemplates.mockResolvedValue({});
});

function Harness({canSetPolicy, onNotice = vi.fn()}: {canSetPolicy: boolean; onNotice?: (message: string | null) => void}) {
  const controller = useSalesOutreachController({onError: vi.fn(), onNotice});
  return <SalesOutreachWorkspace canSetPolicy={canSetPolicy} controller={controller} />;
}

const draw = (canSetPolicy = true, onNotice = vi.fn()) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness canSetPolicy={canSetPolicy} onNotice={onNotice} /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);

it("describes the day and the held messages in words", () => {
  expect(outreachStatusLine(status)).toBe("1 of 5 new conversations today · 7 waiting · 1 out with senders");
  expect(outreachStatusLine({...status, policy: null, quota: null, leased: 0}))
    .toBe("No daily limit is set, so nothing is handed out · 7 waiting");
  expect(heldSummary([{reason: "daily_cap_reached"}, {reason: "daily_cap_reached"}, {reason: "no_recipient"}]))
    .toBe("3 held: today's limit is reached (2), no Instagram account or email (1)");
  expect(heldSummary([{reason: "founding_places_gone"}]))
    .toBe("1 held: no founding places are left in its city (1)");
  expect(heldSummary([])).toBeNull();
});

it("leases the next messages, copies one and marks it sent", async () => {
  const onNotice = vi.fn();
  draw(false, onNotice);
  expect(await screen.findByText("1 of 5 new conversations today · 7 waiting · 1 out with senders")).toBeTruthy();
  expect(screen.queryByText("Daily outreach limits")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Send the next messages"}));
  expect(await screen.findByText("Hello, club.")).toBeTruthy();
  expect(screen.getByText("Instagram @example.club · new conversation")).toBeTruthy();
  expect(screen.getByText("1 held: today's limit is reached (1)")).toBeTruthy();
  expect(repository.nextSalesOutreach.mock.calls[0]?.[0]).toMatchObject({limit: 5});
  fireEvent.click(screen.getByRole("button", {name: "Copy message"}));
  await waitFor(() => expect(navigator.clipboard.writeText).toHaveBeenCalledWith("Hello, club."));
  fireEvent.click(screen.getByRole("button", {name: "I sent it"}));
  await waitFor(() => expect(repository.confirmSalesOutreach.mock.calls[0]?.[0]).toMatchObject(({
    organizerId: "org-1", draftId: "draft-1", outcome: "sent"})));
  await waitFor(() => expect(screen.queryByText("Hello, club.")).toBeNull());
  expect(onNotice).toHaveBeenCalledWith("Marked sent to Example Club.");
});

it("a message not sent needs a reason", async () => {
  draw(false);
  fireEvent.click(await screen.findByRole("button", {name: "Send the next messages"}));
  await screen.findByText("Hello, club.");
  expect(screen.queryByRole("button", {name: "Mark not sent"})).toBeNull();
  fireEvent.change(screen.getByLabelText("Didn't send it?"), {target: {value: "already_in_conversation"}});
  fireEvent.click(screen.getByRole("button", {name: "Mark not sent"}));
  await waitFor(() => expect(repository.confirmSalesOutreach.mock.calls[0]?.[0]).toMatchObject(({
    outcome: "not_sent", reason: "already_in_conversation"})));
});

const unreported = {draftId: "draft-5", organizerId: "org-5", organizerName: "Quiet Club", instagramHandle: "quiet.club",
  channel: "instagram_dm" as const, leasedAt: "2026-12-21T05:00:00.000Z"};

it.each([
  ["It was sent", {outcome: "sent", occurredAt: "2026-12-21T05:00:00.000Z"}, "Marked sent to Quiet Club."],
  ["It wasn't, send it again", {outcome: "send_again"}, "The message to Quiet Club is back in the queue."],
  ["It wasn't, don't send it", {outcome: "not_sent", reason: "other"}, "Marked not sent to Quiet Club."],
])("a message its sender never reported is settled by hand: %s", async (button, sent, notice) => {
  repository.getSalesOutreachStatus.mockResolvedValue({...status, unconfirmed: {count: 1, items: [unreported]}});
  const onNotice = vi.fn();
  draw(false, onNotice);
  expect(await screen.findByText("Was this message sent?")).toBeTruthy();
  expect(screen.getByText("1 of 5 new conversations today · 7 waiting · 1 out with senders · 1 to check")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: button}));
  await waitFor(() => expect(repository.confirmSalesOutreach.mock.calls[0]?.[0]).toMatchObject(({
    organizerId: "org-5", draftId: "draft-5", ...sent})));
  await waitFor(() => expect(onNotice).toHaveBeenCalledWith(notice));
});

it("the Owner saves the limits against the revision read", async () => {
  draw(true);
  fireEvent.click(await screen.findByText("Daily outreach limits"));
  fireEvent.change(screen.getByLabelText("Most per day"), {target: {value: "3"}});
  fireEvent.click(screen.getByRole("button", {name: "Save limits"}));
  expect(await screen.findByRole("alert")).toBeTruthy();
  expect(repository.saveSalesOutreachPolicy).not.toHaveBeenCalled();
  fireEvent.change(screen.getByLabelText("Most per day"), {target: {value: "12"}});
  fireEvent.click(screen.getByRole("button", {name: "Save limits"}));
  await waitFor(() => expect(repository.saveSalesOutreachPolicy.mock.calls[0]?.[0]).toMatchObject(({
    expectedRevision: 3, policy: expect.objectContaining({startingDailyCap: 5, maximumDailyCap: 12})})));
});

it("the Owner saves a qualification policy from JSON and bad JSON is refused", async () => {
  draw(true);
  fireEvent.click(await screen.findByText("Qualification policy"));
  expect(screen.getByText(/Active: example-policy v1 · 1 rules · 1 holds/u)).toBeTruthy();
  fireEvent.change(screen.getByLabelText("Policy JSON"), {target: {value: "{not json"}});
  fireEvent.click(screen.getByRole("button", {name: "Save policy"}));
  expect((await screen.findByRole("alert")).textContent).toBe("This isn't valid JSON.");
  const next = {policyId: "example-policy", version: "v2", rules: []};
  fireEvent.change(screen.getByLabelText("Policy JSON"), {target: {value: JSON.stringify(next)}});
  fireEvent.click(screen.getByRole("button", {name: "Save policy"}));
  await waitFor(() => expect(repository.saveSalesQualificationPolicy.mock.calls[0]?.[0]).toMatchObject(({
    expectedRevision: 2, policy: next})));
});

it("the Owner edits the template library from the saved copy", async () => {
  draw(true);
  fireEvent.click(await screen.findByText("Message templates"));
  const field = screen.getByLabelText("Templates JSON") as HTMLTextAreaElement;
  expect(JSON.parse(field.value)).toEqual(status.templates.items);
  fireEvent.change(field, {target: {value: "{}"}});
  fireEvent.click(screen.getByRole("button", {name: "Save templates"}));
  expect((await screen.findByRole("alert")).textContent).toMatch(/a list of templates/u);
  const next = [...status.templates.items, {templateId: "example-founding", kind: "capability",
    text: "Example founding line.", offer: "founding_place"}];
  fireEvent.change(field, {target: {value: JSON.stringify(next)}});
  fireEvent.click(screen.getByRole("button", {name: "Save templates"}));
  await waitFor(() => expect(repository.saveSalesOutreachTemplates.mock.calls[0]?.[0]).toMatchObject({
    expectedRevision: 4, templates: next}));
});
