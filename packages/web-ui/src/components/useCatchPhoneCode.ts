"use client";

import {useCallback, useEffect, useRef, useState} from "react";
import type {CatchPhoneCodeStepProps} from "./CatchPhoneCodeStep";
import {useCatchResendCooldown} from "./useCatchResendCooldown";

export interface CatchPhoneCodeOptions {
  /** The typed number as +E.164, or null when it isn't one. */
  normalize: (typed: string) => string | null | Promise<string | null>;
  /** Sends a code; the app keeps the challenge, and may keep the last one until this resolves. */
  send: (phone: string) => Promise<void>;
  /** Checks the code. Resolves once the person is signed in. */
  verify: (code: string) => Promise<void>;
  /** Forgets the challenge. */
  drop: () => void;
  /** A failure in the page's words. */
  explain: (error: unknown, step: "send" | "verify") => string;
  /** Whether a refused code can never work, so Resend is offered at once. */
  isExpired: (error: unknown) => boolean;
  invalidPhone: string;
  malformedCode: string;
  resendSeconds: number;
}

type StepState = Pick<CatchPhoneCodeStepProps, "step" | "phone" | "onPhoneChanged" | "code" | "onCodeChanged" | "onSend" |
  "onVerify" | "onResend" | "onChangeNumber" | "resendIn" | "pending" | "error">;

/**
 * CatchPhoneCodeStep's state for a page whose only business is the code: one
 * request at a time, a resend wait, and a used or expired code forgotten.
 * `field` spreads onto the step. A page that does more with the code, such as
 * a booking, keeps its own state and passes the step the same props.
 */
export function useCatchPhoneCode(options: CatchPhoneCodeOptions): {field: StepState; reset: () => void} {
  const latest = useRef(options);
  latest.current = options;
  const [step, setStep] = useState<"phone" | "code">("phone");
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [pending, setPending] = useState(false);
  const {resendIn, start, clear} = useCatchResendCooldown(options.resendSeconds);
  const busy = useRef(false);
  const mounted = useRef(false);
  useEffect(() => {
    mounted.current = true;
    return () => {mounted.current = false; latest.current.drop();};
  }, []);

  const run = async (at: "send" | "verify", work: () => Promise<void>) => {
    if (busy.current) return;
    busy.current = true;
    setPending(true); setError(null);
    try {
      await work();
      if (!mounted.current) latest.current.drop();
    } catch (failure) {
      if (!mounted.current) return;
      setError(latest.current.explain(failure, at));
      if (at === "verify" && latest.current.isExpired(failure)) {latest.current.drop(); setCode(""); clear();}
    } finally {
      busy.current = false;
      if (mounted.current) setPending(false);
    }
  };
  const send = () => run("send", async () => {
    const number = await latest.current.normalize(phone);
    if (!number) {setError(latest.current.invalidPhone); return;}
    await latest.current.send(number);
    if (!mounted.current) return;
    setCode(""); setStep("code"); start();
  });
  const verify = () => {
    if (!/^\d{6}$/u.test(code)) {setError(latest.current.malformedCode); return;}
    void run("verify", async () => {
      await latest.current.verify(code);
      latest.current.drop();
      if (!mounted.current) return;
      setPhone(""); setCode(""); setStep("phone"); clear();
    });
  };
  const back = useCallback(() => {
    if (busy.current) return;
    latest.current.drop();
    setCode(""); setStep("phone"); setError(null); clear();
  }, [clear]);
  const reset = useCallback(() => {back(); if (!busy.current) setPhone("");}, [back]);

  return {
    field: {step, phone, onPhoneChanged: setPhone, code, onCodeChanged: setCode, onSend: () => void send(), onVerify: verify,
      onResend: () => {if (resendIn === 0) void send();}, onChangeNumber: back, resendIn, pending, error},
    reset,
  };
}
