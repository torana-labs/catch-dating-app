/** A moment, as a Date, milliseconds or an ISO string. */
export type Moment = Date | number | string;

/**
 * Whose clock a date is read on: an IANA time zone such as "Asia/Kolkata", or
 * `readerTimeZone`. Every function takes one, so a page always says which.
 */
export type TimeZone = string | null | undefined;

/** The clock of whoever reads the page. A server has its own, so use it only for what a browser writes. */
export const readerTimeZone: TimeZone = undefined;

interface DateParts {
  readonly year: string;
  /** 1 to 12. */
  readonly month: number;
  readonly monthName: string;
  readonly day: number;
  readonly weekdayName: string;
  readonly hour24: number;
  readonly minute: string;
}

const formats = new Map<string, Intl.DateTimeFormat>();

function formatIn(timeZone: TimeZone): Intl.DateTimeFormat {
  const key = timeZone ?? "";
  let format = formats.get(key);
  if (!format) {
    format = new Intl.DateTimeFormat("en-US", {
      timeZone: timeZone ?? undefined, hourCycle: "h23", year: "numeric", month: "long", day: "numeric",
      weekday: "long", hour: "2-digit", minute: "2-digit",
    });
    // The reader can change zone while a page is open, so only named zones are kept.
    if (key) formats.set(key, format);
  }
  return format;
}

const monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
  "November", "December"];
const weekdayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

/**
 * The date's parts, put together here and not by the browser: servers and
 * browsers differ in their commas, their spaces and "Sep" or "Sept".
 * Throws a RangeError for a moment or a zone that isn't one.
 */
function partsOf(at: Moment, timeZone: TimeZone): DateParts {
  const parts: Partial<Record<Intl.DateTimeFormatPartTypes, string>> = {};
  for (const part of formatIn(timeZone).formatToParts(new Date(at))) parts[part.type] = part.value;
  const monthName = parts.month ?? "";
  return {
    year: parts.year ?? "", month: monthNames.indexOf(monthName) + 1, monthName, day: Number(parts.day),
    weekdayName: parts.weekday ?? "", hour24: Number(parts.hour) % 24, minute: parts.minute ?? "",
  };
}

const short = (name: string): string => name.slice(0, 3);
const clockOf = ({hour24, minute}: DateParts): string => `${hour24 % 12 || 12}:${minute}`;
const timeOf = (parts: DateParts): string => `${clockOf(parts)} ${parts.hour24 < 12 ? "AM" : "PM"}`;
const monthDayOf = ({day, monthName}: DateParts): string => `${day} ${short(monthName)}`;

/**
 * The ways the website writes a date or a time: day first, the month as a
 * word, no comma after the weekday. The names and the results are the apps'
 * (`AppTimeFormatters`); `dates.examples.json` holds both to one list.
 */

/** Dec */
export const shortMonth = (at: Moment, timeZone: TimeZone): string => short(partsOf(at, timeZone).monthName);

/** December */
export const longMonth = (at: Moment, timeZone: TimeZone): string => partsOf(at, timeZone).monthName;

/** Sat */
export const shortWeekday = (at: Moment, timeZone: TimeZone): string => short(partsOf(at, timeZone).weekdayName);

/** Saturday */
export const longWeekday = (at: Moment, timeZone: TimeZone): string => partsOf(at, timeZone).weekdayName;

/** Sat 12 Dec */
export function weekdayDayMonth(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${short(parts.weekdayName)} ${monthDayOf(parts)}`;
}

/** Saturday 12 Dec */
export function longDate(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${parts.weekdayName} ${monthDayOf(parts)}`;
}

/** 12 Dec */
export const monthDay = (at: Moment, timeZone: TimeZone): string => monthDayOf(partsOf(at, timeZone));

/** 12 December */
export function monthDayLong(at: Moment, timeZone: TimeZone): string {
  const {day, monthName} = partsOf(at, timeZone);
  return `${day} ${monthName}`;
}

/** 12 Dec, 6:30 PM */
export function monthDayTime(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${monthDayOf(parts)}, ${timeOf(parts)}`;
}

/** 12 Dec 2026 */
export function monthDayYear(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${monthDayOf(parts)} ${parts.year}`;
}

