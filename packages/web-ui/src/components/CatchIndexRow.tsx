"use client";

import type {ReactNode} from "react";
import type {CatchIconName} from "../icons/catchIconRoles";
import {CatchBadge, type CatchBadgeTone} from "./CatchBadge";
import {CatchButton} from "./CatchButton";
import type {CatchFormat, CatchTextVariant} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {CatchRowEndContext} from "./catchRowEndContext";
import {CatchIcon} from "./CatchIcon";
import {CatchMarker, type CatchMarkerProps} from "./CatchMarker";
import {CatchMeter} from "./CatchMeter";
import {CatchText} from "./CatchText";
import styles from "./CatchIndexRow.module.css";

/** compact 10, regular 12, roomy 14 vertical padding: the system ListRow's rhythm. */
export const catchIndexRowDensities = ["compact", "regular", "roomy"] as const;
export type CatchIndexRowDensity = (typeof catchIndexRowDensities)[number];

export const catchIndexRowStatusTones = ["secondary", "success", "warning", "danger", "info"] as const;
export type CatchIndexRowStatusTone = (typeof catchIndexRowStatusTones)[number];

/** The tint behind a leading icon: a format color or a status. */
export type CatchIndexRowIconTone = CatchFormat | "neutral" | "success" | "warning" | "danger" | "info";

/** A small action button on the right of the row. */
export interface CatchIndexRowAction {
  label: string;
  /** Null while it can't be done. */
  onPressed?: (() => void) | null;
  /** Web only: the button is a link, such as to where a fact was found; `newTab` keeps this page open. */
  href?: string;
  newTab?: boolean;
  /** The full words for a screen reader, where the label leaves out whom or what it is about. */
  semanticLabel?: string;
  /** It is being done: a spinner takes the label's place, and a tap does nothing. */
  busy?: boolean;
  variant?: "secondary" | "primary";
}

export interface CatchIndexRowProps {
  title: string;
  /** Web only: the row links here. A link row can still report `onTap`. */
  href?: string;
  /** A row with `onTap` and no `href` is a button; with neither it is passive. */
  onTap?: (() => void) | null;
  /** A second line under the title, in the secondary ink. */
  subtitle?: string;
  /** Longer text that wraps under the title (a step, a review, a message). */
  body?: ReactNode;
  /** A third line in the secondary ink. */
  meta?: ReactNode;
  /** Content under the copy, such as badges and a price. Phrasing content only. */
  footer?: ReactNode;
  leading?: ReactNode;
  /** Leading shortcuts, in this order of precedence after `leading`. A date tile: Thu over 7, in the format colour. */
  date?: {day: string; date: string | number; format?: CatchFormat};
  icon?: CatchIconName;
  iconTone?: CatchIndexRowIconTone;
  marker?: CatchMarkerProps;
  rank?: number;
  /** A time before the leading element ("6:30 PM"). */
  time?: string;
  /** Trailing content. Inside a link or button row it must not be interactive. */
  trailing?: ReactNode;
  /** A value on the right ("Meher", "₹7,400", "42"). */
  value?: ReactNode;
  /** Web only: a small mark right after the title, before the badge, such as a review's stars. */
  titleMark?: ReactNode;
  /** A short fixed state after the title ("Women-led"), as Flutter's badge. */
  badge?: {label: string; tone?: CatchBadgeTone};
  /** Status text at the end of the title line ("Tonight", "Full"). */
  status?: ReactNode;
  statusTone?: CatchIndexRowStatusTone;
  /** A meter under the copy. */
  progress?: {value: number; max?: number; label: string};
  /**
   * A small button on the right, on a passive row or a link row. On a link
   * row the title is the link and covers the row, and the button sits over it.
   */
  action?: CatchIndexRowAction;
  /** A chevron on the right; on by default for a system-density link row with nothing else trailing. */
  chevron?: boolean;
  /**
   * Draws the system ListRow: the density's padding, no line of its own (the
   * Section around it draws lines) and system type. Without it the row keeps
   * the website's 66px browse row.
   */
  density?: CatchIndexRowDensity;
  /** Lets the title and subtitle wrap instead of ending in "…". */
  wrap?: boolean;
  selected?: boolean;
  /** The full words for a screen reader, where the title leaves something out. */
  semanticLabel?: string;
  /** Flutter's titleStyle, as a CatchText role; the browse row only. */
  titleVariant?: CatchTextVariant;
  titleMaxLines?: number;
}

const formatTones = new Set<string>(["run", "dinner", "games", "courts", "nightsOut"]);

/**
 * catch.index_row: one row for every list. Flutter's CatchIndexRow browse row
 * by default; with a density, the system ListRow, whose leading slot takes an
 * icon, a marker, a rank or a time, whose copy takes a body, a meta line and a
 * meter, and whose trailing slot takes a value, a status, an action and a
 * chevron.
 */
