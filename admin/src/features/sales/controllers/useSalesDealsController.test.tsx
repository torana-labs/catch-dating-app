import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useSalesDealsController, useSalesHostName} from "./useSalesDealsController";

const repository = vi.hoisted(() => ({listSalesOpportunities: vi.fn(), listSalesAccounts: vi.fn(),
  getSalesAccount: vi.fn(), getCanonicalOrganizerName: vi.fn()}));
vi.mock("../api/salesRepository", () => repository);

const deal = (id: string, stage: string, ownerUid = "riya") => ({opportunityId: id, organizerId: `org-${id}`, motion: "first_workflow_pilot",
  stage, ownerUid, nextStep: null, nextStepAt: null, revision: 1});

describe("useSalesDealsController", () => {
  afterEach(cleanup);
  beforeEach(() => {
    Object.values(repository).forEach((mock) => mock.mockReset());
    repository.listSalesOpportunities.mockImplementation(async ({cursor}: {cursor?: string}) => cursor ?
      {rows: [deal("c", "pilot_running", "karan"), deal("d", "closed_lost")], nextCursor: null} :
      {rows: [deal("a", "new_enquiry"), deal("b", "demo_arranged")], nextCursor: "page-2"});
    repository.listSalesAccounts.mockResolvedValue({rows: [{organizerId: "org-a", name: "Quayside Supper Club", researchStatus: "new"}], nextCursor: null});
  });

  it("puts every deal in its stage column, named by its host, team or mine", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesDealsController({uid: "riya"}), {wrapper});
    await waitFor(() => expect(result.current.counts.team).toBe(3));
    const cards = Object.fromEntries(result.current.columns.map((column) => [column.value, column.cards.map((card) => card.name)]));
    expect(cards).toEqual({new: ["Quayside Supper Club"], talking: [], demo: ["org-b"], pilot: ["org-c"], paying: []});
    expect(result.current.counts.mine).toBe(2);
    act(() => result.current.setScope("mine"));
    expect(result.current.columns.find((column) => column.value === "pilot")?.cards).toEqual([]);
    act(() => result.current.setSearch("quayside"));
    expect(result.current.columns.flatMap((column) => column.cards).map((card) => card.name)).toEqual(["Quayside Supper Club"]);
  });

  it("tells failed deals from none, and names a deal by its id when only the names failed", async () => {
    repository.listSalesOpportunities.mockRejectedValueOnce(new Error("Offline"));
    repository.listSalesAccounts.mockRejectedValue(new Error("Offline"));
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesDealsController({uid: "riya"}), {wrapper});
    expect(result.current).toMatchObject({isLoading: true, isFailed: false});
    await waitFor(() => expect(result.current).toMatchObject({isLoading: false, isFailed: true}));
    act(() => result.current.retry());
    await waitFor(() => expect(result.current.isFailed).toBe(false));
    expect(result.current.columns[0]?.cards.map((card) => card.name)).toEqual(["org-a"]);
  });
});

describe("useSalesHostName", () => {
  afterEach(cleanup);
  beforeEach(() => vi.clearAllMocks());

  it("uses the Sales record's name without reading the organizer", async () => {
    repository.getSalesAccount.mockResolvedValue({organizerSummary: {name: "Harbor"}});
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostName("harbor"), {wrapper});
    await waitFor(() => expect(result.current).toEqual({name: "Harbor", isLoading: false}));
    expect(repository.getCanonicalOrganizerName).not.toHaveBeenCalled();
  });

  it("falls back to the Catch organizer for a host with no readable Sales record", async () => {
    repository.getSalesAccount.mockRejectedValue(new Error("not-found"));
    repository.getCanonicalOrganizerName.mockResolvedValue("Old Harbor");
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useSalesHostName("harbor"), {wrapper});
    expect(result.current.isLoading).toBe(true);
    await waitFor(() => expect(result.current).toEqual({name: "Old Harbor", isLoading: false}));
  });
});
