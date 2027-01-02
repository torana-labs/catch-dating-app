"use client";

import type {ReactNode} from "react";
import type {CatchFormat} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {CatchText} from "./CatchText";
import styles from "./CatchChip.module.css";

export type CatchChipMode = "single" | "multiple";
/** filter and choice toggle; tag is passive. */
export const catchChipKinds = ["filter", "choice", "tag"] as const;
export type CatchChipKind = (typeof catchChipKinds)[number];

/** The system Chip: no recipe, a kind. */
export interface CatchChipSystemProps {
  recipe?: undefined;
  label: ReactNode;
  kind?: CatchChipKind;
  selected?: boolean;
  /** A colored dot before the label: an event format. */
  dot?: CatchFormat;
  count?: number;
  /** When selected, fill with the dot's format color instead of ink. */
  colourWhenSelected?: boolean;
  /** Null disables the chip. */
  onPressed?: (() => void) | null;
  disabled?: boolean;
}

export type CatchChipProps =
  | CatchChipSystemProps
  | {recipe: "tag"; label: string}
  | {recipe: "selectable"; label: string; selected: boolean; onChanged: (selected: boolean) => void}
  | {recipe: "choice"; label: string; selected: boolean; mode: CatchChipMode; onPressed: (() => void) | null};

/**
 * catch.chip. Without a recipe, the system Chip: small round labels you tap
 * (filters, choices) that turn white on a tile and fill with ink, or with the
 * dot's format color, when chosen. With a recipe, Flutter's selectable
 * constructor, and the website's own choice and tag, which the apps don't have:
 * there, one of several is a segmented control, a choice row or a field, and
 * words that only say something are text or a badge.
 */
export function CatchChip(props: CatchChipProps) {
  if (props.recipe === undefined) return <SystemChip {...props} />;
  return RecipeChip(props);
}

function SystemChip({label, kind = "filter", selected, dot, count, colourWhenSelected, onPressed, disabled}: CatchChipSystemProps) {
  const {ground} = useCatch();
  const shared = {
    className: styles.system,
    "data-format": selected && colourWhenSelected && dot ? dot : undefined,
    "data-kind": kind,
    "data-on": ground,
    "data-selected": selected ? "" : undefined,
  };
  const body = (
    <>
      {dot ? <span aria-hidden="true" className={styles.dot} data-dot={dot}>
        {shared["data-format"] ? <svg focusable="false" viewBox="0 0 24 24"><path d="M20 6 9 17l-5-5" /></svg> : null}
      </span> : null}
      <span>{label}</span>
      {count != null ? <span className={styles.count}>{count}</span> : null}
    </>
  );
  if (kind === "tag") return <span {...shared}>{body}</span>;
  return (
    <button
      {...shared}
      aria-checked={kind === "choice" ? Boolean(selected) : undefined}
      aria-pressed={kind === "filter" ? Boolean(selected) : undefined}
      data-toggle=""
      disabled={disabled || onPressed === null}
      onClick={() => onPressed?.()}
      role={kind === "choice" ? "radio" : undefined}
      type="button"
    >
      {body}
    </button>
  );
}

function RecipeChip(props: Exclude<CatchChipProps, CatchChipSystemProps>) {
  const {label} = props;
  const contents = <span className={styles.surface}><CatchText variant="label-action">{label}</CatchText></span>;
  if (props.recipe === "tag") return <span className={styles.chip} data-recipe="tag"><span>{contents}</span></span>;
  const {selected} = props;
  const checkedChoice = props.recipe === "choice";
  const enabled = props.recipe === "selectable" || props.onPressed != null;
  const action = props.recipe === "selectable" ? () => props.onChanged(!selected) : props.onPressed ?? undefined;
  return (
    <button className={`${styles.chip} ${styles.control}`} type="button" disabled={!enabled} onClick={action}
      data-recipe={props.recipe} data-selected={selected || undefined} data-disabled={!enabled || undefined}
      aria-label={label}
      aria-pressed={checkedChoice ? undefined : selected}
      role={checkedChoice ? props.mode === "single" ? "radio" : "checkbox" : undefined}
      aria-checked={checkedChoice ? selected : undefined}>
      {contents}
    </button>
  );
}
