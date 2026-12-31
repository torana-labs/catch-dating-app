import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {scriptedHostStart} from "../../../stories/fixtures/hostStart";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import {paymentsState, type HostStartClient} from "../model/hostStartClient";
import {provideHostStartClient} from "../model/hostStartClientContext";
import {usePaymentsStartController} from "./usePaymentsStartController";

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});
const start = (patch: Partial<HostStartClient> = {}, organizerId: string | null = "orgRunners") =>
  renderHook(() => usePaymentsStartController(organizerId), {wrapper: ({children}: {children: ReactNode}) =>
    <WebsiteQueryProvider>{provideHostStartClient({...scriptedHostStart().client, ...patch}, children)}</WebsiteQueryProvider>});

describe("starting Razorpay", () => {
  it("closes the tab it opened and says so when the link can't be made", async () => {
    const tab = {closed: false, opener: {}, close: vi.fn(), location: {replace: vi.fn()}};
    vi.stubGlobal("open", () => tab);
    const {result} = start({connectPayments: async () => {throw new Error("unavailable");}});
    await waitFor(() => expect(result.current.state).toBe("none"));
    act(() => result.current.connect());
    await waitFor(() => expect(result.current.failed).toBe(true));
    expect(tab.close).toHaveBeenCalled();
    expect(result.current.opened).toBe(false);
  });

  it("shows no state to a host who may not read it, and asks for nothing without an organizer", async () => {
    const {result} = start({payments: async () => {throw new Error("permission-denied");}});
    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.state).toBeNull();
    const payments = vi.fn(async () => "none" as const);
    const none = start({payments}, null);
    expect(none.result.current.loading).toBe(false);
    expect(payments).not.toHaveBeenCalled();
  });

  it("reads one ready connection as connected, whatever else is there", () => {
    const connection = (status: "connecting" | "ready" | "needsAttention" | "disconnected") => ({connectionId: status, status, mode: "live" as const,
      accountId: null, webhookVerified: false, lastErrorCode: null});
    expect(paymentsState({available: false, connections: [connection("disconnected"), connection("ready")]})).toBe("ready");
    expect(paymentsState({available: true, connections: [connection("needsAttention")]})).toBe("waiting");
    expect(paymentsState({available: true, connections: [connection("disconnected")]})).toBe("none");
    expect(paymentsState({available: false, connections: []})).toBe("unavailable");
  });
});
