import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {signInCopy} from "../../../content/account";
import {phoneCodeCopy} from "@content/phoneField";
const api = vi.hoisted(() => ({begin: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({beginWebsiteAccountPhoneVerification: api.begin}));
const reporter = vi.hoisted(() => ({caught: vi.fn()}));
vi.mock("@catch/web-config/errorReporting", () => ({reportCaughtError: reporter.caught}));
import {signInResendCooldownSeconds, useSignInSheetController} from "./useSignInSheetController";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {signedInHintKey} from "../model/signInModel";

function harness() {
  const onSignedIn = vi.fn();
  const client = new QueryClient();
  const wrapper = ({children}: PropsWithChildren) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return {onSignedIn, ...renderHook(() => useSignInSheetController({onSignedIn}), {wrapper})};
}
beforeEach(() => {vi.clearAllMocks(); window.localStorage.clear();});

describe("sign-in sheet", () => {
  it("signs in with a phone code and remembers the device has an account", async () => {
    const clear = vi.fn(); const confirm = vi.fn().mockResolvedValue({uid: "u"});
    api.begin.mockResolvedValue({clear, confirm});
    const h = harness();
    act(() => h.result.current.setPhone("+91 98765 43210"));
    await act(async () => h.result.current.sendCode());
    expect(api.begin).toHaveBeenCalledWith("+919876543210", h.result.current.recaptchaId);
    expect(h.result.current.stage).toBe("code");
    expect(h.result.current.status).toEqual({message: "We sent a code to +919876543210. Enter it to sign in.", tone: "is-success"});
    act(() => h.result.current.setCode("12a3456"));
    expect(h.result.current.code).toBe("123456");
    await act(async () => h.result.current.verify());
    expect(confirm).toHaveBeenCalledWith("123456");
    expect(h.onSignedIn).toHaveBeenCalled();
    expect(window.localStorage.getItem(signedInHintKey)).toBe("1");
    expect(h.result.current.stage).toBe("start");
  });
  it("refuses a malformed phone before loading Firebase", async () => {
    const h = harness();
    act(() => h.result.current.setPhone("98765"));
    await act(async () => h.result.current.sendCode());
    expect(api.begin).not.toHaveBeenCalled();
    expect(h.result.current.status).toEqual({message: phoneCodeCopy.invalidPhone, tone: "is-error"});
  });
  it("names a wrong code and keeps the code step", async () => {
    api.begin.mockResolvedValue({clear: vi.fn(), confirm: vi.fn().mockRejectedValue(Object.assign(new Error("x"), {code: "auth/invalid-verification-code"}))});
    const h = harness();
    act(() => h.result.current.setPhone("+919876543210"));
    await act(async () => h.result.current.sendCode());
    act(() => h.result.current.setCode("000000"));
    await act(async () => h.result.current.verify());
    expect(h.result.current.status.message).toBe(phoneCodeCopy.invalidCode);
    expect(h.result.current.stage).toBe("code");
    expect(h.onSignedIn).not.toHaveBeenCalled();
  });
  it("keeps an expired code's step and offers another at once", async () => {
    api.begin.mockResolvedValue({clear: vi.fn(), confirm: vi.fn().mockRejectedValue(Object.assign(new Error("x"), {code: "auth/code-expired"}))});
    const h = harness();
    act(() => h.result.current.setPhone("+919876543210"));
    await act(async () => h.result.current.sendCode());
    act(() => h.result.current.setCode("000000"));
    await act(async () => h.result.current.verify());
    expect(h.result.current).toMatchObject({stage: "code", code: "", resendIn: 0,
      status: {message: phoneCodeCopy.verificationExpired, tone: "is-error"}});
    await act(async () => h.result.current.resend());
    expect(api.begin).toHaveBeenCalledTimes(2);
  });
  it("says to wait after too many tries, and keeps the first code when another can't be sent", async () => {
    const clear = vi.fn(); const confirm = vi.fn().mockResolvedValue({uid: "u"});
    api.begin.mockResolvedValueOnce({clear, confirm})
      .mockRejectedValueOnce(Object.assign(new Error("x"), {code: "auth/too-many-requests"}));
    const h = harness();
    act(() => h.result.current.setPhone("+919876543210"));
    await act(async () => h.result.current.sendCode());
    await act(async () => h.result.current.sendCode());
    expect(h.result.current.status).toEqual({message: phoneCodeCopy.tooManyRequests, tone: "is-error"});
    expect(clear).not.toHaveBeenCalled();
    act(() => h.result.current.setCode("123456"));
    await act(async () => h.result.current.verify());
    expect(h.onSignedIn).toHaveBeenCalledOnce();
  });
  it("checks a code once however often Sign in is pressed", async () => {
    let done!: (value: unknown) => void;
    const confirm = vi.fn(() => new Promise((resolve) => {done = resolve;}));
    api.begin.mockResolvedValue({clear: vi.fn(), confirm});
    const h = harness();
    act(() => h.result.current.setPhone("+919876543210"));
    await act(async () => h.result.current.sendCode());
    act(() => h.result.current.setCode("123456"));
    await act(async () => {void h.result.current.verify(); void h.result.current.verify();});
    expect(confirm).toHaveBeenCalledOnce();
    await act(async () => done({uid: "u"}));
    expect(h.onSignedIn).toHaveBeenCalledOnce();
  });
  it("keeps the typed number when the sheet closes, and offers no other way in", () => {
    const h = harness();
    act(() => h.result.current.setPhone("+91 98765 43210"));
    act(() => h.result.current.reset());
    expect(h.result.current.phone).toBe("+91 98765 43210");
    expect(h.result.current.stage).toBe("start");
    expect(Object.keys(h.result.current)).not.toEqual(expect.arrayContaining(["google", "sendLink", "email"]));
  });
  it("counts down before offering to resend, then sends a fresh code to the same number", async () => {
    vi.useFakeTimers();
    try {
      api.begin.mockResolvedValue({clear: vi.fn(), confirm: vi.fn()});
      const h = harness();
      act(() => h.result.current.setPhone("+91 98765 43210"));
      await act(async () => h.result.current.sendCode());
      expect(h.result.current.resendIn).toBe(signInResendCooldownSeconds);
      await act(async () => h.result.current.resend());
      expect(api.begin).toHaveBeenCalledTimes(1);
      for (let second = 0; second < signInResendCooldownSeconds; second++) act(() => {vi.advanceTimersByTime(1000);});
      expect(h.result.current.resendIn).toBe(0);
      await act(async () => h.result.current.resend());
      expect(api.begin).toHaveBeenCalledTimes(2);
      expect(api.begin).toHaveBeenLastCalledWith("+919876543210", h.result.current.recaptchaId);
      expect(h.result.current.resendIn).toBe(signInResendCooldownSeconds);
      act(() => h.result.current.changePhone());
      expect(h.result.current.resendIn).toBe(0);
    } finally {vi.useRealTimers();}
  });
  it("waits as long as the apps before a resend", () => {
    const motion = readFileSync(resolve(process.cwd(), "../packages/catch_tokens/lib/src/semantic/catch_motion.dart"), "utf8");
    expect(motion).toContain(`authOtpResendCooldown = Duration(seconds: ${signInResendCooldownSeconds})`);
  });
  it("reports a failed send that is ours to fix by its fixed name, and keeps the visitor's number out of it", async () => {
    api.begin.mockRejectedValue(Object.assign(new Error("Firebase: reCAPTCHA failed for +919876543210"), {code: "auth/captcha-check-failed"}));
    const h = harness();
    act(() => h.result.current.setPhone("+91 98765 43210"));
    await act(async () => h.result.current.sendCode());
    expect(h.result.current.status).toEqual({message: signInCopy.failed, tone: "is-error"});
    expect(reporter.caught.mock.calls.map(([error]) => (error as Error).message)).toEqual(["sign-in send-code failed: auth/captcha-check-failed"]);
  });
  it("reports nothing for a wrong code or a malformed number, which the visitor fixes", async () => {
    api.begin.mockResolvedValue({clear: vi.fn(), confirm: vi.fn().mockRejectedValue(Object.assign(new Error("x"), {code: "auth/invalid-verification-code"}))});
    const h = harness();
    act(() => h.result.current.setPhone("98765"));
    await act(async () => h.result.current.sendCode());
    act(() => h.result.current.setPhone("+919876543210"));
    await act(async () => h.result.current.sendCode());
    act(() => h.result.current.setCode("000000"));
    await act(async () => h.result.current.verify());
    expect(reporter.caught).not.toHaveBeenCalled();
  });
});
