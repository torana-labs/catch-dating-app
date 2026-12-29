import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {resetSampleWebAddresses} from "../api/webAddressesRepository";
import {WebAddressesRouteScreen} from "./WebAddressesRouteScreen";

describe("Settings → Web addresses", () => {
  beforeEach(() => resetSampleWebAddresses());
  afterEach(cleanup);

  const open = async () => {
    const onError = vi.fn();
    const onNotice = vi.fn();
    const {wrapper} = createQueryHarness();
    render(<WebAddressesRouteScreen onError={onError} onNotice={onNotice} />, {wrapper});
    await screen.findByText("www.moonmoth.example");
    return {onError, onNotice};
  };
  const button = (name: string) => screen.getByRole("button", {name}) as HTMLButtonElement;

  it("approves an address that was held", async () => {
    const {onNotice} = await open();
    expect(screen.getByText("Needs your check")).toBeTruthy();
    expect(screen.getByText("Contains the word payments")).toBeTruthy();
    fireEvent.click(button("Approve www.harbor-payments.example"));
    fireEvent.click(button("Approve"));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith("Approved."));
    expect(screen.queryByText("Needs your check")).toBeNull();
  });

  it("suspends one with a reason, then brings it back", async () => {
    const {onNotice} = await open();
    fireEvent.click(button("Suspend www.moonmoth.example"));
    expect(button("Suspend").disabled).toBe(true);
    fireEvent.change(screen.getByRole("textbox", {name: "Why"}), {target: {value: "Reported by a guest"}});
    fireEvent.click(button("Suspend"));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith("Suspended. The address stops within a minute."));
    expect(await screen.findByText("Reported by a guest")).toBeTruthy();
    fireEvent.click(button("Bring back www.moonmoth.example"));
    fireEvent.change(screen.getByRole("textbox", {name: "Why"}), {target: {value: "Sorted out"}});
    fireEvent.click(button("Bring back"));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith("The address is back."));
    expect(screen.getByText("Live")).toBeTruthy();
  });
});
