import type {CatchTextColor} from "./CatchLegacyText";

const colors: Record<CatchTextColor, string> = {
  ink: "var(--catch-theme-ink)", ink2: "var(--catch-theme-ink2)", ink3: "var(--catch-theme-ink3)",
  primary: "var(--catch-theme-primary)", danger: "var(--catch-theme-danger)",
  positiveText: "var(--catch-theme-positive-text)", attentionText: "var(--catch-theme-attention-text)",
  inherit: "inherit",
};
/** The theme variable behind a named text color; raw CSS colors are refused. */
export function roleColor(color: CatchTextColor) {
  if (!Object.hasOwn(colors, color)) throw new TypeError("Typography color must name a theme role");
  return colors[color];
}
