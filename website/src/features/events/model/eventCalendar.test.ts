import {expect, it} from "vitest";
import {brand} from "../../../content/brand";
import {eventCalendarFile} from "./eventCalendar";

// Every character RFC 5545 asks to escape.
const awkward = "Quiz, snacks; and \\ more";
const event = {eventId: "event-1", title: awkward, startMillis: Date.UTC(2026, 10, 21, 14, 30),
  endMillis: Date.UTC(2026, 10, 21, 17), location: "The Courtyard, Bandra West"};
const now = Date.UTC(2026, 10, 1);

it("writes the event's name, UTC times and place", () => {
  const file = eventCalendarFile(event, now);
  expect(file.startsWith("BEGIN:VCALENDAR\r\n")).toBe(true);
  expect(file.endsWith("END:VCALENDAR\r\n")).toBe(true);
  for (const line of ["DTSTART:20261121T143000Z", "DTEND:20261121T170000Z", "SUMMARY:Quiz\\, snacks\\; and \\\\ more",
    "LOCATION:The Courtyard\\, Bandra West", `UID:event-1@${brand.web.domain}`]) expect(file.split("\r\n")).toContain(line);
});

it("leaves out an end or a place it does not know", () => {
  const file = eventCalendarFile({...event, endMillis: null, location: null}, now);
  expect(file).not.toContain("DTEND");
  expect(file).not.toContain("LOCATION");
});

it("folds long lines at 75 octets without splitting a character, and unfolds to the same text", () => {
  const title = "नमस्ते quiz night ".repeat(12).trim();
  const file = eventCalendarFile({...event, title}, now);
  for (const line of file.split("\r\n")) expect(new TextEncoder().encode(line).length).toBeLessThanOrEqual(75);
  expect(file.replace(/\r\n /gu, "")).toContain(`SUMMARY:${title}`);
});
