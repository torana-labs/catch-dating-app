import {monthDay, weekdayDayMonthTime} from "@catch/web-data/dates";

/**
 * Dates as the Admin records show them: "Sat 2 Nov, 6:00 PM" for an event,
 * "31 Oct" for when something was listed, and the same in a journey step.
 * Catch runs in India for now, so records read in India time.
 */
const recordsTimeZone = "Asia/Kolkata";

function parse(iso: string | null | undefined): Date | null {
  if (!iso) return null;
  const date = new Date(iso);
  return Number.isNaN(date.getTime()) ? null : date;
}

/** "Sat 2 Nov, 6:00 PM", or an em dash when the time is unknown. */
export function eventWhenLabel(iso: string | null | undefined): string {
  const date = parse(iso);
  return date ? weekdayDayMonthTime(date, recordsTimeZone) : "—";
}

/** "31 Oct". */
export function shortDateLabel(iso: string | null | undefined): string {
  const date = parse(iso);
  return date ? monthDay(date, recordsTimeZone) : "—";
}

/** "Mon 28 Oct, 9:41 PM", for a journey step. */
export function stepTimeLabel(iso: string | null | undefined): string {
  const date = parse(iso);
  return date ? weekdayDayMonthTime(date, recordsTimeZone) : "";
}
