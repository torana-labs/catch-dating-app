import {act, renderHook} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {useCatchResendCooldown} from "./useCatchResendCooldown";

beforeEach(() => {vi.useFakeTimers();});
afterEach(() => {vi.useRealTimers();});

it("counts down from a send, and can be ended", () => {
  const {result} = renderHook(() => useCatchResendCooldown(60));
  expect(result.current.resendIn).toBe(0);
  act(() => result.current.start());
  expect(result.current.resendIn).toBe(60);
  act(() => {vi.advanceTimersByTime(1000);});
  expect(result.current.resendIn).toBe(59);
  act(() => result.current.clear());
  expect(result.current.resendIn).toBe(0);
});

it("catches up after the phone slept", () => {
  const {result} = renderHook(() => useCatchResendCooldown(60));
  act(() => result.current.start());
  vi.setSystemTime(Date.now() + 45_000);
  act(() => {vi.advanceTimersByTime(1000);});
  expect(result.current.resendIn).toBe(14);
});
