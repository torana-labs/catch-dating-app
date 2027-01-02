import {useId, type ReactNode} from "react";
import {CatchRating} from "./CatchRating";
import {CatchText} from "./CatchText";
import styles from "./CatchReviewItem.module.css";

/**
 * `row` is the organizer page's list entry, divided by hairlines. `card` is the event page's compact card on
 * paper, with the meta line last.
 */
export type CatchReviewItemVariant = "row" | "card";

export interface CatchReviewItemProps {
  /** Verification status beside the stars, such as a "Booked on Catch" badge. */
  badge?: ReactNode;
  body: string;
  /** Where and when, such as "Sunday Social Run · 2 weeks ago". */
  meta?: string;
  /** The reviewer's display name; it names the review. */
  name: string;
  /** Stars out of five. */
  rating: number;
  /** The rating read aloud, such as "5 out of 5". */
  ratingLabel: string;
  /** Defaults to row. */
  variant?: CatchReviewItemVariant;
}

/** One review: who, how many stars, verification and the text. */
export function CatchReviewItem({
  badge,
  body,
  meta,
  name,
  rating,
  ratingLabel,
  variant = "row",
}: CatchReviewItemProps) {
  const nameId = useId();
  const stars = <CatchRating label={ratingLabel} size={variant === "card" ? "m" : "s"} value={rating} />;
  const metaLine = meta ? <CatchText tone="secondary" variant="body-meta">{meta}</CatchText> : null;
  const reviewer = <CatchText as="h3" id={nameId} tone="primary" variant="title-row">{name}</CatchText>;
  return (
    <article aria-labelledby={nameId} className={styles.review} data-variant={variant}>
      {variant === "card" ? (
        <>
          <div className={styles.header}>
            {reviewer}
            {badge}
          </div>
          {stars}
        </>
      ) : (
        <div className={styles.header}>
          <div className={styles.names}>
            {reviewer}
            {metaLine}
          </div>
          <div className={styles.verdict}>
            {stars}
            {badge}
          </div>
        </div>
      )}
      <CatchText as="p" tone="primary" variant="body-input">{body}</CatchText>
      {variant === "card" ? metaLine : null}
    </article>
  );
}
