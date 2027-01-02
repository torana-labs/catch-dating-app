import {Children, type ReactNode} from "react";
import {CatchIcon} from "./CatchIcon";
import type {CatchIconName} from "../icons/catchIconRoles";
import {CatchIconTile} from "./CatchIconTile";
import {CatchText} from "./CatchText";
import styles from "./CatchEmptyState.module.css";

export type CatchEmptyStateVariant = "stacked" | "inline";
export type CatchEmptyStateAnnouncement = "off" | "polite" | "assertive";
/** done: a queue the person has cleared. */
export type CatchEmptyStateKind = "empty" | "done";

export interface CatchEmptyStateProps {
  /** A page's own empty state names what it is empty of; a section's has none. */
  icon?: CatchIconName;
  title?: string;
  message?: string;
  /** Web only: the state is all the page says, so its title is the page's h1. */
  isPageTitle?: boolean;
  /** Buttons for the empty state; two or more wrap 12px apart. */
  actions?: ReactNode;
  surface?: boolean;
  variant?: CatchEmptyStateVariant;
  /** Web only: announce the state as a status, such as after a search empties a list. */
  announce?: CatchEmptyStateAnnouncement;
  /** done: a queue the person has cleared ("All caught up"), with a success mark. */
  kind?: CatchEmptyStateKind;
}

// Lucide "circle-check" (ISC).
const doneGlyph = (
  <svg aria-hidden="true" fill="none" focusable="false" height="24" stroke="currentColor" strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" viewBox="0 0 24 24" width="24">
    <circle cx="12" cy="12" r="10" />
    <path d="m9 12 2 2 4-4" />
  </svg>
);

/**
 * Flutter's CatchEmptyState: successful-empty content, stacked and centered
 * as CatchErrorState is, or inline, with optional actions. Its icon stands above
 * the stacked title, or in the inline title line.
 */
export function CatchEmptyState({
  icon: iconName,
  title,
  message,
  actions,
  surface = false,
  variant = "stacked",
  announce = "off",
  kind = "empty",
  isPageTitle = false,
}: CatchEmptyStateProps) {
  const icon = kind === "done" ? doneGlyph : iconName ? <CatchIcon name={iconName} size={24} /> : null;
  const actionList = Children.toArray(actions);
  const stacked = variant === "stacked";
  return (
    <div
      aria-live={announce === "off" ? undefined : announce}
      className={styles.empty}
      data-kind={kind}
      data-surface={surface || undefined}
      data-variant={variant}
      role={announce === "off" ? undefined : "status"}
    >
      {stacked && icon ? <CatchIconTile icon={icon} recipe="empty" variant="bubble" /> : null}
      {title ? (
        <span className={styles.title}>
          {!stacked && icon ? <span aria-hidden="true" className={styles.inlineIcon}>{icon}</span> : null}
          <CatchText align={stacked ? "center" : undefined} as={isPageTitle ? "h1" : "span"} tone="primary" variant={stacked ? "title-bar" : "title-row"}>{title}</CatchText>
        </span>
      ) : null}
      {message ? (
        <CatchText as="p" tone="secondary" align={stacked ? "center" : undefined} maxLines={stacked ? 8 : undefined} variant={stacked ? "body" : "body-small"}>{message}</CatchText>
      ) : null}
      {actionList.length > 0 ? <div className={styles.actions}>{actionList}</div> : null}
    </div>
  );
}
