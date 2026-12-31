"use client";

import type {CSSProperties, HTMLAttributes, ReactNode} from "react";
import {catchTextRoleFor, type CatchTextTone, type CatchTextVariant} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {useCatchSizeSwitch} from "./catchSizeSwitch";
import styles from "./CatchText.module.css";

export type CatchTextAs = "h1" | "h2" | "h3" | "h4" | "p" | "span" | "label" | "div" | "strong";

/**
 * Website-only roles beyond the shared 25 variants (which are pinned to the
 * Flutter enum): display-giant, one figure carrying a band, such as the host
 * landing's "5%" (proposal L4). It is the hero face at 220px, 150px on a
 * phone-width band.
 */
export const catchWebTextVariants = ["display-giant"] as const;
export type CatchWebTextVariant = (typeof catchWebTextVariants)[number];

const isWebVariant = (variant: string): variant is CatchWebTextVariant => catchWebTextVariants.includes(variant as CatchWebTextVariant);

export interface CatchTextProps extends HTMLAttributes<HTMLElement> {
  /** The role (one of the 22 type roles, or page-title, section-title, hero). Pick a role, never a size. Defaults to body. */
  variant?: CatchTextVariant | CatchWebTextVariant;
  /** Defaults to inherit: the ink of the surface behind it. */
  tone?: CatchTextTone;
  /** The element. Defaults by role: page-title and hero are h1, section-title h2, the rest spans. */
  as?: CatchTextAs;
  align?: "start" | "center" | "end";
  /** Clamp to this many lines with an ellipsis. */
  maxLines?: number;
  /** Tabular figures, for scores, prices and times that change. */
  numeric?: boolean;
  /**
   * An icon that says something about the text, such as a verified seal. It
   * stays on the line of the last word however the text wraps, so it needs
   * plain text children.
   */
  trailing?: ReactNode;
  /** Web only: a shorter text that takes the children's place on phones (the compact size class). */
  compactText?: string;
  htmlFor?: string;
}

function defaultElement(variant: CatchTextVariant | CatchWebTextVariant): CatchTextAs {
  if (variant === "page-title" || variant === "hero") return "h1";
  if (variant === "section-title") return "h2";
  return "span";
}

/**
 * The element's inline style: a line clamp, and for a display-giant text
 * figure its length, so the figure's size holds it to its container.
 */
function textStyle(style: CSSProperties | undefined, clamp: number | undefined, giantChars: number | undefined): CSSProperties | undefined {
  if (clamp === undefined && giantChars === undefined) return style;
  return {
    ...style,
    ...(clamp === undefined ? {} : {WebkitLineClamp: clamp}),
    ...(giantChars === undefined ? {} : {"--catch-text-giant-chars": giantChars} as CSSProperties),
  };
}

/** The text with its last word and [trailing] on one line. */
function withTrailing(children: ReactNode, trailing: ReactNode): ReactNode {
  if (!trailing) return children;
  const text = typeof children === "string" ? children.trim() : "";
  const lastWordAt = text.lastIndexOf(" ") + 1;
  return (
    <>
      {text.slice(0, lastWordAt)}
      <span className={styles.lastWord}>
        {text ? text.slice(lastWordAt) : children}
        {"\u00a0"}
        <span className={styles.trailing}>{trailing}</span>
      </span>
    </>
  );
}

/**
 * catch.text: every piece of text, in a role. The role carries size, line
 * height, weight, tracking and family; the responsive roles resolve through
 * the size class. Color comes from what the text sits on unless a tone is
 * given.
 */
export function CatchText({
  variant = "body",
  tone = "inherit",
  as,
  align,
  maxLines,
  numeric,
  trailing,
  compactText,
  className,
  style,
  children,
  ...rest
}: CatchTextProps) {
  const {sizeClass, sizeMeasured} = useCatch();
  const bySize = useCatchSizeSwitch();
  // Before the root has measured itself a responsive role keeps its name, and the stylesheet sizes it.
  const role = isWebVariant(variant) || !sizeMeasured ? variant : catchTextRoleFor(variant, sizeClass);
  const clamp = maxLines !== undefined && maxLines > 0 ? maxLines : undefined;
  const Element = as ?? defaultElement(variant);
  return (
    <Element
      {...rest}
      className={className ? `${styles.text} ${className}` : styles.text}
      data-align={align}
      data-clamp={clamp === undefined ? undefined : ""}
      data-numeric={numeric ? "" : undefined}
      data-tone={tone}
      data-variant={role}
      style={textStyle(style, clamp, role === "display-giant" && typeof children === "string" ? children.length : undefined)}
    >
      {compactText === undefined ? withTrailing(children, trailing) : (
        bySize("medium", withTrailing(compactText, trailing), withTrailing(children, trailing))
      )}
    </Element>
  );
}
