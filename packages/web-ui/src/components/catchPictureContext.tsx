"use client";

import {createContext, useContext, type ReactNode} from "react";

/**
 * The copies of a picture the browser may choose from, as an img srcSet, or
 * undefined for a picture without any. `width` is the picture's own width in
 * pixels when the widget knows it.
 */
export type CatchPictureSources = (src: string, width?: number) => string | undefined;

const CatchPictureContext = createContext<CatchPictureSources | null>(null);

/**
 * Offers smaller copies of an app's own pictures to every image widget
 * inside: the widget knows how wide it draws the picture, so the browser
 * takes the smallest copy that is sharp there. Without a provider, or for a
 * picture it has no copies of, a widget loads the picture as it is.
 */
export function CatchPictureProvider({sources, children}: {sources: CatchPictureSources; children?: ReactNode}) {
  return <CatchPictureContext.Provider value={sources}>{children}</CatchPictureContext.Provider>;
}

/** Looks up a picture's `srcSet` and `sizes` for an img, to spread before its `src`. @internal */
export function useCatchPicture() {
  const sources = useContext(CatchPictureContext);
  /**
   * `drawn` is the width the picture is drawn at, as an img `sizes` list. A
   * lazy picture loads after layout, so browsers that can (sizes="auto") use
   * its real width and the list is for the rest.
   */
  return (src: string | null | undefined, drawn: string, {width, lazy = true}: {width?: number; lazy?: boolean} = {}) => {
    const srcSet = src ? sources?.(src, width) : undefined;
    return srcSet ? {srcSet, sizes: lazy ? `auto, ${drawn}` : drawn} : {};
  };
}
