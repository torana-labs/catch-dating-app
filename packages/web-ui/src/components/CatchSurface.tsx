"use client";

import type {AnchorHTMLAttributes, ButtonHTMLAttributes, HTMLAttributes} from "react";
import {
  catchGroundIsNight,
  type CatchFormat,
  type CatchGround,
  type CatchSurfaceBlock,
  type CatchSurfaceColor,
  type CatchSurfacePadding,
  type CatchThemeMode,
} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {CatchGroundProvider} from "./CatchGroundProvider";
import styles from "./CatchSurface.module.css";

export type CatchSurfaceElement = "div" | "section" | "article" | "aside" | "li" | "main";

/**
 * Band colors the website has beyond the shared vocabulary (which is pinned
 * to the Flutter enums): indigo, the quiet color for a band that is not about
 * one format, such as the host landing's ways to use Catch (proposal L2), and
 * sky, a product page's own color (product pages v2, 17 Nov 2026).
 */
export const catchWebBandColors = ["indigo", "sky"] as const;
export type CatchWebBandColor = (typeof catchWebBandColors)[number];

/**
 * Rhythms a band has beyond the shared paddings, for a page's own body rather
 * than one of its sections: `compact` is 32 above and below (24 on phones),
 * and `page` ends with 64 (40 on phones) before the footer. Both set the same
 * space between their children.
 */
export const catchWebBandPaddings = ["compact", "page"] as const;
export type CatchWebBandPadding = (typeof catchWebBandPaddings)[number];

/** A band's content width: the page's 1200, or the organizer page's 1080 (`profile`). */
export type CatchSurfaceBandWidth = "content" | "profile";

const isWebBandColor = (color: string | undefined): color is CatchWebBandColor =>
  catchWebBandColors.includes(color as CatchWebBandColor);

export interface CatchSurfaceProps extends Omit<HTMLAttributes<HTMLElement>, "color"> {
  /**
   * plain: no box. tile: the grey block (the default). spotlight: one per
   * screen, in a format color or ink. floating: over other things, with a
   * shadow. band: a web page section with its content held to the page
   * width; with a color it is an inset panel (D26), without one it runs flush.
   */
  block?: CatchSurfaceBlock;
  /** Spotlight: a format or ink. Band: a format, ink, tile, indigo or sky. Ignored for other blocks. */
  color?: CatchSurfaceColor | CatchWebBandColor;
  /** sm 12, md 16, lg 20 or none; a band also takes the web's compact and page. Defaults by block: plain none, floating lg, a tile in a box sm, else md; a band's is vertical. */
  padding?: CatchSurfacePadding | CatchWebBandPadding;
  /** Band only (web): how wide its content runs. Defaults to content. */
  bandWidth?: CatchSurfaceBandWidth;
  /** Makes the whole block a button (type button) with press feedback. */
  onPress?: () => void;
  /** Makes the whole block a link with press feedback. */
  href?: string;
  as?: CatchSurfaceElement;
  /** Width over height: the block holds a fixed shape and its content sits at the bottom. */
  aspect?: number;
}

interface Resolved {
  childGround: CatchGround;
  theme?: CatchThemeMode;
  format?: CatchFormat;
  nested: boolean;
}

