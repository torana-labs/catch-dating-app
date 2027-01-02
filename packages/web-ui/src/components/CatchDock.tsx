import {useId, type ReactNode} from "react";
import {CatchButton} from "./CatchButton";
import styles from "./CatchDock.module.css";

/** The utility dock: persistent controls the caller arranges. */
export interface CatchDockUtilityProps {
  recipe?: "utility";
  children: ReactNode;
}

export interface CatchDockPaneAction {
  label: string;
  /** Null disables the action. */
  onPressed: (() => void) | null;
  isLoading?: boolean;
}

/**
 * `CatchDock.pane`: the decision bar at the foot of a detail pane (a review, a claim, a report).
 * It stays in view while the pane scrolls.
 */
export interface CatchDockPaneProps {
  recipe: "pane";
  primary: CatchDockPaneAction;
  secondary?: CatchDockPaneAction;
  /** The refusing action (Reject, Decline), drawn as a quiet danger button before the secondary. */
  danger?: CatchDockPaneAction;
  /** A one-line note field above the actions ("Why? Only your team sees this"). */
  note?: {label: string; placeholder?: string; value: string; onChanged: (value: string) => void; required?: boolean};
  /** What happens after the decision ("Then: Harbor Social · 3 left"). */
  next?: ReactNode;
}

export type CatchDockProps = CatchDockPaneProps | CatchDockUtilityProps;

/**
 * Flutter's CatchDock on the web: a persistent control surface on anchored
 * chrome. The utility recipe holds the caller's controls above a hairline;
 * the pane recipe is a detail pane's decision bar. The caller places the dock.
 */
export function CatchDock(props: CatchDockProps) {
  if (props.recipe === "pane") return <PaneDock {...props} />;
  return <div className={styles.dock} data-recipe="utility">{props.children}</div>;
}

function PaneDock({primary, secondary, danger, note, next}: CatchDockPaneProps) {
  const noteId = useId();
  return (
    <div className={styles.dock} data-recipe="pane">
      {note ? (
        <label className={styles.note} htmlFor={noteId}>
          <span className={styles.noteLabel}>{note.label}</span>
          <input
            className={styles.noteInput}
            id={noteId}
            onChange={(event) => note.onChanged(event.currentTarget.value)}
            placeholder={note.placeholder}
            required={note.required}
            type="text"
            value={note.value}
          />
        </label>
      ) : null}
      {next ? <p className={styles.next}>{next}</p> : null}
      <div className={styles.paneRow}>
        <span className={styles.paneActions}>
          {danger ? (
            <CatchButton label={danger.label} onPressed={danger.isLoading ? null : danger.onPressed} recipe="text" tone="danger" />
          ) : null}
          {secondary ? (
            <CatchButton label={secondary.label} onPressed={secondary.onPressed} status={secondary.isLoading ? "loading" : "idle"} variant="secondary" />
          ) : null}
          <CatchButton label={primary.label} onPressed={primary.onPressed} status={primary.isLoading ? "loading" : "idle"} />
        </span>
      </div>
    </div>
  );
}
