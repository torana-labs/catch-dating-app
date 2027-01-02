import type {CatchDurationFieldProps} from "@catch/web-ui";

const minutesInDay = 24 * 60;

/** CatchDurationField's minutes, steps and onChanged for a length the server keeps in whole days; spread it onto the field. */
export function inDays({days, steps, onChanged}: {
  days: number | null; steps: readonly number[]; onChanged: ((days: number) => void) | null;
}): Pick<CatchDurationFieldProps, "minutes" | "steps" | "onChanged"> {
  return {
    minutes: days === null ? null : days * minutesInDay,
    steps: steps.map((step) => step * minutesInDay),
    onChanged: onChanged === null ? null : (minutes) => onChanged(minutes / minutesInDay),
  };
}
