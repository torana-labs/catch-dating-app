import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleStoppedDrafts, type StoppedDrafts} from "../api/stoppedDraftsRepository";
import type {StoppedDraftsController} from "../controllers/useStoppedDraftsController";
import {StoppedDraftsScreen} from "./StoppedDraftsScreen";

afterEach(cleanup);
const controller = (data: StoppedDrafts | null, overrides: Partial<StoppedDraftsController> = {}): StoppedDraftsController => ({
  filters: {includeClaimed: false, includeTest: false}, data, loadState: data ? "ready" : "loading", loadError: null, toggle: vi.fn(), retry: vi.fn(), ...overrides});

describe("Stopped drafts", () => {
  it("gives a number only for people who were told we might message them", () => {
    render(<StoppedDraftsScreen controller={controller(sampleStoppedDrafts())} />);
    const row = (name: string) => screen.getAllByRole("row").find((candidate) => candidate.textContent?.includes(name))?.textContent ?? "";
    expect(row("Driftwood Bay Runners")).toContain("+919000000001");
    expect(row("Driftwood Bay Runners")).toContain("Started on /run-clubs/");
    expect(row("Lantern Lane Social")).toContain("No, they weren’t told we might");
    expect(row("Lantern Lane Social")).toContain("Brought a guest list over");
    expect(row("Lantern Lane Social")).not.toContain("+91");
    expect(row("Sunrise Social Club")).toContain("No, they opted out");
  });

  it("shows claimed drafts on request, as kept", () => {
    const shown = controller(sampleStoppedDrafts(true));
    render(<StoppedDraftsScreen controller={shown} />);
    expect(screen.getByText("Kept")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: /Show claimed/u}));
    expect(shown.toggle).toHaveBeenCalledWith("includeClaimed");
  });

  it("says when nobody stopped", () => {
    render(<StoppedDraftsScreen controller={controller({...sampleStoppedDrafts(), rows: []})} />);
    expect(screen.getByText("No stopped drafts")).toBeTruthy();
  });
});
