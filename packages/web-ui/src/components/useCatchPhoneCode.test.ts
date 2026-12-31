import {act, renderHook} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {useCatchPhoneCode, type CatchPhoneCodeOptions} from "./useCatchPhoneCode";

beforeEach(() => {vi.useFakeTimers();});
afterEach(() => {vi.useRealTimers();});

const event = {} as never;
function harness(patch: Partial<CatchPhoneCodeOptions> = {}) {
  const options = {normalize: (typed: string) => /^\+\d{12}$/u.test(typed) ? typed : null, send: vi.fn(async () => undefined),
    verify: vi.fn(async () => undefined), drop: vi.fn(), explain: vi.fn((_error: unknown, step: string) => `${step} failed`),
    isExpired: (error: unknown) => error === "expired", invalidPhone: "Bad number", malformedCode: "Six digits", resendSeconds: 60, ...patch};
  const hook = renderHook(() => useCatchPhoneCode(options));
  return {options, field: () => hook.result.current.field, reset: () => hook.result.current.reset(), unmount: hook.unmount};
}
async function toCode(h: ReturnType<typeof harness>, code = "123456") {
  act(() => h.field().onPhoneChanged("+919876543210"));
  await act(async () => h.field().onSend(event));
  act(() => h.field().onCodeChanged(code));
}

it("refuses a wrong number without sending, then sends once however often it is pressed", async () => {
  let sent!: () => void;
  const h = harness({send: vi.fn(() => new Promise<void>((done) => {sent = done;}))});
  await act(async () => h.field().onSend(event));
  expect(h.field()).toMatchObject({step: "phone", error: "Bad number"});
  act(() => h.field().onPhoneChanged("+919876543210"));
  await act(async () => {h.field().onSend(event); h.field().onSend(event);});
  expect(h.options.send).toHaveBeenCalledOnce();
  expect(h.field().pending).toBe(true);
  await act(async () => sent());
  expect(h.field()).toMatchObject({step: "code", pending: false, resendIn: 60});
});

it("resends only after the wait, and changing the number ends it", async () => {
  const h = harness();
  await toCode(h);
  await act(async () => h.field().onResend());
  expect(h.options.send).toHaveBeenCalledOnce();
  for (let second = 0; second < 60; second++) act(() => {vi.advanceTimersByTime(1000);});
  await act(async () => h.field().onResend());
  expect(h.options.send).toHaveBeenCalledTimes(2);
  expect(h.field()).toMatchObject({code: "", resendIn: 60});
  act(() => h.field().onChangeNumber());
  expect(h.field()).toMatchObject({step: "phone", phone: "+919876543210", resendIn: 0});
  expect(h.options.drop).toHaveBeenCalled();
});

it("keeps a wrong code to fix, and offers another at once when it expired", async () => {
  const h = harness({verify: vi.fn().mockRejectedValueOnce("wrong").mockRejectedValueOnce("expired").mockResolvedValue(undefined)});
  await toCode(h);
  await act(async () => h.field().onVerify(event));
  expect(h.field()).toMatchObject({step: "code", code: "123456", error: "verify failed", resendIn: 60});
  await act(async () => h.field().onVerify(event));
  expect(h.field()).toMatchObject({step: "code", code: "", error: "verify failed", resendIn: 0});
  act(() => h.field().onCodeChanged("12"));
  act(() => h.field().onVerify(event));
  expect(h.field().error).toBe("Six digits");
  expect(h.options.verify).toHaveBeenCalledTimes(2);
});

it("forgets a code that arrives after the page is gone", async () => {
  let sent!: () => void;
  const h = harness({send: vi.fn(() => new Promise<void>((done) => {sent = done;}))});
  act(() => h.field().onPhoneChanged("+919876543210"));
  await act(async () => h.field().onSend(event));
  h.unmount();
  await act(async () => sent());
  expect(h.options.drop).toHaveBeenCalledTimes(2);
});
