import type {
  GetOrganizerMessageChargesCallablePayload,
  GetOrganizerMessageChargesCallableResponse,
} from "./contracts";

/**
 * What the organizer's WhatsApp messages from the platform's number cost
 * over a cycle or any dates, from getOrganizerMessageCharges. Every day is a
 * day in India, as on the bills.
 */
export type MessageCharges = GetOrganizerMessageChargesCallableResponse;
export type ChargePeriod = GetOrganizerMessageChargesCallablePayload["period"];
export const chargePeriods: readonly ChargePeriod[] = ["current", "last", "dates"];

const dayMillis = 24 * 60 * 60 * 1000;
const indiaOffset = "+05:30";
const longestRangeDays = 366;
/** Message charges alone are billed only from this much; the bill run holds the same rule. */
export const messagesAloneMinimumMinor = 10_000;

/** Calendar dates as a date field holds them, YYYY-MM-DD; both days are included. */
export interface ChargeDates {
  from: string;
  to: string;
}

const dayStart = (date: string): number => Date.parse(`${date}T00:00:00${indiaOffset}`);

/** The day in India an instant falls in, as a date field holds it. */
export function dateValue(atMillis: number): string {
  return new Date(atMillis + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/** The last 30 days, today included. */
export function recentDates(nowMillis: number): ChargeDates {
  return {from: dateValue(nowMillis - 29 * dayMillis), to: dateValue(nowMillis)};
}

/** The request for a period, or null while the chosen dates are not a range. */
export function chargesRequest(organizerId: string, period: ChargePeriod,
  dates: ChargeDates): GetOrganizerMessageChargesCallablePayload | null {
  if (period !== "dates") return {organizerId, period};
  const fromMillis = dayStart(dates.from);
  const toMillis = dayStart(dates.to) + dayMillis;
  // Written so that a date still being typed (NaN) fails it.
  if (!(toMillis > fromMillis && toMillis - fromMillis <= longestRangeDays * dayMillis)) return null;
  return {organizerId, period, fromMillis, toMillis};
}

const isAmount = (value: unknown): boolean =>
  typeof value === "number" && Number.isSafeInteger(value) && value >= 0;

/** The reply, or null when it is not one this page can show. */
export function parseMessageCharges(value: unknown): MessageCharges | null {
  const raw = value as MessageCharges | null;
  const rows = [raw?.byKind, raw?.byEvent, raw?.byDay];
  if (!raw || !isAmount(raw.count) || !isAmount(raw.amountMinor) ||
      !rows.every((list) => Array.isArray(list) && list.every((row) => isAmount(row?.count) && isAmount(row?.amountMinor)))) {
    return null;
  }
  return raw;
}

/** The price of one message: ₹0.115. */
export function messageRate(micros: number): string {
  return `₹${(micros / 1_000_000).toLocaleString("en-IN", {minimumFractionDigits: 2, maximumFractionDigits: 6})}`;
}

const barDay = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", timeZone: "Asia/Kolkata"});
const mostBars = 6;

/**
 * Messages over the period in at most six bars, so the numbers can be read
 * on a phone: a bar a day for up to six days, and longer equal spans after
 * that. A bar carries its first day.
 */
export function chargeBars(charges: MessageCharges): {label: string; value: number}[] {
  const {fromMillis, toMillis, byDay} = charges;
  if (fromMillis === null || toMillis === null || byDay.length === 0) return [];
  const first = dayStart(dateValue(fromMillis));
  const days = Math.max(1, Math.ceil((toMillis - first) / dayMillis));
  const span = Math.ceil(days / mostBars) * dayMillis;
  const bars = Array.from({length: Math.ceil(days * dayMillis / span)}, (_, index) =>
    ({label: barDay.format(first + index * span), value: 0}));
  for (const row of byDay) {
    const bar = bars[Math.floor((dayStart(row.day) - first) / span)];
    if (bar) bar.value += row.count;
  }
  return bars;
}
