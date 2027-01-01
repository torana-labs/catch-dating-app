"use client";

import {useCallback, useEffect, useState} from "react";

export interface CatchResendCooldown {
  /** Whole seconds until a code or link may be sent again; 0 once it may. */
  readonly resendIn: number;
  /** Starts the wait, after a code went out. */
  readonly start: () => void;
  /** Ends it, for a new number or an expired code. */
  readonly clear: () => void;
}

/**
 * The wait before "Send again". It counts to a clock time, so a phone that
 * slept while its reader looked for the message comes back to the right number.
 */
export function useCatchResendCooldown(seconds: number): CatchResendCooldown {
  const [{until, now}, setClock] = useState({until: 0, now: 0});
  const resendIn = Math.max(0, Math.ceil((until - now) / 1000));
  useEffect(() => {
    if (resendIn === 0) return;
    const timer = window.setTimeout(() => setClock((clock) => ({...clock, now: Date.now()})), 1000);
    return () => window.clearTimeout(timer);
  }, [now, resendIn]);
  const start = useCallback(() => {
    const sent = Date.now();
    setClock({until: sent + seconds * 1000, now: sent});
  }, [seconds]);
  const clear = useCallback(() => setClock({until: 0, now: 0}), []);
  return {resendIn, start, clear};
}
