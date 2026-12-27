import {act, cleanup, fireEvent, render, renderHook, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {IntakeSettingsRouteScreen} from "../ui/IntakeSettingsRouteScreen";
import {useSupplyIntakePolicyController} from "./useSupplyIntakePolicyController";

const repository = vi.hoisted(() => ({
  listSupplyIntakePolicies: vi.fn(),
  decideSupplyIntakePolicy: vi.fn(),
}));
vi.mock("../api/supplyIntakePolicyRepository", () => repository);

const others = vi.hoisted(() => ({listSupplyNominators: vi.fn(), readListingProgram: vi.fn()}));
vi.mock("../api/supplyNominatorRepository", () => ({listSupplyNominators: others.listSupplyNominators,
  setSupplyNominator: vi.fn(), currentStaffUid: async () => null}));
vi.mock("../api/listingProgramRepository", () => ({readListingProgram: others.readListingProgram,
  setListingProgramPause: vi.fn(), countOrganizersWithoutFormat: vi.fn()}));

const policy = {gapId: "on_demand_page_fetch_policy", label: "Read the pages a nomination names", enables: "",
  configPath: "", decisionId: "policy-on-demand-page-fetch-policy", decision: null, enabled: false,
  configCitesDecision: false, limits: []};
const decision = {gapId: "on_demand_page_fetch_policy", decision: "accept" as const,
  note: "Fetch nominated pages within the caps.", checklist: {requiredInputsReviewed: true,
    costAndSafetyReviewed: true, implementationOwnerReviewed: true, behaviorStillDisabledAcknowledged: true}};

describe("useSupplyIntakePolicyController", () => {
  afterEach(cleanup);
  beforeEach(() => {
    Object.values(repository).forEach((mock) => mock.mockReset());
    repository.listSupplyIntakePolicies.mockResolvedValue({policies: [policy]});
  });

  it("loads the policies and records a decision, then reloads them", async () => {
    const {wrapper} = createQueryHarness();
    const onNotice = vi.fn();
    repository.decideSupplyIntakePolicy.mockResolvedValue({});
    const {result} = renderHook(() => useSupplyIntakePolicyController({onError: vi.fn(), onNotice}), {wrapper});
    await waitFor(() => expect(result.current.policies.map((entry) => entry.gapId))
      .toEqual(["on_demand_page_fetch_policy"]));
    let done = false;
    await act(async () => { done = await result.current.decide(decision); });
    expect(done).toBe(true);
    expect(repository.decideSupplyIntakePolicy.mock.calls[0][0]).toEqual(decision);
    expect(onNotice).toHaveBeenCalledWith(
      "Decision recorded. It turns on once the policy file cites it in a reviewed change.");
    await waitFor(() => expect(repository.listSupplyIntakePolicies.mock.calls.length).toBeGreaterThan(1));
  });

  it("reports a refused decision", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    repository.decideSupplyIntakePolicy.mockRejectedValue(new Error("permission-denied"));
    const {result} = renderHook(() => useSupplyIntakePolicyController({onError, onNotice: vi.fn()}), {wrapper});
    let done = true;
    await act(async () => { done = await result.current.decide({...decision, decision: "hold"}); });
    expect(done).toBe(false);
    expect(onError).toHaveBeenCalledWith("The decision was not saved. Try again.");
  });
});

describe("Settings → Intake, when nothing loads", () => {
  afterEach(cleanup);

  it("says what is missing in each section, never that nobody can nominate", async () => {
    [repository.listSupplyIntakePolicies, others.listSupplyNominators, others.readListingProgram]
      .forEach((mock) => mock.mockReset().mockRejectedValue(new Error("The connection dropped.")));
    const {wrapper: Wrapper} = createQueryHarness();
    render(<Wrapper><IntakeSettingsRouteScreen onError={vi.fn()} onNotice={vi.fn()} /></Wrapper>);
    await screen.findByText("Who can nominate could not be loaded");
    await screen.findByText("Limits could not be loaded");
    await screen.findByText("What Intake does could not be loaded");
    await screen.findByText("The switch could not be loaded");
    expect(screen.getByRole("heading", {name: "Who can nominate"})).toBeTruthy();
    expect(screen.queryByText("Nobody can nominate by message yet.")).toBeNull();
    others.listSupplyNominators.mockResolvedValue([]);
    fireEvent.click(screen.getAllByRole("button", {name: "Try again"}).at(-1)!);
    await waitFor(() => expect(screen.queryByText("Who can nominate could not be loaded")).toBeNull());
    expect(await screen.findByRole("heading", {name: /^Who can nominate\s*0$/u})).toBeTruthy();
  });
});
