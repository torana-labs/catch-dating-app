import styles from "./CatchLoadingIndicator.module.css";

export interface CatchLoadingIndicatorProps {
  /** Names the busy state for assistive technology; without one the indicator is decorative. */
  label?: string;
}

/** Flutter's CatchLoadingIndicator: an indeterminate circular indicator. */
export function CatchLoadingIndicator({label}: CatchLoadingIndicatorProps) {
  const semantics = label ? {"aria-label": label, role: "progressbar"} : {"aria-hidden": true};
  return (
    <span {...semantics} className={styles.indicator}>
      <svg className={styles.glyph} focusable="false" viewBox="0 0 24 24">
        <circle cx="12" cy="12" r="10" />
      </svg>
    </span>
  );
}
