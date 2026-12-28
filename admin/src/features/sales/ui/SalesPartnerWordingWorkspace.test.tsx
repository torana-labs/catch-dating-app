import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {PartnerAccess} from "../api/salesPartnerAccess";
import {SalesPartnerWordingWorkspace} from "./SalesPartnerWordingWorkspace";

const api = vi.hoisted(() => ({choices: vi.fn(), preview: vi.fn(), approve: vi.fn(), end: vi.fn()}));
vi.mock("../api/salesPartnerWording", () => ({salesPartnerWordingApi: api}));

const soon = (days: number) => new Date(Date.now() + days * 86_400_000).toISOString();
const permission = {grantId: "grant-one", revision: 1, state: "active" as const, campaignId: "spring-launch",
  channel: "email" as const, assetIds: ["words"], expiresAt: soon(9)};
const access: PartnerAccess = {
  organizerId: "host",
  assignment: {partnerUid: "partner", state: "accepted", revision: 2, reviewAt: soon(5), expiresAt: soon(20), updatedAt: soon(-1)},
  membership: {partnerUid: "partner", displayName: "Example partner", state: "active", revision: 1, expiresAt: soon(60)},
  permissions: [], evaluatedAt: soon(0),
};
afterEach(cleanup);
beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) { this.setAttribute("open", ""); };
  HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) { this.removeAttribute("open"); };
});
beforeEach(() => {
  for (const mock of Object.values(api)) mock.mockReset();
  api.choices.mockResolvedValue([{clauseId: "words", text: "Shall we talk?"}]);
  api.preview.mockImplementation((scope: object) => Promise.resolve({...scope, grantId: "grant-one", expectedMembershipRevision: 1,
    expectedGrantRevision: 0, sourceHash: "a".repeat(64), expiresBefore: soon(20),
    assets: [{assetId: "words", kind: "cta", text: "Shall we talk?", validUntil: soon(20)}]}));
  api.approve.mockResolvedValue({}); api.end.mockResolvedValue({});
});
function show(value: PartnerAccess) {
  const {wrapper} = createQueryHarness();
  return render(<SalesPartnerWordingWorkspace actorUid="admin" access={value} partnerName="Example partner" organizerName="Example" />, {wrapper});
}
const sheet = () => within(document.querySelector("dialog") as HTMLElement);
const button = (name: string) => sheet().getByRole<HTMLButtonElement>("button", {name});

it("shows the exact words before they can be allowed, and checks again after a change", async () => {
  const shown = vi.fn();
  Element.prototype.scrollIntoView = shown;
  show(access);
  expect(screen.getByText("Example partner has no approved wording about this host")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Allow wording"}));
  expect(button("Check the wording").disabled).toBe(true);
  fireEvent.click(await sheet().findByRole("checkbox", {name: "Shall we talk?"}));
  fireEvent.change(sheet().getByLabelText(/^Campaign/u), {target: {value: "Spring launch"}});
  fireEvent.click(button("Check the wording"));
  await sheet().findByText("What Example partner will see");
  expect(shown).toHaveBeenCalledTimes(1);
  expect(button("Allow Example partner").disabled).toBe(true);
  fireEvent.change(sheet().getByLabelText(/^Why/u), {target: {value: "They asked"}});
  expect(button("Allow Example partner").disabled).toBe(false);

  fireEvent.change(sheet().getByLabelText(/^Campaign/u), {target: {value: "Summer launch"}});
  expect(sheet().queryByText("What Example partner will see")).toBeNull();
  fireEvent.click(button("Check the wording"));
  await sheet().findByText("What Example partner will see");
  fireEvent.click(button("Allow Example partner"));
  await waitFor(() => expect(document.querySelector("dialog")).toBeNull());
  expect(api.approve.mock.calls[0][0]).toMatchObject({campaignId: "summer-launch", reason: "They asked"});
});

it("does not allow a date past what the wording and their access last", async () => {
  show(access);
  fireEvent.click(screen.getByRole("button", {name: "Allow wording"}));
  fireEvent.click(await sheet().findByRole("checkbox", {name: "Shall we talk?"}));
  fireEvent.change(sheet().getByLabelText(/^Campaign/u), {target: {value: "Spring"}});
  fireEvent.click(button("Check the wording"));
  await sheet().findByText("What Example partner will see");
  fireEvent.change(sheet().getByLabelText(/^Why/u), {target: {value: "They asked"}});
  fireEvent.change(sheet().getByLabelText(/^They can use it until/u), {target: {value: soon(40).slice(0, 16)}});
  expect(button("Allow Example partner").disabled).toBe(true);
});

it("says so when nothing is approved to share, or it can't load", async () => {
  api.choices.mockResolvedValue([]);
  show(access);
  fireEvent.click(screen.getByRole("button", {name: "Allow wording"}));
  expect(await sheet().findByText("No approved wording to share. Approve some under Drafting first.")).toBeTruthy();
  cleanup();
  api.choices.mockRejectedValueOnce(new Error("offline"));
  show(access);
  fireEvent.click(screen.getByRole("button", {name: "Allow wording"}));
  expect(await sheet().findByText("The approved wording could not load. Try again.")).toBeTruthy();
  fireEvent.click(button("Try again"));
  expect(await sheet().findByText(/No approved wording to share/u)).toBeTruthy();
});

it("ends a permission after a reason, even once the partner's access is over", async () => {
  show({...access, assignment: {...access.assignment!, state: "revoked"}, permissions: [permission,
    {...permission, grantId: "old", campaignId: "last-winter", state: "expired"}]});
  expect(screen.queryByRole("button", {name: "Allow wording"})).toBeNull();
  expect(screen.queryByText("Last winter")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "End Spring launch"}));
  expect(button("End permission").disabled).toBe(true);
  fireEvent.change(sheet().getByLabelText(/^Why/u), {target: {value: "It ended"}});
  fireEvent.click(button("End permission"));
  await waitFor(() => expect(api.end).toHaveBeenCalledWith(expect.objectContaining({grantId: "grant-one", reason: "It ended"})));
});

it("shows nothing when the partner has no hold on the host and no wording", () => {
  const {container} = show({...access, assignment: {...access.assignment!, state: "offered"}});
  expect(container.textContent).toBe("");
});
