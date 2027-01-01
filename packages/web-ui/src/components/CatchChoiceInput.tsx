"use client";

import {type KeyboardEvent, type ReactNode, useEffect, useId, useRef, useState} from "react";
import {CatchChip, type CatchChipMode} from "./CatchChip";
import {CatchChoiceTile} from "./CatchChoiceTile";
import {CatchText} from "./CatchText";
import styles from "./CatchChoiceInput.module.css";

export interface CatchOption<T> {
  value: T;
  label: string;
  icon?: ReactNode;
  semanticLabel?: string;
  enabled?: boolean;
  disabledReason?: string;
}
interface CheckedProps<T> {
  values: readonly T[];
  itemLabelBuilder: (value: T) => string;
  selected: ReadonlySet<T>;
  onChanged: ((value: ReadonlySet<T>) => void) | null;
  mode: CatchChipMode;
}
export type CatchChoiceInputProps<T> =
  | (CheckedProps<T> & {recipe?: "choice"})
  | (Omit<CheckedProps<T>, "mode"> & {
      recipe: "described"; itemSubtitleBuilder: (value: T) => string})
  | (CheckedProps<T> & {recipe: "form"; label: string | null})
  | {recipe: "segmented"; options: readonly CatchOption<T>[]; selected: T | null;
      onChanged?: ((value: T) => void) | null};

/** Shared caller-owned cardinality. Schema projection, item keys and Flutter
 * field-close/pager notifications remain native-only. */
export function CatchChoiceInput<T>(props: CatchChoiceInputProps<T>) {
  const id = useId();
  const rail = useRef<HTMLDivElement>(null);
  const [railOverflows, setRailOverflows] = useState(false);
  const selectedIndex = props.recipe === "segmented"
    ? props.options.findIndex((option) => Object.is(option.value, props.selected)) : -1;
  useEffect(() => {
    const container = rail.current;
    const target = container?.querySelector<HTMLButtonElement>('[aria-pressed="true"]');
    if (!container || !target) return;
    const reveal = () => {
      const box = container.getBoundingClientRect(); const item = target.getBoundingClientRect();
      if (item.left < box.left) container.scrollLeft += item.left - box.left;
      else if (item.right > box.right) container.scrollLeft += item.right - box.right;
    };
    reveal();
    const observer = typeof ResizeObserver === "undefined" ? undefined : new ResizeObserver(reveal);
    observer?.observe(container); observer?.observe(target);
    return () => observer?.disconnect();
  }, [selectedIndex]);

  // A scrolling rail must stay reachable by keyboard (axe
  // scrollable-region-focusable). Its options are the tab stops while any is
  // enabled; when none is, the rail itself takes focus so the hidden options
  // can still be scrolled into view and read.
  const segmentCount = props.recipe === "segmented" ? props.options.length : 0;
  useEffect(() => {
    const container = rail.current;
    if (!container) return;
    const measure = () => setRailOverflows(container.scrollWidth > container.clientWidth);
    measure();
    const observer = typeof ResizeObserver === "undefined" ? undefined : new ResizeObserver(measure);
    observer?.observe(container);
    return () => observer?.disconnect();
  }, [props.recipe, segmentCount]);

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

  if (props.recipe === "segmented") {
    for (const option of props.options) {
      if (option.enabled === false && !option.disabledReason) throw new TypeError("Disabled CatchOption requires its reason");
    }
    const noneEnabled = props.onChanged == null || props.options.every((option) => option.enabled === false);
    return <div className={styles.segmented}>
      <div className={styles.rail} ref={rail} tabIndex={noneEnabled && railOverflows ? 0 : undefined}>
        {props.options.map((option, index) => <button key={index} type="button" className={styles.option}
          aria-pressed={Object.is(option.value, props.selected)} aria-label={option.semanticLabel}
          disabled={props.onChanged == null || option.enabled === false} title={option.enabled === false ? option.disabledReason : undefined}
          data-selected={Object.is(option.value, props.selected) || undefined} onClick={() => props.onChanged?.(option.value)}>
          {option.icon ? <span className={styles.icon} aria-hidden="true">{option.icon}</span> : null}
          <span className={styles.label}>{option.label}</span>
        </button>)}
      </div>
    </div>;
  }

  const mode = props.recipe === "described" ? "single" : props.mode;
  const selected = new Set([...props.selected].filter((value) => props.values.includes(value)));
  if (mode === "single" && selected.size > 1) throw new RangeError("Single choice accepts at most one selected value");
  function pick(value: T) {
    if (props.recipe === "segmented" || props.onChanged === null) return;
    const next = new Set(selected);
    if (mode === "multiple") {
      if (next.has(value)) { if (next.size === 1) return; next.delete(value); }
      else next.add(value);
    } else { next.clear(); next.add(value); }
    props.onChanged(next);
  }
  const label = props.recipe === "form" ? props.label : null;
  const group = <div className={props.recipe === "described" ? styles.described : styles.choices}
    role={mode === "single" ? "radiogroup" : "group"} aria-labelledby={label ? `${id}-label` : undefined} onKeyDown={navigate}>
    {props.values.map((value, index) => props.recipe === "described"
      ? <CatchChoiceTile key={index} title={props.itemLabelBuilder(value)} subtitle={props.itemSubtitleBuilder(value)}
          selected={selected.has(value)} onTap={props.onChanged === null ? null : () => pick(value)} />
      : <CatchChip key={index} recipe="choice" label={props.itemLabelBuilder(value)} mode={mode}
          selected={selected.has(value)} onPressed={props.onChanged === null ? null : () => pick(value)} />)}
  </div>;
  return <div className={styles.field}>
    {/* D21: normalize the native ink3 caption to the adjacent readable ink2 role. */}
    {label ? <CatchText id={`${id}-label`} variant="label-action" tone="secondary">{label}</CatchText> : null}
    {group}
  </div>;
}
