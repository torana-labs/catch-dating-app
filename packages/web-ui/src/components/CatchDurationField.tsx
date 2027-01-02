import {CatchField} from "./CatchField";
import {typedFieldProps, type CatchTypedFieldProps} from "./catchTypedField";

const inDay = 24 * 60;
const counted = (count: number, one: string) => `${count} ${one}${count === 1 ? "" : "s"}`;

/** A length of time as people say it, in the apps' words: "90 min", "2 hours", "3 h 15 min", "1 day". */
export function durationText(minutes: number): string {
  if (minutes > 0 && minutes % inDay === 0) return counted(minutes / inDay, "day");
  if (minutes > 0 && minutes % 60 === 0) return counted(minutes / 60, "hour");
  if (minutes > 120) return `${Math.floor(minutes / 60)} h ${minutes % 60} min`;
  return `${minutes} min`;
}

export interface CatchDurationFieldProps extends CatchTypedFieldProps {
  minutes: number | null;
  /** The lengths to pick from, in minutes. */
  steps: readonly number[];
  /** What no time at all is called, such as "None"; with it, 0 is one of the steps. */
  zero?: string;
  /** Null locks the field. */
  onChanged: ((minutes: number) => void) | null;
}

/**
 * Flutter's CatchDurationField on the web: a length of time people pick from steps that make sense for it, each said in
 * the largest unit that fits it whole. So the label names the thing, such as "Length", and never a unit. A saved length
 * that is not one of the steps keeps its place among them.
 */
export function CatchDurationField({minutes, steps, zero, onChanged, ...field}: CatchDurationFieldProps) {
  const lengths = [...new Set([...(zero === undefined ? [] : [0]), ...steps, ...(minutes === null ? [] : [minutes])])].sort((left, right) => left - right);
  return <CatchField<number> {...typedFieldProps(field)} inputMode={onChanged === null ? "inactive" : "editable"}
    itemLabelBuilder={(length) => length === 0 && zero !== undefined ? zero : durationText(length)} itemValueBuilder={String} onChanged={(next) => {if (next !== null) onChanged?.(next);}}
    recipe="select" value={minutes} values={lengths} />;
}
