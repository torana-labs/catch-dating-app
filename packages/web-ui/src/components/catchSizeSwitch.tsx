"use client";

import type {ReactNode} from "react";
import {catchSizeClasses} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import styles from "./catchSizeSwitch.module.css";

/**
 * One of two versions of a part, by the nearest root's size class: `below`
 * under the `from` size class, `children` from it up. Before the root has
 * measured itself (the server's HTML) both are drawn and the stylesheet shows
 * the one for the window's width, so the page does not jump when its code
 * runs. For parts inside this library; screens use the props that build on it.
 * @internal
 */
export function CatchSizeSwitch({from, below = null, children}: {from: "medium" | "expanded"; below?: ReactNode; children?: ReactNode}) {
  const {sizeClass, sizeMeasured} = useCatch();
  if (sizeMeasured) return <>{catchSizeClasses.indexOf(sizeClass) < catchSizeClasses.indexOf(from) ? below : children}</>;
  return (
    <>
      {below === null ? null : <span className={styles.below} data-from={from}>{below}</span>}
      <span className={styles.above} data-from={from}>{children}</span>
    </>
  );
}
