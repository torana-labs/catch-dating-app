import {fireEvent, render, screen} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {featureStates} from "../api/featureStates";
import {featureStateGroups} from "../controllers/featureStateRows";
import {FeatureStatesScreen} from "./FeatureStatesScreen";

const entries = [
  {id: "push", title: "Phone notifications", for: "everyone", state: "on" as const, gates: ["param:PUSH_ENABLED"]},
  {id: "map", title: "A guest can appear on a map", for: "guests", state: "off" as const, why: "No screen asks for it.",
    next: "Ask the owner.", waitingOn: "owner", review: "2026-12-01", code: "apps/consumer/lib/map.dart"},
  {id: "rooms", title: "Set up rooms", for: "planners", state: "unfinished" as const, why: "No form.", next: "Build it.",
    waitingOn: "engineering", review: "2027-01-31", code: "apps/host/lib/rooms.dart"},
];
const show = (onBack = vi.fn()) => {
  render(<FeatureStatesScreen entries={entries} onBack={onBack} today="2026-12-25" />);
  return onBack;
};

describe("FeatureStatesScreen", () => {
  it("groups every feature by state, what still needs someone first, and flags a review that is due", () => {
    show();
    expect(screen.getAllByRole("heading").map((heading) => heading.textContent)).toEqual([
      "What is on", expect.stringMatching(/^Off, waiting on something/u), expect.stringMatching(/^Built, but the last step/u),
      expect.stringMatching(/^On/u),
    ]);
    for (const {title} of entries) expect(screen.getByText(title)).toBeTruthy();
    expect(screen.getByText("Guests · Review was due Dec 1, 2026")).toBeTruthy();
    expect(screen.getByText("Planners · Look again Jan 31, 2027")).toBeTruthy();
  });

  it("searches the titles, reasons and switches", () => {
    show();
    const search = (value: string) => fireEvent.change(screen.getByPlaceholderText("Search features"), {target: {value}});
    search("no screen asks");
    expect(screen.getByText("A guest can appear on a map")).toBeTruthy();
    expect(screen.queryByText("Set up rooms")).toBeNull();
    search("push_enabled");
    expect(screen.getByText("Phone notifications")).toBeTruthy();
    search("zzz");
    expect(screen.getByText("No feature matches.")).toBeTruthy();
  });

  it("opens a feature to say why it is off, what is next and who it waits for", () => {
    const onBack = show();
    fireEvent.click(screen.getByText("A guest can appear on a map"));
    for (const text of ["No screen asks for it.", "Ask the owner.", "The owner", "apps/consumer/lib/map.dart"]) {
      expect(screen.getByText(text)).toBeTruthy();
    }
    fireEvent.click(screen.getByRole("button", {name: "Back to System"}));
    expect(onBack).toHaveBeenCalledOnce();
  });

  it("shows every feature in the real list", () => {
    render(<FeatureStatesScreen onBack={vi.fn()} />);
    for (const {state, title} of featureStates) {
      expect(featureStateGroups.some((group) => group.state === state), title).toBe(true);
      expect(screen.getByText(title)).toBeTruthy();
    }
  });
});
