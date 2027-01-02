"use client";

import {startTransition, useEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode} from "react";
import {
  catchSizeClassForWidth,
  type CatchFormat,
  type CatchRegister,
  type CatchSizeClass,
  type CatchThemeMode,
} from "./catchCoreVocabulary";
import {CatchContext, catchThemeAttribute, type CatchContextValue} from "./catchRootContext";
import styles from "./CatchRoot.module.css";

export interface CatchRootProps {
  /**
   * Day screens are white; night is for the door, the live console and staff
   * screens. `auto` (the default) follows the person's colour scheme
   * (prefers-color-scheme) and its changes; the server render and the first
   * client render are day, so hydration never mismatches. A page that must
   * not flash sets data-catch-theme before hydration. day and night force a
   * theme.
   */
  theme?: CatchThemeMode | "auto";
  /**
   * The size class. `auto` (the default) measures the root's own width. The
   * server render and the first client render cannot, so they say
   * data-size="auto" and the stylesheet picks the layout from the window's
   * width: a page is drawn in its own layout from the first paint, and
   * measuring moves nothing. Pages that know their width pass it.
   */
  size?: CatchSizeClass | "auto";
  /** The event this screen is about: accent buttons, markers and badges pick up its color. */
  format?: CatchFormat;
  /** quiet for Admin. Parts read it from CSS (data-register), so screens never restyle them. Defaults to app. */
  register?: CatchRegister;
  children?: ReactNode;
  className?: string;
  style?: CSSProperties;
}

/**
 * catch.root: sets the theme, size class, format, register and motion
 * preference for everything inside it. Wrap each screen (or the whole app)
 * once. It paints the theme's ground and ink in the body role. A Surface (or
 * CatchGroundProvider) re-provides the ground beneath it.
 */
export function CatchRoot({theme: themeProp = "auto", size = "auto", format, register = "app", children, className, style}: CatchRootProps) {
  const ref = useRef<HTMLDivElement>(null);
  const [measured, setMeasured] = useState<CatchSizeClass | null>(null);
  const [preferred, setPreferred] = useState<CatchThemeMode>("day");
  const [reducedMotion, setReducedMotion] = useState(false);

  useEffect(() => {
    const element = ref.current;
    if (size !== "auto" || !element) return;
    // Not urgent: the stylesheet already draws this size. An urgent update to
    // the context would make React drop the server's HTML of any part below
    // whose code is still loading.
    const update = () => {
      const width = element.getBoundingClientRect().width;
      startTransition(() => setMeasured(catchSizeClassForWidth(width)));
    };
    update();
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(update);
    observer.observe(element);
    return () => observer.disconnect();
  }, [size]);

  useEffect(() => {
    if (themeProp !== "auto") return;
    return followMediaQuery("(prefers-color-scheme: dark)", (dark) => setPreferred(dark ? "night" : "day"));
  }, [themeProp]);

  useEffect(() => followMediaQuery("(prefers-reduced-motion: reduce)", (reduced) => startTransition(() => setReducedMotion(reduced))), []);

  const theme = themeProp === "auto" ? preferred : themeProp;
  const known = size === "auto" ? measured : size;
  const sizeClass = known ?? "compact";
  const sizeMeasured = known !== null;
  const value = useMemo<CatchContextValue>(
    () => ({theme, register, sizeClass, sizeMeasured, ground: theme === "night" ? "night" : "ground", inBox: false, format, reducedMotion}),
    [theme, register, sizeClass, sizeMeasured, format, reducedMotion],
  );
  return (
    <CatchContext.Provider value={value}>
      <div
        className={className ? `${styles.root} ${className}` : styles.root}
        data-catch-theme={catchThemeAttribute(theme)}
        data-format={format}
        data-register={register}
        data-size={known ?? "auto"}
        ref={ref}
        style={style}
      >
        {children}
      </div>
    </CatchContext.Provider>
  );
}

/** Calls back with a media query's match now and on every change; returns the cleanup. */
function followMediaQuery(media: string, onMatch: (matches: boolean) => void): (() => void) | undefined {
  if (typeof window === "undefined" || typeof window.matchMedia !== "function") return undefined;
  const query = window.matchMedia(media);
  const update = () => onMatch(query.matches);
  update();
  query.addEventListener?.("change", update);
  return () => query.removeEventListener?.("change", update);
}
