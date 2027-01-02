import type {CSSProperties} from "react";
import styles from "./CatchSkeleton.module.css";

type Extent = number | string;

export type CatchSkeletonProps =
  | {shape: "card"; width?: Extent; height?: number}
  | {shape: "box"; width?: Extent; height: number}
  | {shape: "text"; width?: Extent}
  | {shape: "rows"; count?: number; label: string};

/** Title widths that repeat down the list, so it reads as rows of text. */
const rowTitles = ["52%", "38%", "46%", "30%"];

const extent = (value: Extent | undefined) => (typeof value === "number" ? `${value}px` : value);

/**
 * Flutter's CatchSkeleton: loading paint for one unresolved shape, hidden from
 * assistive technology; the caller announces loading, and names it for `rows`,
 * a list whose every row is a title over a shorter line.
 */
export function CatchSkeleton(props: CatchSkeletonProps) {
  if (props.shape === "rows") {
    return (
      <div aria-label={props.label} className={styles.rows} role="progressbar">
        {Array.from({length: Math.max(props.count ?? 6, 1)}, (_, index) => (
          <span aria-hidden="true" className={styles.block} key={index}>
            <span className={styles.shade} data-shape="text" style={{width: rowTitles[index % rowTitles.length]}} />
            <span className={styles.shade} data-shape="text" />
          </span>
        ))}
      </div>
    );
  }
  const style: CSSProperties =
    props.shape === "text" ? {width: extent(props.width)} : {height: props.height, width: extent(props.width)};
  return <span aria-hidden="true" className={styles.shade} data-shape={props.shape} style={style} />;
}
