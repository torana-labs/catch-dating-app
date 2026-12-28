import {parsePhoneNumberFromString} from "libphonenumber-js/mobile";
import {canonicalMarkets, marketForIdOrAlias} from
  "../locations/marketConfig";
import {messageRules, type MessageType} from "./messageTypes";

/**
 * When a message that can wait is held, and how many one person gets in a
 * day. An event, program or organizer document may set its own timezone,
 * messagingQuietHours and messagingDailyCap; these are the defaults.
 */

export interface QuietHours {
  /** Local minute of the day when sending pauses (21:00 = 1260). */
  startMinute: number;
  /** Local minute when it resumes (08:00 = 480); it may be the next day. */
  endMinute: number;
}

export interface SendingLimits {
  readonly timeZone: string;
  readonly quietHours: QuietHours;
  /** Messages one person may get in a local day; 0 means no limit. */
  readonly dailyLimit: number;
}

const DEFAULT_LIMITS: SendingLimits = {
  timeZone: "Asia/Kolkata",
  quietHours: {startMinute: 21 * 60, endMinute: 8 * 60},
  dailyLimit: 4,
};

const STEP_MILLIS = 15 * 60_000;
const DAY_MILLIS = 24 * 60 * 60_000;

/**
 * The limits an event, program or organizer document sets.
 * @param {Record<string, unknown> | undefined} data The document.
 * @return {SendingLimits} Its limits, with defaults for what it leaves out.
 */
export function sendingLimits(data: Record<string, unknown> | undefined):
  SendingLimits {
  const hours = data?.messagingQuietHours as Partial<QuietHours> | null |
    undefined;
  const limit = data?.messagingDailyCap;
  const zone = data?.timezone;
  return {
    timeZone: typeof zone === "string" && zone.length > 0 ? zone :
      DEFAULT_LIMITS.timeZone,
    quietHours: Number.isSafeInteger(hours?.startMinute) &&
      Number.isSafeInteger(hours?.endMinute) ?
      {startMinute: hours!.startMinute!, endMinute: hours!.endMinute!} :
      DEFAULT_LIMITS.quietHours,
    dailyLimit: Number.isSafeInteger(limit) && (limit as number) >= 0 ?
      limit as number : DEFAULT_LIMITS.dailyLimit,
  };
}

/** Whether a local minute falls in the quiet hours. */
export function inQuietHours(quiet: QuietHours, minute: number): boolean {
  const {startMinute, endMinute} = quiet;
  if (startMinute === endMinute) return false;
  return startMinute < endMinute ?
    minute >= startMinute && minute < endMinute :
    // Past midnight: 21:00 to 08:00 is quiet from 21:00 on and until 08:00.
    minute >= startMinute || minute < endMinute;
}

/** Whether a person has had their day's messages. */
export function reachedDailyLimit(dailyLimit: number, sentToday: number):
  boolean {
  return dailyLimit > 0 && sentToday >= dailyLimit;
}

/**
 * When the quiet hours at a moment end, or null when it is not quiet.
 * @param {QuietHours | null} quiet The quiet hours, if any.
 * @param {string} timeZone The place's time zone.
 * @param {number} now The moment.
 * @return {number | null} A time to send, within fifteen minutes of the end.
 */
export function quietHoursEnd(quiet: QuietHours | null, timeZone: string,
  now: number): number | null {
  const isQuiet = (at: number) => quiet !== null &&
    inQuietHours(quiet, localMinute(at, timeZone));
  if (!isQuiet(now)) return null;
  for (let at = now + STEP_MILLIS; at <= now + DAY_MILLIS; at += STEP_MILLIS) {
    if (!isQuiet(at)) return at;
  }
  return now + DAY_MILLIS;
}

/**
 * When a kind of message may go to a person, or null for now. Their city
 * says what time it is for them, then their phone's country; where a country
 * has several time zones it must be morning in all of them.
 * @param {MessageType} type The kind of message.
 * @param {object} person Their home city, and their number if one is used.
 * @param {number} now The moment.
 * @return {number | null} The morning to wait for.
 */
export function quietUntil(type: MessageType,
  person: {city?: string | null; phoneE164?: string | null}, now: number):
  number | null {
  if (!messageRules[type].waitsAtNight) return null;
  const city = marketForIdOrAlias(person.city);
  const country = city || !person.phoneE164 ? undefined :
    parsePhoneNumberFromString(person.phoneE164)?.country;
  const zones = city ? [city.timeZone] : canonicalMarkets
    .filter((market) => market.countryIsoCode === country)
    .map((market) => market.timeZone);
  const ends = [...new Set(zones.length > 0 ? zones :
    [DEFAULT_LIMITS.timeZone])].map((zone) =>
    quietHoursEnd(DEFAULT_LIMITS.quietHours, zone, now) ?? 0);
  return Math.max(...ends) || null;
}

/** The minute of the day at a place. */
export function localMinute(at: number, timeZone: string): number {
  const part = localParts(at, timeZone);
  return Number(part("hour")) % 24 * 60 + Number(part("minute"));
}

/** The date at a place, as 2026-12-27. */
export function localDay(at: number, timeZone: string): string {
  const part = localParts(at, timeZone);
  return `${part("year")}-${part("month")}-${part("day")}`;
}

function localParts(at: number, timeZone: string) {
  const parts = new Intl.DateTimeFormat("en-US", {timeZone, hour12: false,
    year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit"}).formatToParts(new Date(at));
  return (type: Intl.DateTimeFormatPartTypes) =>
    parts.find((part) => part.type === type)?.value ?? "0";
}