/** 12 Dec, and 12 Dec 2025 once that was another year. */
export function pastDate(at: Moment, timeZone: TimeZone, now: Moment = Date.now()): string {
  return partsOf(at, timeZone).year === partsOf(now, timeZone).year ? monthDay(at, timeZone) : monthDayYear(at, timeZone);
}

/** 6:30 PM */
export const time = (at: Moment, timeZone: TimeZone): string => timeOf(partsOf(at, timeZone));

/** 6:30, where the line says AM or PM once. */
export const clock = (at: Moment, timeZone: TimeZone): string => clockOf(partsOf(at, timeZone));

/**
 * 9:00 to 9:20 AM, 8:00 PM to 1:00 AM, and 9:00 AM to Sun 13 Dec, 8:00 AM. The
 * end names its day, except a night that ends by 6:00 AM the next morning and
 * lasts less than 12 hours.
 */
export function timeSpan(start: Moment, end: Moment, timeZone: TimeZone): string {
  const clockMillis = (at: Moment) => {
    const {year, month, day, hour24, minute} = partsOf(at, timeZone);
    return Date.UTC(Number(year), month - 1, day, hour24, Number(minute));
  };
  const hour = 3_600_000;
  const from = clockMillis(start);
  const to = clockMillis(end);
  const midnight = (Math.floor(from / (24 * hour)) + 1) * 24 * hour;
  if (to >= midnight && (to > midnight + 6 * hour || to - from >= 12 * hour)) {
    return `${time(start, timeZone)} to ${weekdayDayMonthTime(end, timeZone)}`;
  }
  const sameHalf = to < midnight && hourOfDay(start, timeZone) < 12 === hourOfDay(end, timeZone) < 12;
  return `${sameHalf ? clock(start, timeZone) : time(start, timeZone)} to ${time(end, timeZone)}`;
}

/** 12 Dec 2026 · 6:30 PM */
export function dateTime(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${monthDayOf(parts)} ${parts.year} · ${timeOf(parts)}`;
}

// Forms the website needs and the apps put together where they use them.

/** Sat 12 Dec, 6:30 PM */
export function weekdayDayMonthTime(at: Moment, timeZone: TimeZone): string {
  const parts = partsOf(at, timeZone);
  return `${short(parts.weekdayName)} ${monthDayOf(parts)}, ${timeOf(parts)}`;
}

/** 12, for a date square. */
export const dayOfMonth = (at: Moment, timeZone: TimeZone): string => String(partsOf(at, timeZone).day);

/** Dec 2026 */
export function monthYear(at: Moment, timeZone: TimeZone): string {
  const {monthName, year} = partsOf(at, timeZone);
  return `${short(monthName)} ${year}`;
}

/** December 2026 */
export function monthYearLong(at: Moment, timeZone: TimeZone): string {
  const {monthName, year} = partsOf(at, timeZone);
  return `${monthName} ${year}`;
}

/** GMT+5:30, for a person who may be somewhere else. */
export const zoneLabel = (at: Moment, timeZone: string): string =>
  new Intl.DateTimeFormat("en-US", {timeZone, timeZoneName: "shortOffset"}).formatToParts(new Date(at))
    .find((part) => part.type === "timeZoneName")?.value ?? "";

// What pages work out with a date, and nobody reads.

/** The calendar day in a zone, as 2026-12-12: what days are compared and sorted by. */
export function dayKey(at: Moment, timeZone: TimeZone): string {
  const {year, month, day} = partsOf(at, timeZone);
  return `${year.padStart(4, "0")}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

/** The weekday in a zone, 0 for Sunday. */
export const weekdayIndex = (at: Moment, timeZone: TimeZone): number =>
  weekdayNames.indexOf(partsOf(at, timeZone).weekdayName);

/** The hour in a zone, 0 to 23. */
export const hourOfDay = (at: Moment, timeZone: TimeZone): number => partsOf(at, timeZone).hour24;

/** Whether this browser or server knows the zone. */
export function isTimeZone(timeZone: string): boolean {
  try {
    return formatIn(timeZone) !== null && timeZone !== "";
  } catch {
    return false;
  }
}

/** The reader's own zone by name, or null when the browser does not say. */
export function readerTimeZoneName(): string | null {
  try {
    return new Intl.DateTimeFormat().resolvedOptions().timeZone || null;
  } catch {
    return null;
  }
}
