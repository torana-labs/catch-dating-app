"use client";

import type {ReactNode} from "react";
import {useCatch} from "./catchRootContext";
import {CatchText} from "./CatchText";
import styles from "./CatchBadge.module.css";

/** Flutter `CatchBadgeTone`: what a badge means. */
export type CatchBadgeTone = "neutral" | "success" | "warning" | "danger" | "info" | "social";

export interface CatchBadgeProps {
  /** Three words at most, in sentence case. */
  label: string;
  tone?: CatchBadgeTone;
  /** A leading glyph; decorative, so the label carries the meaning. */
  icon?: ReactNode;
}

/**
 * catch.badge on the web: a few words of status on a pale pill, 22 tall
 * (docs/ui_rules.md R8). Say what the badge means with a tone; the badge picks
 * its own colors. A neutral badge takes its fill from what it sits on, so it
 * shows on a page, in a grey box and on a format color. Dates, times and
 * sentences are text beside the title, not a badge.
 */
export function CatchBadge({icon, label, tone = "neutral"}: CatchBadgeProps) {
  const {ground} = useCatch();
  return (
    <span className={styles.badge} data-on={ground} data-tone={tone}>
      {icon ? <span aria-hidden="true" className={styles.icon}>{icon}</span> : null}
      <CatchText className={styles.label} variant="label-kicker">{label}</CatchText>
    </span>
  );
}
