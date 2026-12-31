import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleNotifySignups, type CityOpening, type SignupGroup} from "../api/notifySignupsRepository";
import type {NotifySignupsController} from "../controllers/useNotifySignupsController";
import {NotifySignupsScreen} from "./NotifySignupsScreen";

afterEach(cleanup);

const groups = sampleNotifySignups(null).groups;
const openCity = groups[1]!;

function setup(group: SignupGroup | null, options: {canApprove?: boolean; blockedBy?: CityOpening["blockedBy"]} = {}) {
  const controller: NotifySignupsController = {data: sampleNotifySignups(group, {blockedBy: null, ...options}), loadState: "ready",
    loadError: null, group, groupLoading: false, isWorking: false, open: vi.fn(), retry: vi.fn(),
    exportNumbers: vi.fn(async () => null), approve: vi.fn(async () => true)};
  const onExport = vi.fn();
  render(<NotifySignupsScreen controller={controller} onExport={onExport} />);
  return {controller, onExport};
}

describe("Get notified", () => {
  it("lists people by city and by what they asked for, and says who exported numbers", () => {
    const {controller, onExport} = setup(null);
    const table = screen.getByRole("table", {name: "Sign-ups by city"});
    expect(within(table).getAllByText("City opening")).toHaveLength(4);
    expect(within(table).getByText("App launch")).toBeTruthy();
    expect(screen.getByText("sample-owner")).toBeTruthy();
    fireEvent.click(within(table).getByText("184"));
    expect(controller.open).toHaveBeenCalledWith(groups[0]);
    fireEvent.click(screen.getByRole("button", {name: "Export all"}));
    expect(onExport).toHaveBeenCalled();
  });

  it("says what a city's people would come to, and nothing where nobody said", () => {
    setup(groups[0]!);
    expect(screen.getByText("Run clubs 92, Dinners 61, Racket sports 37")).toBeTruthy();
    cleanup();
    setup(groups[2]!);
    expect(screen.queryByText("What they'd come to")).toBeNull();
  });

  it("messages an open city only after the owner has seen the words and confirmed", () => {
    const {controller} = setup(openCity);
    expect(screen.getAllByText(/You asked us to message you the day we opened/u).length).toBeGreaterThan(0);
    expect(screen.getByText(/93 people would get it, once each\. 3 people said STOP and won't\./u)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Message 93 people"}));
    expect(controller.approve).not.toHaveBeenCalled();
    const dialog = screen.getByRole("dialog");
    fireEvent.click(within(dialog).getByRole("button", {name: "Message 93 people"}));
    expect(controller.approve).toHaveBeenCalledWith(controller.data!.opening);
  });

  it("says why a message can't be sent, and offers nothing to press", () => {
    setup(openCity, {blockedBy: "switchedOff"});
    expect(screen.getByText(/isn't switched on yet/u)).toBeTruthy();
    expect(screen.getByRole<HTMLButtonElement>("button", {name: "Message 93 people"}).disabled).toBe(true);
    cleanup();
    setup(openCity, {canApprove: false});
    expect(screen.getByText("Only the owner can approve this.")).toBeTruthy();
    expect(screen.getByRole<HTMLButtonElement>("button", {name: "Message 93 people"}).disabled).toBe(true);
    cleanup();
    setup(groups[0]!);
    expect(screen.getByText("You can send this once the city is live.")).toBeTruthy();
  });

  it("has no message to send to people who asked about the app", () => {
    setup(groups[2]!);
    expect(screen.queryByText("Tell them we're open")).toBeNull();
    expect(screen.getByRole("table", {name: "People who asked"})).toBeTruthy();
  });
});
