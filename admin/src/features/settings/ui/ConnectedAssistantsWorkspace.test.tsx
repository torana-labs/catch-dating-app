import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import type {ConnectedAssistant} from "../api/assistantConnectionRepository";
import {useConnectedAssistantsController} from "../controllers/useConnectedAssistantsController";
import {ConnectedAssistantsWorkspace} from "./ConnectedAssistantsWorkspace";

const repository = vi.hoisted(() => ({listConnectedAssistants: vi.fn(), updateConnectedAssistant: vi.fn(),
  searchAssistantOrganizers: vi.fn(), listAssistantActivity: vi.fn()}));
vi.mock("../api/assistantConnectionRepository", () => repository);

const me = {uid: "me", name: "Sample Owner"};
const sender: ConnectedAssistant = {clientId: "sender", person: me, adminPermissions: [], appName: "Example Assistant", connected: true,
  lastActiveAt: "2026-12-22T09:30:00.000Z", permissions: ["send"], otherActions: [], missingActions: ["activities.log"], organizers: "queue",
  delegationId: "send-live", expiresAt: "2027-02-01T10:00:00.000Z", ended: false};
const drafter: ConnectedAssistant = {clientId: "drafter", person: me, adminPermissions: ["listings.review"], appName: null, connected: false, lastActiveAt: null,
  permissions: ["send", "draft"], otherActions: ["hosts.get"], missingActions: [],
  organizers: [{organizerId: "org-one", name: "Example Run Club"}, {organizerId: "org-two", name: null}],
  delegationId: "draft-ended", expiresAt: "2026-12-20T10:00:00.000Z", ended: true};

const onError = vi.fn();
const onNotice = vi.fn();
afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.listConnectedAssistants.mockResolvedValue({assistants: [drafter, sender], waiting: []});
  repository.updateConnectedAssistant.mockResolvedValue({expiresAt: null, askedOwner: false});
});

function Harness({roles}: {roles: string[]}) {
  return <ConnectedAssistantsWorkspace controller={useConnectedAssistantsController({enabled: true, onError, onNotice})}
    currentUserUid="me" roles={roles} />;
}
const draw = (roles = ["adminOwner"]) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness roles={roles} /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);

it("says what each assistant may do, where, and until when", async () => {
  draw();
  expect(await screen.findByText("Example Assistant")).toBeTruthy();
  expect(screen.getByText("Can send approved messages for the whole outreach queue")).toBeTruthy();
  expect(screen.getByText("Until 1 Feb")).toBeTruthy();
  expect(screen.getByText("Last active 22 Dec · Change its access to let it work on every host")).toBeTruthy();
  expect(screen.getByText("drafter")).toBeTruthy();
  expect(screen.getByText("Can send approved messages, draft messages, and 1 other action for Example Run Club and org-two. In Admin: Review listings")).toBeTruthy();
  expect(screen.getByText("Ended 20 Dec")).toBeTruthy();
  expect(screen.getByText(/No app is signed in/u)).toBeTruthy();
});

it("renews the access the Owner is looking at, then reloads", async () => {
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Renew drafter for 90 days"}));
  await waitFor(() => expect(repository.listConnectedAssistants).toHaveBeenCalledTimes(2));
  expect(repository.updateConnectedAssistant.mock.calls[0]?.[0]).toEqual(
    {clientId: "drafter", decision: "renew", delegationId: "draft-ended"});
});

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
const save = () => screen.getByRole<HTMLButtonElement>("button", {name: "Give this access for 90 days"});

it("widens an assistant to every host without revoking it", async () => {
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Change access for Example Assistant"}));
  expect((screen.getByRole("checkbox", {name: /Send approved messages/u}) as HTMLInputElement).checked).toBe(true);
  expect(screen.getByText("Works on every host in Sales")).toBeTruthy();
  for (const name of [/Draft messages/u, /Prepare demos/u, /Sales records/u]) fireEvent.click(screen.getByRole("checkbox", {name}));
  fireEvent.click(save());
  await waitFor(() => expect(repository.updateConnectedAssistant.mock.calls[0]?.[0]).toEqual({clientId: "sender", decision: "change",
    delegationId: "send-live", access: {permissions: ["send", "draft", "demo", "records"]}}));
  await waitFor(() => expect(screen.queryByRole("button", {name: "Give this access for 90 days"})).toBeNull());
});

