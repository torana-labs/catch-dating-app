import type {CSSProperties} from "react";
import type {CatchTextColor} from "./CatchLegacyText";
import {roleColor} from "./typographyRoleColor";
import styles from "./CatchKickerText.module.css";

export type CatchKickerTextVariant = "md" | "lg" | "fieldSection";
export interface CatchKickerTextProps {
  label: string;
  color?: CatchTextColor;
  variant?: CatchKickerTextVariant;
  maxLines?: number | null;
  textAlign?: "left" | "right" | "center" | "justify" | "start" | "end";
}
/** Uppercase editorial eyebrow; the caller retains the full label and alignment. */
export function CatchKickerText({label, color, variant = "md", maxLines = 1, textAlign}: CatchKickerTextProps) {
  if (maxLines !== null && (!Number.isInteger(maxLines) || maxLines < 1)) {
    throw new RangeError("CatchKickerText maxLines must be a positive integer or null");
  }
  return <span className={`${styles.atom} ${styles.kicker}`} data-variant={variant}
    data-clamped={maxLines === null ? undefined : ""}
    style={{color: color === undefined ? undefined : roleColor(color), textAlign,
      ...(maxLines === null ? {} : {"--catch-kicker-lines": maxLines})} as CSSProperties}>
    {label.toUpperCase()}
  </span>;
}
