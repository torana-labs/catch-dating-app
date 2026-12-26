import type {CSSProperties, ReactNode} from "react";
import styles from "./CatchSkeleton.module.css";
import {inertProps} from "./inert";

type Extent = number | string;

export type CatchSkeletonProps =
  | {shape: "card"; width?: Extent; height?: number}
  | {shape: "box"; width?: Extent; height: number; radius?: number}
  | {shape: "text"; width?: Extent}
  | {shape: "textBlock"; lines?: number}
  | {shape: "circle"; size?: number}
  | {shape: "rows"; count?: number; label: string}
  | {shape: "custom"; children: ReactNode}
  | {shape: "content"; children: ReactNode; enabled?: boolean};

/** Title widths that repeat down the list, so it reads as rows of text. */
const rowTitles = ["52%", "38%", "46%", "30%"];

const extent = (value: Extent | undefined) => (typeof value === "number" ? `${value}px` : value);

/**
 * Flutter's CatchSkeleton: loading paint for one unresolved shape, or derived
 * from the real content while it loads. Loading paint is hidden from
 * assistive technology and takes no input; the caller announces loading, and
 * names it for `rows`, a list whose every row is a title over a shorter line.
 */
export function CatchSkeleton(props: CatchSkeletonProps) {
  if (props.shape === "content") {
    const enabled = props.enabled ?? true;
    return enabled ? <div aria-hidden="true" className={styles.content} {...inertProps(true)}>{props.children}</div> : <>{props.children}</>;
  }
  if (props.shape === "custom") {
    return <span aria-hidden="true" className={styles.custom} {...inertProps(true)}>{props.children}</span>;
  }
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
  if (props.shape === "textBlock") {
    const lines = Math.max(props.lines ?? 3, 1);
    return (
      <span aria-hidden="true" className={styles.block}>
        {Array.from({length: lines}, (_, index) => <span className={styles.shade} data-shape="text" key={index} />)}
      </span>
    );
  }
  const style: CSSProperties =
    props.shape === "circle" ? {height: props.size, width: props.size}
      : props.shape === "box" ? {borderRadius: props.radius, height: props.height, width: extent(props.width)}
        : props.shape === "card" ? {height: props.height, width: extent(props.width)}
          : {width: extent(props.width)};
  return <span aria-hidden="true" className={styles.shade} data-shape={props.shape} style={style} />;
}
