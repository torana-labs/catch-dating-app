import {act, renderHook, waitFor} from "@testing-library/react";
import {describe, expect, it} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useMoneyIssuesController} from "./useMoneyIssuesController";

describe("useMoneyIssuesController", () => {
  it("confirms a booking and moves to the next issue", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useMoneyIssuesController(), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.rows[0].kind).toBe("payment");
    expect(result.current.next?.kind).toBe("refund");
    await act(async () => {
      expect(await result.current.confirmBooking("Ticket sent")).toBe(true);
    });
    await waitFor(() => expect(result.current.lastOutcome?.result)
      .toBe("admitted"));
    expect(result.current.selected?.kind).toBe("refund");
    act(() => result.current.setKind("bill"));
    expect(result.current.rows.map((issue) => issue.kind)).toEqual(["bill"]);
  });

  it("records a refund made elsewhere and closes its issue", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useMoneyIssuesController(), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    const refund = result.current.rows.find((issue) => issue.kind === "refund");
    act(() => result.current.select(refund!.issueId));
    expect(result.current.selected?.canRecordRefund).toBe(true);
    await act(async () => {
      expect(await result.current.recordRefund("Bank transfer, ref 4471"))
        .toBe(true);
    });
    await waitFor(() => expect(result.current.lastOutcome?.result)
      .toBe("refunded"));
    expect(result.current.rows.some((issue) =>
      issue.issueId === refund!.issueId)).toBe(false);
  });

  it("keeps what is on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useMoneyIssuesController(), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });
});
