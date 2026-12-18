import type {CSSProperties, ReactNode} from "react";
import styles from "./CatchWordmark.module.css";
import {catchWordmarkOutline as outline} from "./catchWordmarkOutline";

/** bar: the site top bar; band: the footer card's giant coral wordmark. */
export type CatchWordmarkSize = "bar" | "band";

export interface CatchWordmarkProps {
  /** The brand name as screen readers say it. */
  children: ReactNode;
  /** A product line after the brand, such as "for hosts" or "for weddings". */
  subBrand?: ReactNode;
  size?: CatchWordmarkSize;
  /** Makes the wordmark a link, such as to the homepage. */
  href?: string;
  /** The accessible name when it differs from the visible words. */
  label?: string;
}

const em = (units: number) => `${units / 1000}em`;

// The ink box in font units, so the mark sits on the text baseline at the
// size of the surrounding type.
const inkHeight = outline.bottom - outline.top;
const markBox = {
  "--catch-wordmark-ink-width": em(outline.width),
  "--catch-wordmark-ink-height": em(inkHeight),
  "--catch-wordmark-ink-drop": em(-outline.bottom),
  "--catch-wordmark-text-gap": em(outline.textGap),
} as CSSProperties;

/**
 * catch.wordmark: the brand drawn from the outline that
 * tool/branding/build_wordmark.py builds from Archivo (lowercase, widths
 * stepping from 78 to 125%, the plus-t), the outline the Flutter
 * CatchWordmark and the app icons draw, so no surface can drift. The words,
 * product line included, stay in the page for screen readers and search. A sub-brand follows in
 * lowercase coral on the bar, and steps under the footer's giant wordmark.
 */
export function CatchWordmark({children, href, label, size = "bar", subBrand}: CatchWordmarkProps) {
  const words = (
    <>
      <span className={styles.name}>{children}{subBrand ? <>{" "}{subBrand}</> : null}</span>
      <svg
        aria-hidden="true"
        className={styles.mark}
        focusable="false"
        viewBox={`0 ${outline.top} ${outline.width} ${inkHeight}`}
      >
        <path d={outline.path} fill="currentColor" />
      </svg>
      {subBrand ? <span aria-hidden="true" className={styles.sub}>{subBrand}</span> : null}
    </>
  );
  return href === undefined
    ? <span aria-label={label} className={styles.wordmark} data-size={size} style={markBox}>{words}</span>
    : <a aria-label={label} className={styles.wordmark} data-size={size} href={href} style={markBox}>{words}</a>;
}
