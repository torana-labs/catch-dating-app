"use client";

import {Children, isValidElement, type CSSProperties, type HTMLAttributes, type ReactNode} from "react";
import {
  catchSizeClasses,
  type CatchSizeClass,
  type CatchStackAlign,
  type CatchStackDirection,
  type CatchStackGap,
  type CatchStackJustify,
} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import styles from "./CatchStack.module.css";

export type CatchStackElement = "div" | "section" | "header" | "footer" | "ul" | "ol" | "nav" | "main" | "aside";

/**
 * Gaps the website has beyond the shared scale, which is pinned to Flutter's
 * CatchStackGap: 14 (space.micro14, the organizer page's rail) and `profile`,
 * the organizer page's section rhythm, 56 wide and 44 on compact (the
 * WebOrgV2 board's .main).
 */
export const catchWebStackGaps = [14, "profile"] as const;
export type CatchWebStackGap = (typeof catchWebStackGaps)[number];

export interface CatchStackProps extends HTMLAttributes<HTMLElement> {
  /** Defaults to column. */
  direction?: CatchStackDirection;
  /**
   * A spacing token in pixels; `section` is 28 on compact and 40 wider. A web
   * gap is the website's alone. Defaults to 12.
   */
  gap?: CatchStackGap | CatchWebStackGap;
  align?: CatchStackAlign;
  justify?: CatchStackJustify;
  wrap?: boolean;
  /**
   * Web only, with `wrap`: on a phone the row stays on one line and scrolls
   * sideways instead, as a long set of filter chips does.
   */
  scrollOnCompact?: boolean;
  /** Children share the width equally (rows only): an equal row is a grid. */
  equal?: boolean;
  /**
   * Equal rows only, without `wrap`: when an equal share of the row would be
   * narrower than this many pixels, the row breaks into full lines, as
   * Flutter's does: four figures become two lines of two, and a pair of
   * buttons parts.
   */
  minShare?: number | null;
  /** Rows only: stack into a column below this size class (a two-column web section on a phone). */
  collapseBelow?: "medium" | "expanded";
  /**
   * Web only: an equal row that wraps into further even rows, for a fixed set
   * of cards or tiles. It shows up to this many columns (never more than it
   * has children) and steps by its own width, all in one row, then half (for
   * an even count), then one column, so every child keeps at least 15rem. A
   * `ul` or `ol` wraps each child in a list item. The direction, wrap, equal
   * and rail props do not apply.
   */
  columns?: CatchStackColumns;
  /**
   * With `columns`: how few columns it may step down to. 2 is for children
   * that read well small, such as photo tiles: at least 9rem each, never
   * fewer than two to a row. Defaults to 1.
   */
  compactColumns?: 1 | 2;
  /**
   * Rows only (proposal E1): one child keeps a fixed rail width, 380px
   * (`narrow`, a booking rail), 420px (`wide`, an organizer rail) or 240px
   * (`sidebar`, layout.sidebar: the organizer page's rating beside its
   * reviews), or its own width (`fit`, a field's submit button, centered on
   * the row), and the
   * other takes the rest. Pair it with `collapseBelow` so the two stack on a phone.
   */
  railWidth?: CatchStackSize;
  /** With `railWidth`: the child that is the rail. Defaults to end (the last child). */
  railSide?: CatchStackPlacement;
  /** With `railWidth`: the rail sticks below the top of the window while the other child scrolls past. */
  stickyRail?: boolean;
  /**
   * Web only: a hairline above the stack, 24px over its content, as the
   * organizer board's closing "Made with Catch" row.
   */
  dividerAbove?: boolean;
  as?: CatchStackElement;
}

/** The most columns `columns` shows, when its width has room for them. */
export type CatchStackColumns = 2 | 3 | 4;

/** The rail widths, named as the Dart enum names them. */
export type CatchStackSize = "narrow" | "wide" | "sidebar" | "fit";

/** Which child is the rail, named as the Dart enum names it. */
export type CatchStackPlacement = "start" | "end";

// Children.toArray drops empty children and gives each element a stable key.
const keyOf = (child: ReactNode, index: number) =>
  isValidElement(child) && child.key !== null ? child.key : index;