it("an assistant limited to named hosts keeps that limit until the Owner lifts it", async () => {
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Change access for drafter"}));
  fireEvent.click(screen.getByRole("checkbox", {name: /Prepare demos/u}));
  fireEvent.click(save());
  await waitFor(() => expect(repository.updateConnectedAssistant.mock.calls[0]?.[0]).toMatchObject({
    access: {permissions: ["send", "draft", "demo"], adminPermissions: ["listings.review"], organizerIds: ["org-one", "org-two"]}}));
});

it("asks before revoking", async () => {
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Revoke Example Assistant"}));
  expect(repository.updateConnectedAssistant).not.toHaveBeenCalled();
  const dialog = await screen.findByRole("dialog");
  expect(within(dialog).getByText(/can't be undone/u)).toBeTruthy();
  fireEvent.click(within(dialog).getByRole("button", {name: "Revoke"}));
  await waitFor(() => expect(repository.updateConnectedAssistant.mock.calls[0]?.[0]).toEqual(
    {clientId: "sender", decision: "revoke"}));
});

it("reports a refused change and reloads the list", async () => {
  repository.updateConnectedAssistant.mockRejectedValue(new Error("This assistant's access has changed."));
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Renew Example Assistant for 90 days"}));
  await waitFor(() => expect(onError).toHaveBeenCalledWith("This assistant's access has changed."));
  await waitFor(() => expect(repository.listConnectedAssistants).toHaveBeenCalledTimes(2));
});

it("says when nothing has access, or the list can't load", async () => {
  repository.listConnectedAssistants.mockResolvedValue({assistants: [], waiting: []});
  draw();
  expect(await screen.findByText("No assistant has access to Admin.")).toBeTruthy();
  cleanup();
  repository.listConnectedAssistants.mockRejectedValue(new Error("offline"));
  draw();
  expect(await screen.findByRole("button", {name: "Try again"})).toBeTruthy();
});

it("the Owner sees who an assistant acts for, and leaves its access to them", async () => {
  repository.listConnectedAssistants.mockResolvedValue({waiting: [], assistants: [
    {...sender, person: {uid: "staff", name: "Sample Reviewer"}, permissions: [], missingActions: [], organizers: [],
      adminPermissions: ["safety.cases"]}]});
  draw();
  expect(await screen.findByText("In Admin: Read safety reports")).toBeTruthy();
  expect(screen.getByText(/Acts for Sample Reviewer/u)).toBeTruthy();
  expect(screen.queryByRole("button", {name: /Change access/u})).toBeNull();
  expect(screen.getByRole("button", {name: "Revoke Example Assistant"})).toBeTruthy();
});

it("other staff ask the Owner to renew, and see what waits", async () => {
  repository.listConnectedAssistants.mockResolvedValue({assistants: [sender],
    waiting: [{approvalId: "ap_one", agentName: "Second Assistant", requestedAt: "2026-12-23T08:00:00.000Z"}]});
  repository.updateConnectedAssistant.mockResolvedValue({expiresAt: null, askedOwner: true});
  draw(["salesStaff"]);
  expect(await screen.findByText("Waiting for the Owner")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Renew Example Assistant for 90 days"}));
  await waitFor(() => expect(onNotice).toHaveBeenCalledWith("Sent to the Owner. The change starts when they approve it."));
});

it("shows every call an assistant made, a page at a time", async () => {
  repository.listAssistantActivity
    .mockResolvedValueOnce({nextCursor: "1766480000000_one", entries: [
      {activityId: "one", action: "hosts.settleDuplicate", outcome: "saved", at: "2026-12-23T08:00:00.000Z"}]})
    .mockResolvedValueOnce({nextCursor: null, entries: [
      {activityId: "two", action: "finance.manage-organizer-bills:send", outcome: "asked", at: "2026-12-22T08:00:00.000Z"}]});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "What Example Assistant did"}));
  expect(await screen.findByText("Hosts: settle duplicate")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Show more"}));
  expect(await screen.findByText("Finance: manage organizer bills, send")).toBeTruthy();
  expect(screen.getByText("Asked for approval")).toBeTruthy();
  expect(repository.listAssistantActivity.mock.calls).toEqual([["sender", null], ["sender", "1766480000000_one"]]);
});
