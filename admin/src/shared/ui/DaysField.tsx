import {CatchDurationField, type CatchDurationFieldProps} from "@catch/web-ui";

const minutesInDay = 24 * 60;

/** A length of time the server keeps in whole days. */
export function DaysField({days, steps, onChanged, ...field}: Omit<CatchDurationFieldProps, "minutes" | "onChanged"> & {
  days: number | null; onChanged: ((days: number) => void) | null;
}) {
  return <CatchDurationField {...field} minutes={days === null ? null : days * minutesInDay} steps={steps.map((step) => step * minutesInDay)}
    onChanged={onChanged === null ? null : (minutes) => onChanged(minutes / minutesInDay)} />;
}
