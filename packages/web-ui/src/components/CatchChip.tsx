"use client";

import type {CSSProperties, ReactNode} from "react";
import type {CatchIconName} from "../icons/catchIconRoles";
import type {CatchFormat} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {CatchIcon} from "./CatchIcon";
import {CatchText} from "./CatchText";
import styles from "./CatchChip.module.css";

const activities = ["social-run", "running", "walking", "pickleball", "padel", "tennis",
  "badminton", "cycling", "spin-class", "yoga", "strength-training", "dinner", "pub-quiz",
  "bar-crawl", "singles-mixer", "open-activity"] as const;
/** An activity named by its token; raw deep and soft colors are native-only. */
export type CatchChipAccent = typeof activities[number];
export type CatchChipMode = "single" | "multiple";
interface LabelProps {label: string; leading?: ReactNode; semanticsLabel?: string}
/** filter and choice toggle; input can be removed; link goes somewhere; tag is passive. */
export const catchChipKinds = ["filter", "choice", "input", "link", "tag"] as const;
export type CatchChipKind = (typeof catchChipKinds)[number];

/** md 38, sm 32. */
export type CatchChipSize = "md" | "sm";

/** The system Chip: no recipe, a kind. */
export interface CatchChipSystemProps {
  recipe?: undefined;
  label: ReactNode;
  kind?: CatchChipKind;
  selected?: boolean;
  size?: CatchChipSize;
  /** A colored dot before the label: an event format. */
  dot?: CatchFormat;
  leadingIcon?: CatchIconName;
  /** A leading avatar or other element. */
  leading?: ReactNode;
  count?: number;
  /** When selected, fill with the dot's format color instead of ink. */
  colourWhenSelected?: boolean;
  /** Null disables the chip. */
  onPressed?: (() => void) | null;
  /** input: the remove control. */
  onRemove?: () => void;
  removeLabel?: string;
  href?: string;
  disabled?: boolean;
}

export type CatchChipProps =
  | CatchChipSystemProps
  | (LabelProps & {recipe: "tag"})
  | (LabelProps & {recipe: "selectable"; selected: boolean; onChanged: (selected: boolean) => void;
      enabled?: boolean; accent?: CatchChipAccent})
  | (Omit<LabelProps, "leading"> & {recipe: "choice"; selected: boolean; mode: CatchChipMode;
      onPressed: (() => void) | null; accent?: CatchChipAccent})
  | (LabelProps & {recipe: "removable"; onRemove: () => void; enabled?: boolean});

const check = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24"><path d="m5 12 4 4L19 6" /></svg>;
const close = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24"><path d="m6 6 12 12m0-12L6 18" /></svg>;
// CAT-242 chip-contrast-deep-fill: every current deep pigment passes white
// label contrast in both themes; chipParity.test.ts enforces all 16 families.

function pigments(accent: CatchChipAccent | undefined): CSSProperties | undefined {
  if (accent === undefined) return undefined;
  if (!(activities as readonly string[]).includes(accent)) throw new TypeError("CatchChip accent must name an activity token");
  const token = `--catch-activity-${accent}`;
  return {
    "--catch-chip-activity-deep": `var(${token}-deep)`,
    "--catch-chip-activity-ink": "#FFFFFF",
  } as CSSProperties;
}

/**
 * catch.chip. Without a recipe, the system Chip: small round labels you tap
 * (filters, choices, removable inputs, links) that turn white on a tile and
 * fill with ink, or with the dot's format color, when chosen. With a recipe,
 * Flutter's selectable, choice and removable constructors, with selection and
 * domain callbacks owned by the caller, and the website's own tag, which the
 * apps don't have: there, words that only say something are text or a badge.
 */
export function CatchChip(props: CatchChipProps) {
  if (props.recipe === undefined) return <SystemChip {...props} />;
  return RecipeChip(props);
}

