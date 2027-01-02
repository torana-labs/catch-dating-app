import type {CSSProperties, ReactNode} from "react";
import styles from "./CatchMetaRow.module.css";

/** One fact about a record: a label over its value. */
export interface CatchMetaEntry {
  label: string;
  value: ReactNode;
  tone?: "secondary" | "success" | "warning" | "danger";
  /** The value links somewhere (the organizer, the source page). */
  href?: string;
  /** Spans the whole row (a description, an address). */
  wide?: boolean;
}

export interface CatchMetaRowProps {
  entries: readonly CatchMetaEntry[];
  columns?: 1 | 2 | 3 | 4;
}

/**
 * Flutter's CatchMetaRow on the web: facts about one record, read at a glance, as
 * labels over values in columns that fold to one on phones.
 */
export function CatchMetaRow({entries, columns = 2}: CatchMetaRowProps) {
  return (
    <dl className={styles.grid} style={{"--catch-meta-columns": columns} as CSSProperties}>
      {entries.map((entry, index) => (
        <div className={styles.entry} data-wide={entry.wide ? "" : undefined} key={`${index}-${entry.label}`}>
          <dt>{entry.label}</dt>
          <dd data-tone={entry.tone}>{entry.href ? <a className={styles.link} href={entry.href}>{entry.value}</a> : entry.value}</dd>
        </div>
      ))}
    </dl>
  );
}
