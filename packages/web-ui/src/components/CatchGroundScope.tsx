"use client";

import {useMemo, type ReactNode} from "react";
import type {CatchGround} from "./catchCoreVocabulary";
import {CatchContext, useCatch, type CatchContextValue} from "./catchRootContext";

/**
 * Tells everything inside what it sits on, without a wrapper of its own: for a
 * piece that draws its grey box itself and lays its children out directly.
 * Internal; a page uses CatchSurface, which draws the box and says so.
 */
export function CatchGroundScope({ground, children}: {ground?: CatchGround; children?: ReactNode}) {
  const parent = useCatch();
  const value = useMemo<CatchContextValue>(() => ({...parent, ground: ground ?? parent.ground}), [parent, ground]);
  return <CatchContext.Provider value={value}>{children}</CatchContext.Provider>;
}
