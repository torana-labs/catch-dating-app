import {CatchButton} from "./CatchButton";
import {CatchIconTile} from "./CatchIconTile";
import {CatchText} from "./CatchText";
import styles from "./CatchErrorState.module.css";

export type CatchErrorStateMode = "fullScreen" | "inline";

interface CatchErrorStateBase {
  title: string;
  message: string;
  mode?: CatchErrorStateMode;
  /** Web only: the state is all the page says, so its title is the page's h1. */
  isPageTitle?: boolean;
  /** Web only: the retry is running. */
  retrying?: boolean;
}

export type CatchErrorStateProps = CatchErrorStateBase &
  ({onRetry?: undefined; retryLabel?: string} | {onRetry: () => void; retryLabel: string});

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
export function CatchErrorState({title, message, mode = "fullScreen", isPageTitle = false, retrying = false, onRetry, retryLabel}: CatchErrorStateProps) {
  return (
    <div className={styles.error} data-mode={mode}>
      <span className={styles.medallion}><CatchIconTile recipe="error" /></span>
      <CatchText align="center" as={isPageTitle ? "h1" : "span"} tone="primary" variant="title-bar">{title}</CatchText>{" "}
      <CatchText as="p" tone="secondary" maxLines={8} align="center" variant="body">{message}</CatchText>
      {onRetry ? (
        <div className={styles.actions}>
          <CatchButton label={retryLabel} leading={retryGlyph} onPressed={onRetry} size="lg" status={retrying ? "loading" : "idle"} />
        </div>
      ) : null}
    </div>
  );
}
