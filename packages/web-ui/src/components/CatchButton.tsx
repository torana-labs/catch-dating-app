"use client";

import {useContext, useId, type MouseEvent, type ReactNode} from "react";
import type {CatchIconName} from "../icons/catchIconRoles";
import {useCatch} from "./catchRootContext";
import {CatchRowEndContext} from "./catchRowEndContext";
import {CatchIcon} from "./CatchIcon";
import {newTabNote} from "./newTabNote";
import styles from "./CatchButton.module.css";

/**
 * Flutter `CatchButtonVariant` plus the system's ghost (outlined on colour or
 * photos, in the ink of what it sits on) and accent (the event color).
 */
export type CatchButtonVariant = "primary" | "secondary" | "ghost" | "quiet" | "accent" | "danger" | "light";
/**
 * The place decides the height (R7 in docs/ui_rules.md). lg, the default, is
 * 48px: on the page, in a block and in the dock. sm is 36px and never primary:
 * in a row of tools or under a row. At the end of a row and in a notice the
 * button is sm whatever its caller names.
 */
export type CatchButtonSize = "sm" | "lg";
export type CatchButtonStatus = "idle" | "loading";
/** The text recipe's label color. */
export type CatchButtonTone = "primary" | "neutral" | "danger";
/** The sheet recipe's purpose: commit is primary, the rest secondary. */
export type CatchButtonEmphasis = "dismiss" | "alternative" | "commit";

interface CatchButtonWeb {
  /** Web only: renders a link with the button's look. */
  href?: string;
  /** Web only: opens the link in a new tab, without an opener. */
  newTab?: boolean;
  /** Web only: the native button type; defaults to button. */
  type?: "button" | "submit" | "reset";
}

interface CatchButtonAction extends CatchButtonWeb {
  label: string;
  /** Null disables the button, as in Flutter. A link button may leave it out. */
  onPressed?: (() => void) | null;
}

/** Flutter's default `CatchButton`: the D20 call to action. */
export interface CatchButtonDefaultProps extends CatchButtonAction {
  fullWidth?: boolean;
  /** False draws a non-interactive button-shaped label. */
  isInteractive?: boolean;
  leading?: ReactNode;
  recipe?: "default";
  semanticsLabel?: string;
  size?: CatchButtonSize;
  status?: CatchButtonStatus;
  variant?: CatchButtonVariant;
  /** The system's names: an icon role before or after the label, 16px on sm and 18px otherwise. */
  leadingIcon?: CatchIconName;
  trailingIcon?: CatchIconName;
  /** The system's name for fullWidth: stretch to the container. */
  fill?: boolean;
}

/** `CatchButton.sheet`: a full-width sheet action whose purpose sets its hierarchy. */
export interface CatchButtonSheetProps extends CatchButtonAction {
  recipe: "sheet";
  role: CatchButtonEmphasis;
  status?: CatchButtonStatus;
}

/** `CatchButton.text`: an inline or dialog text action. */
export interface CatchButtonTextProps extends CatchButtonAction {
  recipe: "text";
  tone?: CatchButtonTone;
}

export type CatchButtonProps =
  | CatchButtonDefaultProps
  | CatchButtonSheetProps
  | CatchButtonTextProps;

/**
 * Flutter's `CatchButton`: a pill (D26), primary, secondary,
 * quiet, danger and light fills, three sizes, a label-color overlay on
 * hover and press, a 2px ring outside the button on keyboard focus, 40%
 * opacity when disabled and three dots, with busy semantics, while loading.
 */
export function CatchButton(props: CatchButtonProps) {
  const recipe = props.recipe ?? "default";
  const loading = (props.recipe === undefined || props.recipe === "default" || props.recipe === "sheet") &&
    props.status === "loading";
  const interactive = props.recipe === undefined || props.recipe === "default" ? props.isInteractive !== false : true;
  const {ground} = useCatch();
  const rowEnd = useContext(CatchRowEndContext) && recipe === "default";
  const newTabNoteId = useId();
  const action = props.onPressed ?? undefined;
  // A link button needs no handler; null still disables it.
  const enabled = interactive && !loading && (action !== undefined || (props.onPressed === undefined && props.href !== undefined));

  let variant: CatchButtonVariant = "primary";
  let size: CatchButtonSize = "lg";
  let fullWidth = false;
  let leading: ReactNode;
  let trailing: ReactNode;
  let ariaLabel: string | undefined;
  switch (props.recipe) {
    case undefined:
    case "default":
      variant = props.variant ?? "primary";
      size = rowEnd ? "sm" : props.size ?? "lg";
      fullWidth = props.fullWidth ?? props.fill ?? false;
      leading = props.leading ?? (props.leadingIcon ? <CatchIcon name={props.leadingIcon} size={size === "sm" ? 16 : 18} /> : undefined);
      trailing = props.trailingIcon ? <CatchIcon name={props.trailingIcon} size={size === "sm" ? 16 : 18} /> : undefined;
      ariaLabel = props.semanticsLabel;
      break;
    case "sheet":
      variant = props.role === "commit" ? "primary" : "secondary";
      fullWidth = true;
      break;
    case "text":
      break;
  }

  // A quiet button is words without a box: they start where the content starts.
  const bare = recipe === "default" && variant === "quiet" && !fullWidth && !rowEnd;

  const content = (
    <>
      <span className={styles.content}>
        {leading ? <span aria-hidden="true" className={styles.glyph}>{leading}</span> : null}
        <span className={styles.label}>{props.label}</span>
        {trailing ? <span aria-hidden="true" className={styles.glyph}>{trailing}</span> : null}
      </span>
      {loading ? (
        <span aria-hidden="true" className={styles.dots}><span /><span /><span /></span>
      ) : null}
    </>
  );

  const shared = {
    "aria-busy": loading || undefined,
    // The dots hide the label, so a loading button keeps its name explicitly.
    "aria-label": ariaLabel ?? (loading ? props.label : undefined),
    className: styles.button,
    "data-bare": bare || undefined,
    "data-full-width": fullWidth || undefined,
    "data-loading": loading || undefined,
    "data-on": ground,
    "data-recipe": recipe,
    "data-size": size,
    "data-tone": props.recipe === "text" ? props.tone ?? "primary" : undefined,
    "data-variant": variant,
  };

  if (!interactive) return <span {...shared} data-static="">{content}</span>;

  const onClick = (event: MouseEvent) => {
    if (!enabled) {
      event.preventDefault();
      return;
    }
    action?.();
  };

  if (props.href !== undefined) {
    return (
      <a
        {...shared}
        aria-describedby={props.newTab ? newTabNoteId : undefined}
        aria-disabled={!enabled || undefined}
        href={enabled ? props.href : undefined}
        onClick={onClick}
        rel={props.newTab ? "noopener noreferrer" : undefined}
        target={props.newTab ? "_blank" : undefined}
      >
        {content}
        {props.newTab ? <span hidden id={newTabNoteId}>{newTabNote}</span> : null}
      </a>
    );
  }
  return (
    <button
      {...shared}
      aria-disabled={loading || undefined}
      disabled={!enabled && !loading}
      onClick={onClick}
      type={props.type ?? "button"}
    >
      {content}
    </button>
  );
}
