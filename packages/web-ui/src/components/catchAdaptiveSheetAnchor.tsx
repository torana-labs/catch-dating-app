"use client";

import {type ReactNode, type RefObject, useCallback, useRef} from "react";
import styles from "./catchAdaptiveSheetAnchor.module.css";

/**
 * An anchor for a dropdown whose sheet is drawn somewhere else, such as a
 * header slot that phones hide while the sheet still opens from the menu.
 * `wrap` draws the trigger in an inline wrapper; pass `anchor` to the
 * CatchAdaptiveSheet. It is a file of its own, so a page can draw the trigger
 * before it has loaded the sheet.
 */
export function useCatchAdaptiveSheetAnchor(): {anchor: RefObject<HTMLSpanElement | null>; wrap: (trigger: ReactNode) => ReactNode} {
  const anchor = useRef<HTMLSpanElement>(null);
  const wrap = useCallback((trigger: ReactNode) => <span className={styles.anchor} ref={anchor}>{trigger}</span>, []);
  return {anchor, wrap};
}
