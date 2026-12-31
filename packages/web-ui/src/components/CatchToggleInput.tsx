"use client";

import styles from "./CatchToggleInput.module.css";

export interface CatchToggleInputProps {
  value: boolean;
  onChanged: ((value: boolean) => void) | null;
  semanticLabel?: string;
  /** Web only: lets a visible label name the switch (CatchField's toggle recipe). */
  id?: string;
  /** Web only: the ids of the text that describes the switch. */
  describedBy?: string;
}
/** Turns one setting on or off, at once. Consent and checklist items use CatchCheckboxInput. */
export function CatchToggleInput({value, onChanged, semanticLabel, id, describedBy}: CatchToggleInputProps) {
  return <button className={styles.control} type="button" role="switch" id={id}
    aria-checked={value} aria-label={semanticLabel} aria-describedby={describedBy} disabled={onChanged === null}
    onClick={() => onChanged?.(!value)}>
    <span className={styles.track} aria-hidden="true"><span className={styles.knob} /></span>
  </button>;
}
