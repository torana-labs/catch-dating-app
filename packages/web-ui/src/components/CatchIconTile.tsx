import type {ReactNode} from "react";
import styles from "./CatchIconTile.module.css";

export type CatchIconTileProps =
  | {recipe: "empty"; icon: ReactNode; variant?: "plain" | "bubble"}
  | {recipe: "error"};
// The catalog's error role is circle-alert; surrounding recovery content owns copy.
const errorGlyph = <svg data-catch-icon-role="error" aria-hidden="true" focusable="false" viewBox="0 0 24 24"
  fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
  <circle cx="12" cy="12" r="10" /><line x1="12" x2="12" y1="8" y2="12" /><line x1="12" x2="12.01" y1="16" y2="16" />
</svg>;
/**
 * The icon of an empty or an error state: a quiet glyph, or a glyph in a
 * circle. The apps also have a square tile.
 */
export function CatchIconTile(props: CatchIconTileProps) {
  const variant = props.recipe === "error" ? "error" : props.variant ?? "plain";
  if (props.recipe === "empty" && variant !== "plain" && variant !== "bubble") throw new TypeError("CatchIconTile.empty variant must be plain or bubble");
  const color = variant === "error" ? "danger" : variant === "plain" ? "ink3" : "primary";
  const glyph = <span className={styles.glyph}>{props.recipe === "error" ? errorGlyph : props.icon}</span>;
  return <span className={`${styles.root}${variant === "error" ? ` ${styles.center}` : ""}`}
    data-recipe={props.recipe} data-variant={variant} data-color={color} aria-hidden="true">
    {variant === "plain" ? glyph : <span className={styles.material}>{glyph}</span>}
  </span>;
}
