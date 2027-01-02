"use client";

import {type KeyboardEvent, useEffect, useRef, useState} from "react";
import styles from "./CatchSearchField.module.css";

export interface CatchSearchFieldCopy {
  searchLabel: string;
  clearTooltip: (placeholder: string) => string;
}
export interface CatchSearchFieldProps {
  copy: CatchSearchFieldCopy;
  value?: string;
  placeholder?: string;
  onChanged?: (value: string) => void;
  autofocus?: boolean;
  onSubmitted?: (value: string) => void;
  semanticLabel?: string;
}
const searchGlyph = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24">
  <circle cx="10.5" cy="10.5" r="6.5" /><path d="m16 16 4.5 4.5" />
</svg>;
const clearGlyph = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24">
  <circle cx="12" cy="12" r="9" /><path d="m9 9 6 6m0-6-6 6" />
</svg>;
/** Flutter's search field at its compact size: it says what it searches and clears itself. */
export function CatchSearchField({
  copy, value = "", placeholder = copy.searchLabel, onChanged, autofocus = false, onSubmitted, semanticLabel,
}: CatchSearchFieldProps) {
  const [query, setQuery] = useState(value);
  const input = useRef<HTMLInputElement>(null);
  // The native component owns a text controller and accepts subsequent external
  // query changes. Typing still works when the caller does not bind onChanged.
  useEffect(() => { setQuery(value); }, [value]);
  useEffect(() => {
    if (autofocus) input.current?.focus();
  }, [autofocus]);

  function clear() {
    setQuery("");
    onChanged?.("");
    input.current?.focus();
  }
  function submit(event: KeyboardEvent<HTMLInputElement>) {
    if (event.key !== "Enter" || event.nativeEvent.isComposing) return;
    event.preventDefault();
    onSubmitted?.(event.currentTarget.value);
    event.currentTarget.blur();
  }
  const clearLabel = copy.clearTooltip(placeholder);

  return (
    <span className={styles.search}>
      <span className={styles.field}>
        <span className={styles.leading}>{searchGlyph}</span>
        <input ref={input} className={styles.input} type="search"
          aria-label={semanticLabel ?? placeholder} placeholder={placeholder} value={query}
          onChange={(event) => {
            setQuery(event.currentTarget.value);
            onChanged?.(event.currentTarget.value);
          }}
          onKeyDown={submit} />
        {query.length > 0 ? (
          <button className={styles.action} type="button" aria-label={clearLabel} title={clearLabel} onClick={clear}>
            {clearGlyph}
          </button>
        ) : <span className={styles.actionSpace} aria-hidden="true" />}
      </span>
    </span>
  );
}