function SystemChip({label, kind = "filter", selected, size = "md", dot, leadingIcon, leading, count, colourWhenSelected, onPressed, onRemove, removeLabel = "Remove", href, disabled}: CatchChipSystemProps) {
  const {ground} = useCatch();
  const shared = {
    className: styles.system,
    "data-format": selected && colourWhenSelected && dot ? dot : undefined,
    "data-kind": kind,
    "data-on": ground,
    "data-selected": selected ? "" : undefined,
    "data-size": size,
  };
  const body = (
    <>
      {dot ? <span aria-hidden="true" className={styles.dot} data-dot={dot} /> : null}
      {leadingIcon ? <CatchIcon name={leadingIcon} size={16} /> : null}
      {leading}
      <span>{label}</span>
      {count != null ? <span className={styles.count}>{count}</span> : null}
    </>
  );
  if (kind === "tag") return <span {...shared}>{body}</span>;
  const inactive = disabled || onPressed === null;
  if (kind === "input" && onRemove) {
    // The remove control is a sibling of the label, never nested inside another control.
    return (
      <span {...shared} data-disabled={inactive ? "" : undefined}>
        {onPressed ? (
          <button className={styles.inputLabel} disabled={inactive} onClick={onPressed} type="button">{body}</button>
        ) : body}
        <button aria-label={removeLabel} className={styles.remove} disabled={inactive} onClick={onRemove} type="button">
          <CatchIcon name="close" size={16} />
        </button>
      </span>
    );
  }
  if (href) return <a {...shared} href={href}>{body}</a>;
  const toggles = kind === "filter" || kind === "choice";
  return (
    <button
      {...shared}
      aria-checked={kind === "choice" ? Boolean(selected) : undefined}
      aria-pressed={kind === "filter" ? Boolean(selected) : undefined}
      data-toggle={toggles ? "" : undefined}
      disabled={inactive}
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
  const selected = (props.recipe === "selectable" || props.recipe === "choice") && props.selected;
  const enabled = props.recipe === "choice" ? props.onPressed != null : "enabled" in props ? props.enabled !== false : true;
  const accent = "accent" in props ? props.accent : undefined;
  const control = props.recipe !== "tag";
  let action: (() => void) | undefined;
  switch (props.recipe) {
    case "selectable": action = () => props.onChanged(!props.selected); break;
    case "choice": action = props.onPressed ?? undefined; break;
    case "removable": action = props.onRemove; break;
    case "tag": break;
  }
  const checkedChoice = props.recipe === "choice";
  const leading = props.recipe === "choice"
    ? props.mode === "multiple" && selected ? check : undefined
    : "leading" in props ? props.leading : undefined;
  const attributes = {
    className: `${styles.chip}${control ? ` ${styles.control}` : ""}`,
    "data-recipe": props.recipe,
    "data-selected": selected || undefined,
    "data-disabled": control && !enabled || undefined,
    style: pigments(accent),
  };
  const contents = <span className={styles.surface}>
    {leading ? <span className={styles.icon} data-check={checkedChoice || undefined} aria-hidden="true">{leading}</span> : null}
    <CatchText variant="label-action">{label}</CatchText>
    {props.recipe === "removable" ? <span className={styles.icon} aria-hidden="true">{close}</span> : null}
  </span>;
  const semanticLabel = props.semanticsLabel ?? (props.recipe === "removable" ? `Delete: ${label}` : label);
  return control ? (
    <button {...attributes} type="button" disabled={!enabled} onClick={action}
      aria-label={semanticLabel}
      aria-pressed={props.recipe === "selectable" ? selected : undefined}
      role={checkedChoice ? props.mode === "single" ? "radio" : "checkbox" : undefined}
      aria-checked={checkedChoice ? selected : undefined}>
      {contents}
    </button>
  ) : <span {...attributes}>
    {props.semanticsLabel ? <span className={styles.semanticLabel}>{props.semanticsLabel}</span> : null}
    <span aria-hidden={props.semanticsLabel ? true : undefined}>{contents}</span>
  </span>;
}
