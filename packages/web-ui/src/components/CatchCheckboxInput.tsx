"use client";
import {useId} from "react";
import {CatchText} from "./CatchText";
import styles from "./CatchCheckboxInput.module.css";

/** One acknowledgement/checklist value; settings retain CatchToggleInput. */
export interface CatchCheckboxInputProps {
  value: boolean;
  onChanged: ((value: boolean) => void) | null;
  label: string;
  description?: string;
  /** What a screen reader says where the label leans on words beside it. */
  semanticLabel?: string;
}
export function CatchCheckboxInput({value, onChanged, label, description, semanticLabel}: CatchCheckboxInputProps) {
  const labelId = useId();
  const descriptionId = useId();
  return <label className={styles.field} data-described={description !== undefined || undefined} data-disabled={onChanged === null || undefined}>
    <input className={styles.checkbox} type="checkbox" checked={value}
      // The browser greys a box that is off limits, so a ticked one only says so.
      disabled={onChanged === null && !value} aria-disabled={onChanged === null || undefined}
      aria-label={semanticLabel}
      // The description is read after the name, not as part of it.
      aria-labelledby={semanticLabel === undefined ? labelId : undefined}
      aria-describedby={description === undefined ? undefined : descriptionId}
      onChange={(event) => onChanged?.(event.currentTarget.checked)} />
    <span className={styles.copy}>
      <CatchText as="span" id={labelId} variant="body-small" tone="primary">{label}</CatchText>
      {description === undefined ? null : <CatchText id={descriptionId} tone="secondary" variant="body-meta">{description}</CatchText>}
    </span>
  </label>;
}
