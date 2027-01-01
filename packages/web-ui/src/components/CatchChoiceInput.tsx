"use client";

import type {KeyboardEvent} from "react";
import {CatchChip, type CatchChipAccent, type CatchChipMode} from "./CatchChip";
import {CatchChoiceTile} from "./CatchChoiceTile";
import styles from "./CatchChoiceInput.module.css";

interface CheckedProps<T> {
  /** The group's accessible name. */
  label?: string;
  values: readonly T[];
  itemLabelBuilder: (value: T) => string;
  selected: ReadonlySet<T>;
  onChanged: ((value: ReadonlySet<T>) => void) | null;
  mode: CatchChipMode;
  allowEmptySelection?: boolean;
  itemAccentBuilder?: (value: T) => CatchChipAccent | undefined;
}
export type CatchChoiceInputProps<T> =
  | (CheckedProps<T> & {recipe?: "choice"})
  | (Omit<CheckedProps<T>, "mode" | "allowEmptySelection" | "itemAccentBuilder"> & {
      recipe: "described"; itemSubtitleBuilder: (value: T) => string});

/** Shared caller-owned cardinality. Schema projection, item keys and Flutter
 * field-close notifications remain native-only. One of a few short words in a
 * form is a CatchPageTabBar with answer. */
export function CatchChoiceInput<T>(props: CatchChoiceInputProps<T>) {
  function navigate(event: KeyboardEvent<HTMLDivElement>) {
    if (!["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Home", "End"].includes(event.key)) return;
    const buttons = Array.from(event.currentTarget.querySelectorAll<HTMLButtonElement>('button[role="radio"]:enabled'));
    const index = buttons.indexOf(event.target as HTMLButtonElement);
    if (index < 0) return;
    event.preventDefault();
    const rtl = getComputedStyle(event.currentTarget).direction === "rtl";
    const backward = event.key === "ArrowUp" || event.key === (rtl ? "ArrowRight" : "ArrowLeft");
    const next = event.key === "Home" ? 0 : event.key === "End" ? buttons.length - 1
      : (index + (backward ? -1 : 1) + buttons.length) % buttons.length;
    buttons[next]?.focus(); buttons[next]?.click();
  }

  const mode = props.recipe === "described" ? "single" : props.mode;
  const selected = new Set([...props.selected].filter((value) => props.values.includes(value)));
  if (mode === "single" && selected.size > 1) throw new RangeError("Single choice accepts at most one selected value");
  function pick(value: T) {
    if (props.onChanged === null) return;
    const next = new Set(selected);
    const allowEmpty = props.recipe !== "described" && props.allowEmptySelection;
    if (mode === "multiple") {
      if (next.has(value)) { if (!allowEmpty && next.size === 1) return; next.delete(value); }
      else next.add(value);
    } else { const wasSelected = next.has(value); next.clear(); if (!wasSelected || !allowEmpty) next.add(value); }
    props.onChanged(next);
  }
  return <div aria-label={props.label} className={props.recipe === "described" ? styles.described : styles.choices}
    role={mode === "single" ? "radiogroup" : "group"} onKeyDown={navigate}>
    {props.values.map((value, index) => props.recipe === "described"
      ? <CatchChoiceTile key={index} title={props.itemLabelBuilder(value)} subtitle={props.itemSubtitleBuilder(value)}
          selected={selected.has(value)} onTap={props.onChanged === null ? null : () => pick(value)} />
      : <CatchChip key={index} recipe="choice" label={props.itemLabelBuilder(value)} mode={mode}
          selected={selected.has(value)} accent={props.itemAccentBuilder?.(value)} onPressed={props.onChanged === null ? null : () => pick(value)} />)}
  </div>;
}
