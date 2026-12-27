import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleGrowth, sampleNominatorCredits} from "../model/growthSamples";
import type {GrowthController, GrowthView} from "../controllers/useGrowthController";
import {GrowthScreen} from "./GrowthScreen";

afterEach(cleanup);

const growth = sampleGrowth({range: "12m"});
const credits = sampleNominatorCredits({action: "list", nominatorUid: null, note: null});

function controller(view: GrowthView, overrides: Partial<GrowthController> = {}): GrowthController {
  const selectedNominator = growth.nominators[0] ?? null;
  return {view, range: "12m", data: growth, credits, creditsFailed: false, retryCredits: vi.fn(), loadState: "ready", loadError: null, retry: vi.fn(),
    nominatorFilter: "all", bestFilter: "all", search: "", nominators: growth.nominators, best: growth.best,
    selectedNominator, selectedCredit: credits.nominators.find((row) => row.nominatorUid === selectedNominator?.uid) ?? null,
    isActing: false, actionError: null, setView: vi.fn(), setRange: vi.fn(), setNominatorFilter: vi.fn(),
    setBestFilter: vi.fn(), setSearch: vi.fn(), selectNominator: vi.fn(),
    approveCredit: vi.fn(async () => true), markCreditPaid: vi.fn(async () => true), ...overrides};
}

function renderGrowth(value: GrowthController, onViewChange = vi.fn()) {
  render(<GrowthScreen controller={value} detailOpen onCloseDetail={vi.fn()} onSelectNominator={vi.fn()} onViewChange={onViewChange} />);
}

describe("Growth", () => {
  it("shows cohorts from listing to first event", () => {
    renderGrowth(controller("cohorts"));
    expect(screen.getByText("From listing to first event")).toBeTruthy();
    expect(screen.getAllByText("June 2026")).toHaveLength(2);
    expect(screen.getByText("Too early")).toBeTruthy();
  });

  it("says ads have brought no paying organizer yet, and why spend may be missing", () => {
    renderGrowth(controller("channels"));
    expect(screen.getByText("By channel")).toBeTruthy();
    expect(screen.getAllByText("None yet").length).toBeGreaterThan(0);
    expect(screen.getByText("Google Ads is not connected")).toBeTruthy();
  });

  it("adds Meta and Google into one ad spend, with each platform in the note", () => {
    renderGrowth(controller("channels", {data: {...growth, adSpend: {...growth.adSpend,
      metaMinor: 4_820_000, googleMinor: 1_260_000, googleConnected: true}}}));
    expect(screen.getByText("₹60,800")).toBeTruthy();
    expect(screen.getByText("Meta ₹48,200 · Google ₹12,600")).toBeTruthy();
  });

  it("counts Google alone when Meta has no spend, and says Not connected only when neither has", () => {
    renderGrowth(controller("channels", {data: {...growth, adSpend: {...growth.adSpend,
      metaMinor: null, metaConnected: false, googleMinor: 1_260_000, googleConnected: true}}}));
    expect(screen.getByText("Meta not connected · Google ₹12,600")).toBeTruthy();
    expect(screen.queryByText("Not connected")).toBeNull();
    cleanup();
    renderGrowth(controller("channels", {data: {...growth, adSpend: {...growth.adSpend,
      metaMinor: null, metaConnected: false, googleMinor: null, googleConnected: false}}}));
    expect(screen.getByText("Not connected")).toBeTruthy();
  });

  it("shows what hosts said in setup in its own table, beside the channels", () => {
    renderGrowth(controller("channels"));
    const table = screen.getByRole("table", {name: "Self-reported source"});
    expect(table.textContent).toContain("Instagram or Facebook ad");
    expect(table.textContent).toContain("Skipped or not asked");
    expect(screen.getByRole("table", {name: "By channel"}).textContent).not.toContain("Google search");
  });

  it("approves a nominator's owed credit from the decision bar", () => {
    const value = controller("nominators");
    renderGrowth(value);
    const owed = growth.nominators[0]!.creditOwedMinor / 100;
    fireEvent.click(screen.getByRole("button", {name: `Approve ₹${owed.toLocaleString("en-IN")}`}));
    expect(value.approveCredit).toHaveBeenCalledWith("");
  });

  it("ranks the best organizers with their trend", () => {
    renderGrowth(controller("best"));
    expect(screen.getByRole("table", {name: "Best organizers"})).toBeTruthy();
    expect(screen.getAllByText(/^(Growing|Falling) \d+%$/u).length).toBeGreaterThan(0);
  });

  it("switches views through the header", () => {
    const onViewChange = vi.fn();
    renderGrowth(controller("cohorts"), onViewChange);
    fireEvent.change(screen.getByRole("combobox", {name: "Growth views"}), {target: {value: "best"}});
    expect(onViewChange).toHaveBeenCalledWith("best");
  });

  it("says the credit details did not load instead of promising a payout", () => {
    const value = controller("nominators", {credits: null, selectedCredit: null, creditsFailed: true});
    renderGrowth(value);
    expect(screen.getByText("Credit details could not be loaded")).toBeTruthy();
    expect(screen.queryByText("Paid on the 10th with the other partners")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(value.retryCredits).toHaveBeenCalled();
  });

  it("says it could not load, with a way to try again", () => {
    const value = controller("cohorts", {data: null, loadState: "error"});
    renderGrowth(value);
    expect(screen.getByText("Growth could not be loaded")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(value.retry).toHaveBeenCalled();
  });
});
