import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleHostSources, type HostSources} from "../api/hostSourcesRepository";
import type {HostSourcesController} from "../controllers/useHostSourcesController";
import {HostSourcesScreen} from "./HostSourcesScreen";

afterEach(cleanup);
const controller = (data: HostSources | null, overrides: Partial<HostSourcesController> = {}): HostSourcesController => ({range: "90d", includeTest: false, data,
  loadState: data ? "ready" : "loading", loadError: null, setRange: vi.fn(), toggleTests: vi.fn(), retry: vi.fn(), ...overrides});

describe("Where hosts come from", () => {
  it("shows leads, sign-ups and paying hosts for each page and campaign", () => {
    render(<HostSourcesScreen controller={controller(sampleHostSources())} />);
    const rows = screen.getAllByRole("row").map((row) => row.textContent ?? "");
    expect(rows.find((row) => row.includes("/run-clubs/"))).toMatch(/2183$/u);
    expect(rows.find((row) => row.includes("host acquisition 2026"))).toContain("meta · paid social");
    expect(screen.getByText("Page not recorded")).toBeTruthy();
    expect(screen.getByText("Homepage")).toBeTruthy();
    expect(screen.getByText(/known for 38 of 64 leads/u)).toBeTruthy();
    expect(screen.getByText("3 test leads left out")).toBeTruthy();
  });

  it("says there are no leads instead of empty tables", () => {
    render(<HostSourcesScreen controller={controller({...sampleHostSources(), totals: {leads: 0, signedUp: 0, paying: 0}, pages: [], campaigns: []})} />);
    expect(screen.getByText("No host leads in this range")).toBeTruthy();
    expect(screen.queryByRole("table")).toBeNull();
  });

  it("offers a retry when it could not load", () => {
    const failed = controller(null, {loadState: "error", loadError: "Permission denied."});
    render(<HostSourcesScreen controller={failed} />);
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(failed.retry).toHaveBeenCalled();
  });
});
