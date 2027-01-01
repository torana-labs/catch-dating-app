"use client";

import {createContext, useContext} from "react";
import type {CatchFormat, CatchGround, CatchRegister, CatchSizeClass, CatchThemeMode} from "./catchCoreVocabulary";

/** What CatchRoot provides, and what a Surface re-provides to everything inside it. */
export interface CatchContextValue {
  theme: CatchThemeMode;
  register: CatchRegister;
  /** Compact until the root has measured itself: check sizeMeasured before leaving anything out for it. */
  sizeClass: CatchSizeClass;
  /**
   * Whether sizeClass is known. An auto root does not know its width on the
   * server or in the first client render; until it does, parts let the
   * stylesheet choose their layout from the window's width (data-size="auto").
   */
  sizeMeasured: boolean;
  /** What the component sits on. */
  ground: CatchGround;
  /** Whether it sits in a filled box. A floating block is a page of its own, so it clears this. */
  inBox: boolean;
  /** The event this content is about: accent parts pick up its color. */
  format?: CatchFormat;
  reducedMotion: boolean;
}

/** Outside any CatchRoot: a day, app-register, compact screen on the white ground. */
export const catchContextDefaults: CatchContextValue = {
  theme: "day",
  register: "app",
  sizeClass: "compact",
  sizeMeasured: true,
  ground: "ground",
  inBox: false,
  reducedMotion: false,
};

export const CatchContext = createContext<CatchContextValue>(catchContextDefaults);

/** The theme, register, size class, ground, format and motion preference of the nearest CatchRoot or Surface. */
export function useCatch(): CatchContextValue {
  return useContext(CatchContext);
}

/** The generated sheet switches theme on this attribute: day is its light theme, night its dark one. */
export function catchThemeAttribute(theme: CatchThemeMode): "light" | "dark" {
  return theme === "night" ? "dark" : "light";
}
