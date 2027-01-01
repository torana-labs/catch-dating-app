"use client";

import {type ReactNode, useEffect, useRef, useState} from "react";
import {CatchButton} from "./CatchButton";
import {CatchDock} from "./CatchDock";
import {CatchSheet} from "./CatchSheet";
import styles from "./CatchStickyAside.module.css";

// Read by the stylesheet's page clearance on the root element.
const dockClearanceProperty = "--catch-sticky-aside-dock-clearance";

export interface CatchStickyAsideProps {
  /** Names the aside, and the sheet it becomes on a phone. */
  label: string;
  children: ReactNode;
  /** The docked bar's summary on a phone, such as the price and spots left. */
  dock: ReactNode;
  /** The docked bar's button, which opens the sheet. */
  openLabel: string;
  /** The sheet's dismiss action. */
  closeLabel: string;
  /** The sheet's heading; the label names it without one. */
  sheetTitle?: string;
}

/**
 * Website v2 sticky aside (CAT-248), inside a CatchSurface band. From 840px its
 * content sticks beside the page as it scrolls. On a narrower page a docked bar holds a summary and an
 * open action, and the content opens in a bottom sheet. The content renders
 * once, in whichever place the page width calls for.
 */
export function CatchStickyAside({label, children, dock, openLabel, closeLabel, sheetTitle}: CatchStickyAsideProps) {
  const probe = useRef<HTMLSpanElement>(null);
  const dockBar = useRef<HTMLDivElement>(null);
  const [compact, setCompact] = useState(false);
  const [open, setOpen] = useState(false);

  useEffect(() => {
    // The probe takes a width only under the catch-page container query, so
    // the aside switches exactly where the other layouts stack.
    const element = probe.current;
    if (!element) return undefined;
    const measure = () => setCompact(element.getBoundingClientRect().width > 0);
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    if (!compact) setOpen(false);
  }, [compact]);

  useEffect(() => {
    // The page clears the docked bar's real height, which a two-line summary
    // raises above the stylesheet's estimate.
    const element = dockBar.current;
    if (!element) return undefined;
    const root = document.documentElement;
    const measure = () => root.style.setProperty(dockClearanceProperty, `${element.offsetHeight}px`);
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    return () => {
      observer.disconnect();
      root.style.removeProperty(dockClearanceProperty);
    };
  }, [compact]);

  return (
    <div className={styles.anchor} data-compact={compact || undefined}>
      <span aria-hidden="true" className={styles.probe} ref={probe} />
      {compact ? (
        <>
          <div className={styles.dock} data-catch-sticky-dock="" ref={dockBar}>
            <CatchDock>
              <div className={styles.bar}>
                <div className={styles.summary}>{dock}</div>
                <CatchButton label={openLabel} onPressed={() => setOpen(true)} size="md" />
              </div>
            </CatchDock>
          </div>
          <CatchSheet
            footer={<CatchButton label={closeLabel} onPressed={() => setOpen(false)} recipe="sheet" role="dismiss" />}
            onClose={() => setOpen(false)}
            open={open}
            title={sheetTitle ?? label}
          >
            {children}
          </CatchSheet>
        </>
      ) : (
        <aside aria-label={label} className={styles.aside}>{children}</aside>
      )}
    </div>
  );
}
