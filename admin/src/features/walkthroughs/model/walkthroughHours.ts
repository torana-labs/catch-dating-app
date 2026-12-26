import type {WalkthroughBooking, WalkthroughHours} from "../../../shared/api/walkthroughsApi";

export const weekdayLabels = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

const indiaOffset = 5.5 * 3_600_000;
const day = 86_400_000;

/** Today's date in India, the calendar the bookings are kept in. */
export function indiaDate(at: number): string {
  return new Date(at + indiaOffset).toISOString().slice(0, 10);
}

export function addDays(date: string, days: number): string {
  return new Date(Date.parse(`${date}T00:00:00.000Z`) + days * day).toISOString().slice(0, 10);
}

/** "120 minutes" as people say it: "2 hours", "1 day", "90 minutes". */
export function durationLabel(minutes: number): string {
  const unit = (count: number, name: string) => `${count} ${name}${count === 1 ? "" : "s"}`;
  if (minutes >= 1440 && minutes % 1440 === 0) return unit(minutes / 1440, "day");
  if (minutes >= 60 && minutes % 60 === 0) return unit(minutes / 60, "hour");
  return unit(minutes, "minute");
}

/** Half-hours from midnight to midnight, with any time already saved between them kept. */
export function timeChoices(saved: string, end: boolean): string[] {
  const times = Array.from({length: 48}, (_, index) =>
    `${String(Math.floor(index / 2)).padStart(2, "0")}:${index % 2 ? "30" : "00"}`);
  const all = end ? [...times.slice(1), "24:00"] : times;
  return all.includes(saved) ? all : [...all, saved].sort();
}

/** The choices for a number the server takes freely, with the saved one kept. */
export function withSaved(choices: readonly number[], saved: number): number[] {
  return choices.includes(saved) ? [...choices] : [...choices, saved].sort((left, right) => left - right);
}

/** What stops these hours from being saved, or null. The server checks the same things again. */
export function hoursProblem(hours: WalkthroughHours): string | null {
  if (hours.enabled && !hours.weeklyWindows.length) return "Add at least one set of hours, or turn booking off.";
  const minutes = (time: string) => Number(time.slice(0, 2)) * 60 + Number(time.slice(3));
  for (let weekday = 1; weekday <= 7; weekday += 1) {
    const windows = hours.weeklyWindows.filter((window) => window.weekday === weekday)
      .sort((left, right) => left.start.localeCompare(right.start));
    for (const [index, window] of windows.entries()) {
      const name = weekdayLabels[weekday - 1];
      if (minutes(window.end) <= minutes(window.start)) return `${name}: the hours must end after they start.`;
      if (minutes(window.end) - minutes(window.start) < hours.slotMinutes) return `${name}: the hours are shorter than one walkthrough.`;
      const next = windows[index + 1];
      if (next && minutes(next.start) < minutes(window.end)) return `${name}: two sets of hours overlap.`;
    }
  }
  return null;
}

export type WalkthroughState = {label: string; tone: "warning" | "success" | "neutral"};

export function walkthroughState(booking: WalkthroughBooking): WalkthroughState {
  if (booking.status === "cancelled") return {label: "Cancelled", tone: "neutral"};
  return booking.confirmed ? {label: "Confirmed", tone: "success"} : {label: "To confirm", tone: "warning"};
}