export function CatchIndexRow({
  title,
  href,
  onTap,
  subtitle,
  body: text,
  meta,
  footer,
  leading,
  date,
  icon,
  iconTone = "neutral",
  marker,
  rank,
  time,
  trailing,
  value,
  titleMark,
  badge,
  status,
  statusTone = "secondary",
  progress,
  action,
  chevron,
  density,
  wrap,
  selected = false,
  semanticLabel,
  titleVariant,
  titleMaxLines = 1,
}: CatchIndexRowProps) {
  const {ground} = useCatch();
  const system = density !== undefined;
  const subtitleText = subtitle?.trim();
  const stacked = Boolean(subtitleText) || footer != null || text != null || meta != null || progress != null;
  const main = leading ?? (date ? (
    <span aria-hidden="true" className={styles.date} data-format={date.format}>
      <CatchText variant="label-badge">{date.day}</CatchText>
      <CatchText numeric variant="display-sm">{date.date}</CatchText>
    </span>
  ) : icon ? (
    <span className={styles.icon} data-format={formatTones.has(iconTone) ? iconTone : undefined} data-tone={iconTone}><CatchIcon name={icon} size={20} /></span>
  ) : marker ? <CatchMarker {...marker} /> : rank != null ? <CatchText className={styles.rank} numeric variant="display-sm">{rank}</CatchText> : null);
  const timeText = time ? <CatchText className={styles.time} numeric tone="secondary" variant="body-meta">{time}</CatchText> : null;
  const leadKind = time ? "time" : leading != null ? "custom" : date ? "date" : icon ? "icon" : marker ? "marker" : rank != null ? "rank" : undefined;
  const interactive = href !== undefined || onTap != null;
  const linkedAction = href !== undefined && action != null;
  const showAction = action != null && (!interactive || linkedAction);
  const showChevron = chevron ?? (system && href !== undefined && trailing == null && action == null && !date);
  // Every row title reads at the system row size, as Flutter's does; a
  // caller's titleVariant still wins.
  const titleText = linkedAction
    ? <a className={styles.link} href={href} onClick={onTap ?? undefined}>{title}</a>
    : title;
  const titleNode = system || titleVariant === undefined
    ? <span className={styles.title}>{titleText}</span>
    : <CatchText tone="primary" maxLines={titleMaxLines} variant={titleVariant}>{titleText}</CatchText>;
  const content = (
    <>
      {timeText || main != null ? (
        <span className={styles.leading}>{timeText}{main}</span>
      ) : null}
      <span className={styles.copy}>
        {status != null || badge || titleMark != null ? (
          <span className={styles.line}>
            {titleNode}
            {titleMark}
            {badge ? <CatchBadge label={badge.label} tone={badge.tone} /> : null}
            {status != null ? <span className={styles.status} data-tone={statusTone}>{status}</span> : null}
          </span>
        ) : titleNode}
        {subtitleText ? (system
          ? <span className={styles.subtitle}>{subtitleText}</span>
          : <CatchText tone="secondary" maxLines={2} variant="body-small">{subtitleText}</CatchText>) : null}
        {text != null ? <span className={styles.text}>{text}</span> : null}
        {meta != null ? <span className={styles.meta}>{meta}</span> : null}
        {progress ? <CatchMeter label={progress.label} max={progress.max ?? 100} thickness={6} value={progress.value} /> : null}
        {footer != null ? <span className={styles.footer}>{footer}</span> : null}
      </span>
      {value != null || trailing != null || showAction || showChevron ? (
        <CatchRowEndContext.Provider value>
          <span className={styles.trailing}>
            {value != null ? <span className={styles.value}>{value}</span> : null}
            {trailing}
            {action && showAction ? <CatchButton href={action.href} label={action.label} newTab={action.newTab}
              onPressed={action.onPressed ?? (action.href ? undefined : null)}
              semanticsLabel={action.semanticLabel} status={action.busy ? "loading" : "idle"} variant={action.variant ?? "secondary"} /> : null}
            {showChevron ? <span className={styles.chevron}><CatchIcon name="disclosure" size={16} /></span> : null}
          </span>
        </CatchRowEndContext.Provider>
      ) : null}
    </>
  );
  const shared = {
    "aria-current": selected ? ("true" as const) : undefined,
    className: styles.row,
    "data-catch-row-lead": leadKind,
    "data-density": density,
    "data-has-text": text != null ? "" : undefined,
    "data-on": system ? ground : undefined,
    "data-stacked": stacked || undefined,
    "data-wrap": wrap ? "" : undefined,
  };
  if (linkedAction) {
    return <div {...shared} data-linked="">{content}</div>;
  }
  if (href !== undefined) {
    return <a {...shared} aria-label={semanticLabel} href={href} onClick={onTap ?? undefined}>{content}</a>;
  }
  if (onTap != null) {
    return <button {...shared} aria-label={semanticLabel} onClick={onTap} type="button">{content}</button>;
  }
  return <div {...shared}>{content}</div>;
}
