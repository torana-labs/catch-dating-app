const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const IST_OFFSET = 5.5 * HOUR;
const OPEN = 9 * HOUR;
const CLOSE = 18 * HOUR;

/** The working day a moment falls in, as local (IST) milliseconds; closed on Sundays. */
function workingDay(local: number): {midnight: number; open: number; close: number} {
  const midnight = Math.floor(local / DAY) * DAY;
  const sunday = new Date(midnight).getUTCDay() === 0;
  return {midnight, open: midnight + OPEN, close: midnight + (sunday ? OPEN : CLOSE)};
}

/**
 * When staff owe a lead its first reply. Approved 21 Oct 2026: nine working
 * hours, Mon-Sat 09:00-18:00 IST. Sundays alone are excluded; holidays are
 * ordinary working days. The input is the accepted receipt time.
 */
export function hostResponseDueAt(acceptedAt: number): number | null {
  // Modern application timestamps; reserve headroom for date arithmetic.
  if (!Number.isSafeInteger(acceptedAt) || acceptedAt < 0 || acceptedAt > 8.64e15 - 8 * DAY) return null;
  let local = acceptedAt + IST_OFFSET;
  let remaining = CLOSE - OPEN;
  // At most two working days plus Sunday are needed for this fixed target.
  for (let days = 0; days < 4; days++) {
    const day = workingDay(local);
    const start = Math.max(local, day.open);
    if (start < day.close) {
      const available = day.close - start;
      if (remaining <= available) return start + remaining - IST_OFFSET;
      remaining -= available;
    }
    local = day.midnight + DAY;
  }
  return null;
}

/** Working time between two moments, in whole minutes, by the same clock as the deadline. */
export function workingMinutesBetween(from: number, to: number): number {
  let local = from + IST_OFFSET;
  const end = to + IST_OFFSET;
  let total = 0;
  while (local < end) {
    const day = workingDay(local);
    total += Math.max(0, Math.min(end, day.close) - Math.max(local, day.open));
    local = day.midnight + DAY;
  }
  return Math.round(total / 60_000);
}

/** The middle value, or null for none; an even count takes the mean of the middle two. */
export function median(values: readonly number[]): number | null {
  if (!values.length) return null;
  const sorted = [...values].sort((left, right) => left - right);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : Math.round((sorted[middle - 1] + sorted[middle]) / 2);
}
