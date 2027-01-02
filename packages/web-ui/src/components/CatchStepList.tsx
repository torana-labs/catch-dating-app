import {CatchText} from "./CatchText";
import styles from "./CatchStepList.module.css";

export interface CatchStepRowData {
  title: string;
  body?: string;
  /** Replaces the step's automatic number, such as a time of day. */
  marker?: string;
  /** A short note under the body in the theme primary. */
  tag?: string;
}

export interface CatchStepListProps {
  steps: readonly CatchStepRowData[];
}

/**
 * Ordered rows with automatic numbers or markers, a node on a connecting
 * trace, and the step's title, body and tag. Numbers, nodes and tags take the
 * theme primary. The final row has no trailing connector. Flutter's
 * CatchStepList has numbers, titles and bodies only.
 */
export function CatchStepList({steps}: CatchStepListProps) {
  if (steps.length === 0) return null;
  return (
    <ol className={styles.list} role="list">
      {steps.map((step, index) => (
        <li className={styles.step} key={`${index}-${step.title}`}>
          <span className={styles.index}>{step.marker ?? String(index + 1).padStart(2, "0")}</span>
          <span aria-hidden="true" className={styles.rail} />
          <span className={styles.copy}>
            <CatchText as="span" tone="primary" variant="title-row">{step.title}</CatchText>
            {step.body != null ? <CatchText tone="secondary" variant="body-small">{step.body}</CatchText> : null}
            {step.tag?.trim() ? <span className={styles.tag}><CatchText variant="label-kicker">{step.tag}</CatchText></span> : null}
          </span>
        </li>
      ))}
    </ol>
  );
}
