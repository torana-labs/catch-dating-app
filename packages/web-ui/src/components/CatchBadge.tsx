import type {ReactNode} from "react";
import styles from "./CatchBadge.module.css";

/** Flutter `CatchBadgeTone`. */
export type CatchBadgeTone = "neutral" | "brand" | "success" | "warning" | "danger" | "gold" | "affinity";

/**
 * Tones the website has beyond Flutter's: the canvas's soft source tags
 * (WebOrgV2 .src), coral for an event on Catch and indigo for one sold
 * elsewhere, such as Luma. They keep their day colours on any theme.
 */
export const catchWebBadgeTones = ["coral", "indigo"] as const;
export type CatchWebBadgeTone = (typeof catchWebBadgeTones)[number];

/** Flutter `CatchBadgeSize`. */
export type CatchBadgeSize = "sm" | "md" | "action";

/**
 * Flutter `CatchBadge`'s named constructors; `standard` is the default
 * constructor. Each fixes its own treatment, as in Flutter.
 */
export type CatchBadgeRecipe =
  | "standard"
  | "functional"
  | "solid"
  | "live"
  | "onDark"
  | "privacy"
  | "status"
  | "optional";

export interface CatchBadgeProps {
  /** Resolved copy; functional recipes render it in uppercase. */
  label: string;
  recipe?: CatchBadgeRecipe;
  /** standard, functional and status recipes; a web tone is the website's alone. */
  tone?: CatchBadgeTone | CatchWebBadgeTone;
  /** standard, functional, solid and live recipes. */
  size?: CatchBadgeSize;
  /** A leading glyph; decorative, so the label carries the meaning. */
  icon?: ReactNode;
  /** optional: shows the field's validation feedback. */
  hasError?: boolean;
}

const functionalRecipes = new Set<CatchBadgeRecipe>(["functional", "live", "privacy"]);

// The size each constructor fixes or defaults to in Flutter.
const fixedSize: Partial<Record<CatchBadgeRecipe, CatchBadgeSize>> = {
  onDark: "md",
  privacy: "sm",
  status: "sm",
  optional: "sm",
};
const defaultSize: Partial<Record<CatchBadgeRecipe, CatchBadgeSize>> = {solid: "md"};

/**
 * Compact, non-interactive metadata and status: Flutter's `CatchBadge`.
 * Status and optional badges wrap; every other recipe stays on one line and
 * ends with an ellipsis.
 */
export function CatchBadge({
  hasError = false,
  icon,
  label,
  recipe = "standard",
  size,
  tone,
}: CatchBadgeProps) {
  const resolvedSize = fixedSize[recipe] ?? size ?? defaultSize[recipe] ?? "sm";
  const resolvedTone = recipe === "optional"
    ? (hasError ? "danger" : "neutral")
    : recipe === "standard" || recipe === "functional" || recipe === "status"
      ? tone ?? "neutral"
      : "neutral";
  return (
    <span
      className={styles.badge}
      data-functional={functionalRecipes.has(recipe) || undefined}
      data-recipe={recipe}
      data-size={resolvedSize}
      data-tone={resolvedTone}
    >
      {recipe === "live" ? <span aria-hidden="true" className={styles.dot} /> : null}
      {icon && recipe !== "live" ? <span aria-hidden="true" className={styles.icon}>{icon}</span> : null}
      <span className={styles.label}>{label}</span>
    </span>
  );
}
