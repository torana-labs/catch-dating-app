import {act, renderHook, waitFor} from "@testing-library/react";
import {describe, expect, it} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {
  peopleSearchQuery,
  usePeopleSearchController,
} from "./usePeopleSearchController";

describe("usePeopleSearchController", () => {
  it("searches only when submitted", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => usePeopleSearchController(),
      {wrapper});
    act(() => result.current.setDraft("Arjun"));
    expect(result.current.loadState).toBe("idle");
    act(() => result.current.search());
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.result?.kind).toBe("name");
    expect(result.current.selected?.uid).toBe("user_829");
  });

  it("finds a person by user id", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => usePeopleSearchController(),
      {wrapper});
    act(() => result.current.setDraft("user_412"));
    act(() => result.current.search());
    await waitFor(() => expect(result.current.rows).toHaveLength(1));
    expect(result.current.result?.kind).toBe("uid");
  });

  it("finds a person from a pasted record path or uid: value", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => usePeopleSearchController(),
      {wrapper});
    act(() => result.current.setDraft(" /users/user_412 "));
    act(() => result.current.search());
    expect(result.current.submitted).toBe("user_412");
    await waitFor(() => expect(result.current.result?.kind).toBe("uid"));
  });

  it("strips only the record forms the old Users page took", () => {
    expect(peopleSearchQuery("users/abc_123")).toBe("abc_123");
    expect(peopleSearchQuery("UID: abc-123")).toBe("abc-123");
    expect(peopleSearchQuery("uid:abc_123")).toBe("abc_123");
    expect(peopleSearchQuery("users/abc/photos")).toBe("users/abc/photos");
    expect(peopleSearchQuery("Arjun M")).toBe("Arjun M");
    expect(peopleSearchQuery(" 98200 41120 ")).toBe("98200 41120");
  });
});