/** What a block tells its children they sit on, from the system's Surface. */
export function catchSurfaceChildGround(block: CatchSurfaceBlock, color: CatchSurfaceColor | CatchWebBandColor | undefined, ground: CatchGround): Resolved {
  const night = catchGroundIsNight(ground);
  if (isWebBandColor(color)) {
    // Only a band takes a web color; it is a color ground in the day theme, its fill and ink set by the band.
    return block === "band" ? {childGround: "colour", theme: "day", nested: false} : catchSurfaceChildGround(block, undefined, ground);
  }
  const format = color === "ink" || color === "tile" ? undefined : color;
  switch (block) {
    case "tile": {
      const nested = ground === "tile" || ground === "colour" || ground === "night-tile";
      return {childGround: nested ? (night ? "night" : "nested") : night ? "night-tile" : "tile", nested};
    }
    case "spotlight":
      // "tile" is not a spotlight color; like no color it draws the ink spotlight.
      return format
        ? {childGround: "colour", format, theme: "day", nested: false}
        : {childGround: "night", theme: "night", nested: false};
    case "floating":
      return {childGround: night ? "night-tile" : "ground", nested: false};
    case "band":
      if (color === "ink") return {childGround: "night", theme: "night", nested: false};
      if (color === "tile") return {childGround: "tile", nested: false};
      if (format) return {childGround: "colour", format, theme: "day", nested: false};
      return {childGround: ground, nested: false};
    default:
      return {childGround: ground, nested: false};
  }
}

/**
 * Whether a tile here is a small box in a box. The ground alone cannot say: an
 * ink block has the ground of a night page, and a floating block at night that
 * of a night tile. It does say so for a colored band, which is no box but
 * still frames its tiles.
 */
const insideBox = (inBox: boolean, ground: CatchGround) => inBox || ground === "tile" || ground === "colour";

/** What a block says about the boxes its children sit in; a plain one says nothing. */
const childInBox: Record<CatchSurfaceBlock, boolean | undefined> = {plain: undefined, tile: true, spotlight: true, floating: false, band: false};

function defaultPadding(block: CatchSurfaceBlock, inside: boolean): CatchSurfacePadding {
  if (block === "plain") return "none";
  if (block === "floating" || block === "band") return "lg";
  if (block === "spotlight") return "md";
  return inside ? "sm" : "md";
}

/**
 * catch.surface: the blocks every screen is built from, and the only thing
 * that draws a filled box. It tells its children what they sit on: a tile in
 * any box has 16 corners, a tile in a tile is a nested block, a colored spotlight sets the format and the day
 * theme, an ink spotlight or band the night theme.
 */
export function CatchSurface({
  block = "tile",
  color,
  padding,
  bandWidth,
  onPress,
  href,
  as = "div",
  aspect,
  className,
  children,
  style,
  ...rest
}: CatchSurfaceProps) {
  const {ground, inBox} = useCatch();
  const inside = insideBox(inBox, ground);
  const resolved = catchSurfaceChildGround(block, color, ground);
  const pressable = onPress !== undefined || href !== undefined;
  const classes = [styles.surface, pressable && styles.pressable, className].filter(Boolean).join(" ");
  const attributes = {
    ...rest,
    className: classes,
    "data-aspect": aspect ? "" : undefined,
    "data-band": block === "band" ? color ?? "ground" : undefined,
    "data-band-width": block === "band" ? bandWidth : undefined,
    "data-block": block,
    "data-format": block === "spotlight" || block === "band" ? resolved.format : undefined,
    "data-inside": block === "tile" && inside ? "" : undefined,
    "data-nested": resolved.nested ? "" : undefined,
    "data-on": ground,
    // The canvas draws every colored or ink section as an inset panel; a plain band stays flush.
    "data-panel": block === "band" && color !== undefined ? "" : undefined,
    "data-pad": padding ?? defaultPadding(block, inside),
    style: aspect ? {...style, aspectRatio: String(aspect)} : style,
  };
  const body = (
    <CatchGroundProvider format={resolved.format} ground={resolved.childGround} inBox={childInBox[block]} theme={resolved.theme}>
      {children}
    </CatchGroundProvider>
  );
  if (href !== undefined) {
    return <a {...(attributes as AnchorHTMLAttributes<HTMLAnchorElement>)} href={href}>{body}</a>;
  }
  if (onPress !== undefined) {
    return <button {...(attributes as ButtonHTMLAttributes<HTMLButtonElement>)} onClick={onPress} type="button">{body}</button>;
  }
  const Element = as;
  return <Element {...attributes}>{body}</Element>;
}
