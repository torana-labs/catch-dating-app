import {brand} from "../../../content/brand";

/** An event as a guest's calendar holds it. */
export interface CalendarEvent {
  eventId: string;
  title: string;
  startMillis: number;
  endMillis: number | null;
  location: string | null;
  /** Where the event is, for writing its times; a booking alone does not say. */
  timeZone?: string | null;
}

// RFC 5545 as the programme feed writes it (functions/src/domain/programmes/programSchedule/icsFeed.ts):
// UTC times, escaped text and lines folded at 75 octets.
const utc = (millis: number) => `${new Date(millis).toISOString().slice(0, 19).replace(/[-:]/gu, "")}Z`;
const escaped = (value: string) => value.replace(/\\/gu, "\\\\").replace(/;/gu, "\\;").replace(/,/gu, "\\,").replace(/\r\n|[\r\n]/gu, "\\n");

function folded(line: string): string {
  const encoder = new TextEncoder();
  const parts: string[] = [];
  let part = "";
  let octets = 0;
  for (const character of line) {
    const size = encoder.encode(character).length;
    // A continuation line starts with one space, which counts.
    if (octets + size > 75) {
      parts.push(part);
      part = "";
      octets = 1;
    }
    part += character;
    octets += size;
  }
  return [...parts, part].join("\r\n ");
}

/** The event as an .ics file's text. An event with no known end is a start time alone. */
export function eventCalendarFile(event: CalendarEvent, nowMillis: number): string {
  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    `PRODID:-//${brand.name}//Event//EN`,
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "BEGIN:VEVENT",
    `UID:${event.eventId}@${brand.web.domain}`,
    `DTSTAMP:${utc(nowMillis)}`,
    `DTSTART:${utc(event.startMillis)}`,
    ...(event.endMillis !== null && event.endMillis > event.startMillis ? [`DTEND:${utc(event.endMillis)}`] : []),
    `SUMMARY:${escaped(event.title)}`,
    ...(event.location ? [`LOCATION:${escaped(event.location)}`] : []),
    `URL:${brand.web.origin}/events/${encodeURIComponent(event.eventId)}/`,
    "END:VEVENT",
    "END:VCALENDAR",
  ];
  return `${lines.map(folded).join("\r\n")}\r\n`;
}

/** Hands the browser the event's calendar file, which a phone opens in its calendar. */
export function saveEventToCalendar(event: CalendarEvent): void {
  const url = URL.createObjectURL(new Blob([eventCalendarFile(event, Date.now())], {type: "text/calendar;charset=utf-8"}));
  const link = document.createElement("a");
  link.href = url;
  link.download = "event.ics";
  link.click();
  // Some phones read the file after the click returns.
  setTimeout(() => URL.revokeObjectURL(url), 60_000);
}