/** A gap in pixels at a size class; `section` and `profile` are narrower on compact. */
function gapPixels(gap: CatchStackGap | CatchWebStackGap, sizeClass: CatchSizeClass): number {
  if (gap === "section") return sizeClass === "compact" ? 28 : 40;
  if (gap === "profile") return sizeClass === "compact" ? 44 : 56;
  return gap;
}

/**
 * The width each child of a `minShare` row starts from, as CSS: an equal share
 * of the most children that fit on a line and leave every line full, or the
 * whole row when only one fits. Each line length has a term that is its share
 * where the row is wide enough and the whole row where it is not, so the
 * smallest term is the longest line that fits. The half pixel keeps rounding
 * from pushing the last child of a line onto the next; the children grow to
 * fill it.
 */
function shareBasis(count: number, minShare: number, gap: number): string {
  const terms = ["100%"];
  for (let perLine = count; perLine > 1; perLine -= 1) {
    if (count % perLine !== 0) continue;
    const gaps = gap * (perLine - 1);
    terms.push(`max((100% - ${gaps}px) / ${perLine} - 0.5px, (${minShare * perLine + gaps}px - 100%) * 9999)`);
  }
  return `min(${terms.join(", ")})`;
}

/**
 * catch.stack: lays children out in a column or a row with a token gap. Use
 * it instead of hand-written flex boxes. Below `collapseBelow` a row renders
 * as a column, with `equal` off and only a center or end alignment kept.
 * Until the root has measured itself the row is drawn whole with
 * data-collapse-below, and the stylesheet stacks it by the window's width.
 */
export function CatchStack({
  direction = "column",
  gap = 12,
  align,
  justify,
  wrap,
  scrollOnCompact,
  equal,
  minShare,
  collapseBelow,
  columns,
  compactColumns = 1,
  railWidth,
  railSide = "end",
  stickyRail,
  dividerAbove,
  as: Element = "div",
  className,
  children,
  style,
  ...rest
}: CatchStackProps) {
  const {sizeClass, sizeMeasured} = useCatch();
  if (columns !== undefined) {
    const items = Children.toArray(children);
    return (
      <div className={styles.frame}>
        <Element
          {...rest}
          className={className ? `${styles.stack} ${className}` : styles.stack}
          data-align={align}
          data-columns={Math.max(1, Math.min(columns, items.length))}
          data-compact-columns={compactColumns}
          data-gap={gap}
          style={style}
        >
          {Element === "ul" || Element === "ol"
            ? items.map((child, index) => <li key={keyOf(child, index)}>{child}</li>)
            : children}
        </Element>
      </div>
    );
  }
  let resolvedDirection = direction;
  let resolvedEqual = equal;
  let resolvedAlign = align;
  let resolvedRail = direction === "row" ? railWidth : undefined;
  const collapses = direction === "row" && collapseBelow !== undefined;
  if (collapses && sizeMeasured && catchSizeClasses.indexOf(sizeClass) < catchSizeClasses.indexOf(collapseBelow)) {
    resolvedDirection = "column";
    resolvedEqual = false;
    resolvedAlign = align === "center" || align === "end" ? align : undefined;
    resolvedRail = undefined;
  }
  const share = resolvedDirection === "row" && resolvedEqual && !wrap && minShare != null
    ? shareBasis(Children.toArray(children).length, minShare, gapPixels(gap, sizeClass))
    : undefined;
  return (
    <Element
      {...rest}
      className={className ? `${styles.stack} ${className}` : styles.stack}
      data-min-share={share === undefined ? undefined : ""}
      style={share === undefined ? style : {...style, "--catch-stack-share": share} as CSSProperties}
      data-align={resolvedAlign}
      data-collapse-below={collapses && !sizeMeasured ? collapseBelow : undefined}
      data-direction={resolvedDirection}
      data-divider-above={dividerAbove ? "" : undefined}
      data-equal={resolvedEqual ? "" : undefined}
      data-gap={gap}
      data-justify={justify}
      data-rail={resolvedRail}
      data-rail-side={resolvedRail ? railSide : undefined}
      data-scroll-on-compact={wrap && scrollOnCompact ? "" : undefined}
      data-sticky-rail={resolvedRail && stickyRail ? "" : undefined}
      data-wrap={wrap ? "" : undefined}
    >
      {children}
    </Element>
  );
}
