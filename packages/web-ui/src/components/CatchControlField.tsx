"use client";

import {useId, type ReactNode} from "react";
import styles from "./CatchField.module.css";

export interface CatchControlFieldProps {
  label: string;
  help?: string | null;
  /** Replaces the help and marks the field wrong. */
  error?: string | null;
  /** Says beside the label that the answer may be left out. */
  optional?: boolean;
  /** What the control says now, at the label's end, such as a slider's "20%". */
  value?: string;
  /** The control; it names itself with the label's id, or a label of its own. */
  children: ReactNode | ((labelId: string) => ReactNode);
}

/**
 * Flutter's CatchControlField on the web: a field around a control with a shape of its own, such as chips, stars or a
 * slider. The label over it and the help or error under it stand where a text field has them, so all fields of a form
 * line up. A value picked elsewhere is a CatchField.
 */
export function CatchControlField({label, help, error, optional = false, value, children}: CatchControlFieldProps) {
  const labelId = useId();
  const problem = error?.trim() || null;
  const support = problem ?? (help?.trim() || null);
  return (
    <div className={styles.field} data-field="" data-recipe="control" data-status={problem ? "error" : undefined}>
      <span className={styles.controlHead}>
        <span className={styles.caption}>
          <span id={labelId}>{label}</span>
          {optional ? <span className={styles.optional}>Optional</span> : null}
        </span>
        {value === undefined ? null : <span aria-hidden="true" className={styles.controlValue}>{value}</span>}
      </span>
      {typeof children === "function" ? children(labelId) : children}
      {support ? (
        <div className={styles.support}>
          <p className={styles.supportText} data-tone={problem ? "danger" : "neutral"} role={problem ? "alert" : undefined}>{support}</p>
        </div>
      ) : null}
    </div>
  );
}
