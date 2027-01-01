"use client";

import {useEffect, useRef, useState, type CSSProperties} from "react";
import styles from "./CatchCodeInput.module.css";

/** Flutter `CatchCodeInputStatus`. */
export type CatchCodeInputStatus = "ready" | "error";

export interface CatchCodeInputProps {
  autofocus?: boolean;
  /** Cell height in px; defaults to 64. */
  height?: number;
  onChanged: (value: string) => void;
  /** Called with the code on Enter. */
  onSubmitted: (value: string) => void;
  /** The input's accessible name, such as "6-digit code sent to 98765 43210". */
  semanticsLabel: string;
  /** Defaults to ready; error outlines every cell. */
  status?: CatchCodeInputStatus;
  /** Web only: a controlled code, in place of Flutter's controller. */
  value?: string;
}

/** Every code on the web has six digits. */
const cells = 6;
const digitsOnly = (text: string) => text.replace(/\D/g, "").slice(0, cells);

/** The code in pasted text: a run of exactly six digits ("Your code is 482913."), else its digits ("482 913"). */
const pastedCode = (text: string) => text.match(/(?<!\d)\d{6}(?!\d)/u)?.[0] ?? digitsOnly(text);

/**
 * A one-time code: fixed digit cells over one real input, so paste, SMS
 * autofill, keyboards and screen readers all use a single text field. A paste
 * replaces the whole code, spaces and message text aside. A refused code takes
 * the focus selected, so the next digit typed starts it again.
 */
export function CatchCodeInput({
  autofocus = false,
  height,
  onChanged,
  onSubmitted,
  semanticsLabel,
  status = "ready",
  value,
}: CatchCodeInputProps) {
  const [own, setOwn] = useState("");
  const input = useRef<HTMLInputElement>(null);
  // The page stays where its reader is: the browser's own autofocus scrolls.
  useEffect(() => {if (autofocus) input.current?.focus({preventScroll: true});}, [autofocus]);
  useEffect(() => {
    if (status !== "error") return;
    input.current?.focus({preventScroll: true});
    input.current?.select();
  }, [status]);
  const code = digitsOnly(value ?? own);
  const done = code.length >= cells;
  const activeIndex = Math.min(code.length, cells - 1);
  const geometry = height === undefined ? undefined : {"--catch-code-height": `${height}px`} as CSSProperties;
  const change = (next: string) => {
    if (value === undefined) setOwn(next);
    onChanged(next);
  };
  return (
    <div className={styles.code} data-status={status} style={geometry}>
      <div aria-hidden="true" className={styles.cells}>
        {Array.from({length: cells}, (_, index) => {
          const isActive = !done && index === activeIndex;
          return (
            <span className={styles.cell} data-active={isActive || undefined} key={index}>
              {code[index] ?? (isActive ? <span className={styles.caret} /> : null)}
            </span>
          );
        })}
      </div>
      <input
        aria-invalid={status === "error" || undefined}
        aria-label={semanticsLabel}
        autoComplete="one-time-code"
        className={styles.input}
        enterKeyHint="done"
        inputMode="numeric"
        maxLength={cells}
        onChange={(event) => {
          change(digitsOnly(event.target.value));
        }}
        onKeyDown={(event) => {
          if (event.key === "Enter") onSubmitted(code);
        }}
        // The browser cuts a paste to maxLength before React sees it: "482 913" would lose its last digit.
        onPaste={(event) => {
          const next = pastedCode(event.clipboardData.getData("text"));
          if (!next) return;
          event.preventDefault();
          change(next);
        }}
        pattern="[0-9]*"
        ref={input}
        type="text"
        value={code}
      />
    </div>
  );
}
