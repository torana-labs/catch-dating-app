import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleTestRecords} from "../api/testRecordsRepository";
import type {TestRecordsController} from "../controllers/useTestRecordsController";
import {TestRecordsScreen} from "./TestRecordsScreen";

afterEach(cleanup);
const controller = (overrides: Partial<TestRecordsController> = {}): TestRecordsController => ({data: sampleTestRecords(), loadState: "ready", loadError: null,
  saving: false, change: vi.fn(async () => true), retry: vi.fn(), ...overrides});

describe("Test records", () => {
  it("marks a suggestion, and takes a mark off, one record at a time", () => {
    const shown = controller();
    render(<TestRecordsScreen controller={shown} />);
    expect(screen.getByText("Organizer · it has an event named as a test")).toBeTruthy();
    fireEvent.click(screen.getAllByRole("button", {name: "Mark as test"})[0]!);
    expect(shown.change).toHaveBeenLastCalledWith({kind: "organizer", value: "sample-lantern", test: true});
    fireEvent.click(screen.getAllByRole("button", {name: "Not a test"})[0]!);
    expect(shown.change).toHaveBeenLastCalledWith({kind: "phone", value: "+919000000099", test: false});
  });

  it("marks a phone only once it has its country code", async () => {
    const shown = controller();
    render(<TestRecordsScreen controller={shown} />);
    const field = screen.getByLabelText(/^Phone number/u);
    const button = screen.getByRole("button", {name: "Mark as a test phone"});
    fireEvent.change(field, {target: {value: "90000 00098"}});
    fireEvent.click(button);
    expect(shown.change).not.toHaveBeenCalled();
    fireEvent.change(field, {target: {value: "+91 90000 00098"}});
    fireEvent.click(button);
    expect(shown.change).toHaveBeenCalledWith({kind: "phone", value: "+91 90000 00098", test: true});
    await waitFor(() => expect((field as HTMLInputElement).value).toBe(""));
  });
});
