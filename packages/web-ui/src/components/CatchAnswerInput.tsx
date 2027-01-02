"use client";

import type {CSSProperties} from "react";
import {useCatch} from "./catchRootContext";
import styles from "./CatchAnswerInput.module.css";

export interface CatchAnswerOption<T extends string> {
  value: T;
  label: string;
  /** What a screen reader says instead, such as "Put Asha in Maybe" for "Maybe". */
  semanticLabel?: string;
}

export interface CatchAnswerInputProps<T extends string> {
  /** Two to four answers. */
  options: readonly CatchAnswerOption<T>[];
  /** The given answer, or null while there is none. */
  value: T | null;
  /** Called with an answer that is not given yet. Null locks the buttons: the given one stays clear and the others fade. */
  onChanged: ((value: T) => void) | null;
  /** The id of the words that ask, such as the person's name. */
  labelledBy: string;
}

/**
 * A label's width, counted in the width of a "0" and a little generous. The server's page can't measure a label, and
 * counting every letter alike made "Can't make it" a quarter too wide.
 */
export function labelWidth(label: string): number {
  return [...label].reduce((width, letter) => width + (/[ijlI'’.,:!| ]/u.test(letter) ? 0.5 :
    /[ftr()-]/u.test(letter) ? 0.68 : /[mwMW]/u.test(letter) ? 1.5 : /\p{Lu}/u.test(letter) ? 1.2 : 1), 0);
}

/**
 * catch.chip.field.answer. The answer to one question about one person or
 * thing: Yes, Maybe or No. Two to four buttons of one width, as tall as a
 * row's own, the given one filled with ink. Labels that do not fit side by
 * side go two to a line, and one to a line where even that would cut a word.
 * A chip filters a list or picks several.
 */
export function CatchAnswerInput<T extends string>({options, value, onChanged, labelledBy}: CatchAnswerInputProps<T>) {
  const {ground} = useCatch();
  const widest = Math.max(...options.map((option) => labelWidth(option.label)));
  const shape = {"--catch-answer-count": options.length, "--catch-answer-chars": widest.toFixed(2)} as CSSProperties;
  return (
    <div aria-labelledby={labelledBy} className={styles.answers} data-on={ground} role="group" style={shape}>
      {options.map((option) => {
        const given = option.value === value;
        return (
          <button
            aria-label={option.semanticLabel}
            aria-pressed={given}
            className={styles.answer}
            disabled={onChanged === null}
            key={option.value}
            onClick={given ? undefined : () => onChanged?.(option.value)}
            type="button"
          >
            {option.label}
          </button>
        );
      })}
    </div>
  );
}
