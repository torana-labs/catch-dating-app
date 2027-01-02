/**
 * A date as the apps write it, day first: "Sat 12 Dec", "12 Dec 2026",
 * "Sat 12 Dec, 6:30 PM". Throws for a time zone Intl doesn't know.
 */
export function dayFirst(millis: number, timeZone: string, show: {
  weekday?: boolean; year?: boolean; time?: boolean; zone?: boolean;
} = {}): string {
  const at = Object.fromEntries(new Intl.DateTimeFormat("en-US", {timeZone,
    weekday: "short", day: "numeric", month: "short", year: "numeric",
    hour: "numeric", minute: "2-digit", timeZoneName: "short"})
    .formatToParts(millis).map(({type, value}) => [type, value]));
  const date = [show.weekday && at.weekday, at.day, at.month,
    show.year && at.year].filter(Boolean).join(" ");
  if (!show.time) return date;
  return `${date}, ${at.hour}:${at.minute} ${at.dayPeriod}${
    show.zone ? ` ${at.timeZoneName}` : ""}`;
}
