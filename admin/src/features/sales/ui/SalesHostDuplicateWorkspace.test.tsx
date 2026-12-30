import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {SalesAccountDetail, SalesDuplicateLinks} from "../model/salesTypes";
import {SalesHostDuplicateWorkspace} from "./SalesHostDuplicateWorkspace";

const repository = vi.hoisted(() => ({listSalesAccounts: vi.fn()}));
vi.mock("../api/salesRepository", () => repository);

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
beforeEach(() => {
  repository.listSalesAccounts.mockReset();
  repository.listSalesAccounts.mockResolvedValue({nextCursor: null, rows: [
    {organizerId: "harbor-2", name: "Harbor Walks (copy)", researchStatus: "needs_research"},
    {organizerId: "harbor", name: "Harbor Walks", city: "Mumbai", researchStatus: "qualified"},
    {organizerId: "harbor-old", name: "Harbor Walks Old", researchStatus: "archived"},
    {organizerId: "harbor-sketch", name: "Harbor Sketch Club", researchStatus: "qualified"}]});
});
afterEach(cleanup);

const link = {organizerId: "harbor", name: "Harbor Walks", revision: 4};
const host = (duplicate: Partial<SalesDuplicateLinks> | null = null, revision = 3) => ({account: {organizerId: "harbor-2", revision},
  organizerSummary: {name: "Harbor Walks (copy)"}, duplicate: duplicate && {mayRepeat: null, mergedInto: null, merged: [], ...duplicate}}) as unknown as SalesAccountDetail;
const model = () => ({settleDuplicate: vi.fn(async () => true), isSaving: false});
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});

it("draws nothing for a host nobody suspects", () => {
  const {container} = render(<SalesHostDuplicateWorkspace isMerging={false} onClose={vi.fn()} host={host()} model={model()} onMerge={vi.fn()} />);
  expect(container.textContent).toBe("");
});

it("names the other host, and either starts the merge or records that they differ", async () => {
  const current = model();
  const onMerge = vi.fn();
  render(<SalesHostDuplicateWorkspace isMerging={false} onClose={vi.fn()} host={host({mayRepeat: link})} model={current} onMerge={onMerge} />);
  expect(screen.getByRole("link", {name: "Open Harbor Walks"}).getAttribute("href")).toBe("/sales/hosts/harbor");
  fireEvent.click(button("Merge"));
  expect(onMerge).toHaveBeenCalledOnce();
  expect(current.settleDuplicate).not.toHaveBeenCalled();
  fireEvent.click(button("Not the same"));
  expect(current.settleDuplicate).toHaveBeenCalledWith(3, "harbor", "different", expect.any(String));
});

it("undoes a merge from the host that was archived", () => {
  const current = model();
  render(<SalesHostDuplicateWorkspace isMerging={false} onClose={vi.fn()} host={host({mergedInto: link})} model={current} onMerge={vi.fn()} />);
  fireEvent.click(button("Undo the merge"));
  expect(current.settleDuplicate).toHaveBeenCalledWith(3, "harbor", "undo", expect.any(String));
});

it("picks the host to keep, never itself or an archived one, and needs a reason", async () => {
  const current = model();
  const onClose = vi.fn();
  const {wrapper} = createQueryHarness();
  const {rerender} = render(<SalesHostDuplicateWorkspace isMerging onMerge={vi.fn()} host={host()} model={current} onClose={onClose} />, {wrapper});
  expect(button("Merge").disabled).toBe(true);
  fireEvent.change(screen.getByLabelText("Host to keep"), {target: {value: "Harbor Walks"}});
  fireEvent.click(await screen.findByText("Harbor Walks"));
  expect(repository.listSalesAccounts).toHaveBeenLastCalledWith({limit: 25, query: "Harbor"});
  expect(screen.queryByText("Harbor Walks Old")).toBeNull();
  expect(screen.queryByText("Harbor Sketch Club")).toBeNull();
  expect(button("Merge into Harbor Walks").disabled).toBe(true);
  fireEvent.change(screen.getByLabelText(/^Why they are the same/u), {target: {value: " Same founder "}});
  // A change that lands while the sheet is open is refused by the server, not overwritten.
  rerender(<SalesHostDuplicateWorkspace isMerging onMerge={vi.fn()} host={host(null, 9)} model={current} onClose={onClose} />);
  fireEvent.click(button("Merge into Harbor Walks"));
  await waitFor(() => expect(current.settleDuplicate).toHaveBeenCalledWith(3, "harbor", "merge", "Same founder"));
  await waitFor(() => expect(onClose).toHaveBeenCalledOnce());
});
