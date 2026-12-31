"use client";

import type {ReactNode} from "react";
import {catchSizeClasses} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import styles from "./catchSizeSwitch.module.css";

/**
 * Draws one of two versions of a part, by the nearest root's size class:
 * `below` under the `from` size class, `above` from it up. Before the root
 * has measured itself (the server's HTML) both are drawn and the stylesheet
 * shows the one for the page's width, so the page does not jump when its code
 * runs. For parts inside this library; screens use the props that build on it.
 * @internal
 */
export function useCatchSizeSwitch() {
  const {sizeClass, sizeMeasured} = useCatch();
  return (from: "medium" | "expanded", below: ReactNode, above: ReactNode): ReactNode => {
    if (sizeMeasured) return catchSizeClasses.indexOf(sizeClass) < catchSizeClasses.indexOf(from) ? below : above;
    return (
      <>
        {below === null ? null : <span className={styles.below} data-from={from}>{below}</span>}
        <span className={styles.above} data-from={from}>{above}</span>
      </>
    );
  };
}
