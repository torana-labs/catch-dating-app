import {CatchButton} from "./CatchButton";
import {CatchIconTile} from "./CatchIconTile";
import {CatchText} from "./CatchText";
import styles from "./CatchErrorState.module.css";

export type CatchErrorStateMode = "fullScreen" | "inline";

export interface CatchErrorStateProps {
  title: string;
  /** What happened and what still holds; null or none asks to check the connection. */
  message?: string | null;
  mode?: CatchErrorStateMode;
  /** Null while trying again makes no sense, such as for someone without access. */
  onRetry?: (() => void) | null;
  retryLabel?: string;
}

// Lucide "rotate-cw" (ISC).
const retryGlyph = (
  <svg fill="none" focusable="false" stroke="currentColor" strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} viewBox="0 0 24 24">
    <path d="M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8" /><path d="M21 3v5h-5" />
  </svg>
);

/**
 * Flutter's CatchErrorState: centered recovery content, laid out as
 * CatchEmptyState is with its icon in red, with an optional retry. Full screen centres
 * it in at most 420px; inline inherits its section's containment.
 */
export function CatchErrorState({title, message, mode = "fullScreen", onRetry, retryLabel = "Try again"}: CatchErrorStateProps) {
  return (
    <div className={styles.error} data-mode={mode}>
      <span className={styles.medallion}><CatchIconTile recipe="error" /></span>
      <CatchText align="center" tone="primary" variant="title-bar">{title}</CatchText>{" "}
      <CatchText as="p" tone="secondary" maxLines={8} align="center" variant="body">{message || "Check your connection, then try again."}</CatchText>
      {onRetry ? (
        <div className={styles.actions}>
          <CatchButton label={retryLabel} leading={retryGlyph} onPressed={onRetry} size="lg" />
        </div>
      ) : null}
    </div>
  );
}
