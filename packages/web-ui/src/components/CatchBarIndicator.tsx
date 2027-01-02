import styles from "./CatchBarIndicator.module.css";

/** One period in a bar chart: its label, value, and whether the period is still running. */
export interface CatchBarIndicatorBar {
  label: string;
  value: number;
  /** The period is not over yet: the bar is drawn as an outline. */
  partial?: boolean;
  /** Fills the bar with an accent, to set two bars apart; the label still says which is which. Ink by default. */
  accent?: "coral" | "mint";
}

/** One bar: a value against a maximum. */
export interface CatchBarIndicatorDefaultProps {
  recipe?: "default";
  value: number;
  maxValue: number;
  /** The bar's accessible name ("Bookings this week"). */
  label: string;
}

/** Simple weekly bars with their values above and labels below. */
export interface CatchBarIndicatorChartProps {
  recipe: "chart";
  bars: readonly CatchBarIndicatorBar[];
  /** The chart's accessible name; each bar's value is read after it. */
  label: string;
  /** The plot height in px; 120 by default. */
  height?: number;
}

/** Rows of one total, each a label, a bar and its count: a review summary's stars. */
export interface CatchBarIndicatorRowsProps {
  recipe: "rows";
  rows: readonly {label: string; value: number}[];
  /** The rows' accessible name; each row's value is read after it. */
  label: string;
}

export type CatchBarIndicatorProps = CatchBarIndicatorDefaultProps | CatchBarIndicatorChartProps | CatchBarIndicatorRowsProps;

/**
 * Flutter's CatchBarIndicator on the web: one quantitative bar, or with the chart recipe a row of
 * bars for simple weekly numbers, the latest period outlined while it is still running. The chart
 * is read aloud as one image with every value. The rows recipe lays the bars on their side, each
 * drawn as its share of the total.
 */
export function CatchBarIndicator(props: CatchBarIndicatorProps) {
  if (props.recipe === "rows") {
    const total = Math.max(1, props.rows.reduce((sum, row) => sum + row.value, 0));
    return (
      <div aria-label={`${props.label}: ${props.rows.map((row) => `${row.label} ${row.value}`).join("; ")}`} className={styles.rows} role="img">
        {props.rows.map((row) => (
          <span aria-hidden="true" className={styles.row} key={row.label}>
            <span className={styles.rowLabel}>{row.label}</span>
            <span className={styles.track}><span className={styles.fill} style={{width: `${(row.value / total) * 100}%`}} /></span>
            <span className={styles.rowValue}>{row.value.toLocaleString("en-IN")}</span>
          </span>
        ))}
      </div>
    );
  }
  if (props.recipe !== "chart") {
    const fraction = props.maxValue > 0 ? Math.min(1, Math.max(0, props.value / props.maxValue)) : 0;
    return (
      <span
        aria-label={props.label}
        aria-valuemax={props.maxValue}
        aria-valuemin={0}
        aria-valuenow={props.value}
        className={styles.track}
        role="meter"
      >
        <span className={styles.fill} style={{width: `${fraction * 100}%`}} />
      </span>
    );
  }
  const height = props.height ?? 120;
  const max = Math.max(1, ...props.bars.map((bar) => bar.value));
  const spoken = props.bars.map((bar) => `${bar.label} ${bar.value}${bar.partial ? ", still going" : ""}`).join("; ");
  return (
    <div aria-label={`${props.label}: ${spoken}`} className={styles.chart} role="img">
      <div aria-hidden="true" className={styles.plot} style={{height}}>
        {props.bars.map((bar) => (
          <span className={styles.column} key={bar.label}>
            <span className={styles.value}>{bar.value.toLocaleString("en-IN")}</span>
            <span className={styles.bar} data-accent={bar.accent} data-partial={bar.partial ? "" : undefined} style={{height: `${(bar.value / max) * (height - 24)}px`}} />
          </span>
        ))}
      </div>
      <div aria-hidden="true" className={styles.labels}>
        {props.bars.map((bar) => <span key={bar.label}>{bar.label}</span>)}
      </div>
    </div>
  );
}
