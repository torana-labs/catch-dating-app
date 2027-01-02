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
 * catch.chip.field.answer. The answer to one question about one person or
 * thing: Yes, Maybe or No. Two to four buttons of one width, as tall as a
 * row's own, the given one filled with ink. Labels that do not fit side by
 * side go two to a line, and one to a line where even that would cut a word.
 * A chip filters a list or picks several.
 */
export function CatchAnswerInput<T extends string>({options, value, onChanged, labelledBy}: CatchAnswerInputProps<T>) {
  const {ground} = useCatch();
  const longest = Math.max(...options.map((option) => option.label.length));
  const shape = {"--catch-answer-count": options.length, "--catch-answer-chars": longest} as CSSProperties;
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
