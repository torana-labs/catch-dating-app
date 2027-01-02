"use client";

import type {HTMLAttributes} from "react";
import {useCatch} from "./catchRootContext";
import {CatchText} from "./CatchText";
import styles from "./CatchMeter.module.css";

/** progress: a bar. segments: equal steps. */
export const catchMeterKinds = ["progress", "segments"] as const;
export type CatchMeterKind = (typeof catchMeterKinds)[number];

export const catchMeterThicknesses = [4, 6, 8] as const;
export type CatchMeterThickness = (typeof catchMeterThicknesses)[number];

export const catchMeterFills = ["ink", "format", "success", "warning", "danger"] as const;
export type CatchMeterFill = (typeof catchMeterFills)[number];

export interface CatchMeterProps extends HTMLAttributes<HTMLDivElement> {
  /** 0 to max. */
  value: number;
  /** Defaults to 100; for segments, the number of steps. */
  max?: number;
  kind?: CatchMeterKind;
  thickness?: CatchMeterThickness;
  /** `format` takes the surrounding format, then run. */
  fill?: CatchMeterFill;
  /** Read aloud, and shown above the bar with showLabel. */
  label: string;
  showLabel?: boolean;
}

/**
 * catch.meter: progress and steps on a rounded track. The track takes
 * its color from what the meter sits on; the fill eases when the value
 * changes.
 */
export function CatchMeter({value, max = 100, kind = "progress", thickness = 6, fill = "ink", label, showLabel, className, ...rest}: CatchMeterProps) {
  const {format, ground} = useCatch();
  const fraction = max > 0 ? Math.max(0, Math.min(1, value / max)) : 0;
  return (
    <div
      className={className ? `${styles.meter} ${className}` : styles.meter}
      data-fill={fill}
      data-format={fill === "format" ? format ?? "run" : undefined}
      data-kind={kind}
      data-on={ground}
      data-thickness={thickness}
      {...rest}
    >
      {showLabel ? <CatchText tone="secondary" variant="label-kicker">{label}</CatchText> : null}
      {kind === "segments" ? (
        <span aria-label={label} aria-valuemax={max} aria-valuemin={0} aria-valuenow={value} className={styles.segments} role="progressbar">
          {Array.from({length: Math.max(0, Math.round(max))}, (_, index) => (
            <span className={styles.segment} data-done={index < value ? "" : undefined} key={index} />
          ))}
        </span>
      ) : (
        <span aria-label={label} aria-valuemax={max} aria-valuemin={0} aria-valuenow={value} className={styles.track} role="progressbar">
          <span className={styles.bar} style={{width: `${fraction * 100}%`}} />
        </span>
      )}
    </div>
  );
}
