import {describe, expect, it} from "vitest";
import list from "./dates.examples.json";
import {clock, dateTime, dayKey, dayOfMonth, hourOfDay, isTimeZone, longDate, longMonth, longWeekday, monthDay, monthDayLong,
  monthDayTime, monthDayYear, monthYear, monthYearLong, pastDate, shortMonth, shortWeekday, time, timeSpan, weekdayDayMonth,
  weekdayDayMonthTime, weekdayIndex, zoneLabel} from "./dates";

const writers = {clock, dateTime, longDate, longMonth, longWeekday, monthDay, monthDayLong, monthDayTime, monthDayYear,
  shortMonth, shortWeekday, time, weekdayDayMonth};
type Writer = keyof typeof writers;

describe("the list of dates the apps and the website share", () => {
  for (const {at, ...written} of list.examples) {
    it(`writes ${written.dateTime} each way`, () => {
      expect(Object.keys(written).sort()).toEqual(Object.keys(writers).sort());
      for (const [name, text] of Object.entries(written)) {
        expect(writers[name as Writer](`${at}Z`, "UTC"), name).toBe(text);
      }
    });
  }
});

describe("the list of spans the apps and the website share", () => {
  for (const {start, end, written} of list.spans) {
    it(`writes ${written}`, () => {
      expect(timeSpan(`${start}Z`, `${end}Z`, "UTC")).toBe(written);
    });
  }
});

describe("whose clock a date is read on", () => {
  // 1:30 in the morning in Mumbai is still the evening before in London and New York.
  const at = "2026-12-12T20:00:00Z";

  it("reads the date, the weekday and the hour in the zone it is given", () => {
    expect(weekdayDayMonth(at, "Asia/Kolkata")).toBe("Sun 13 Dec");
    expect(monthDayTime(at, "Asia/Kolkata")).toBe("13 Dec, 1:30 AM");
    expect(monthDayTime(at, "America/New_York")).toBe("12 Dec, 3:00 PM");
    expect(dayKey(at, "Asia/Kolkata")).toBe("2026-12-13");
    expect(dayKey(at, "Europe/London")).toBe("2026-12-12");
    expect(weekdayIndex(at, "Asia/Kolkata")).toBe(0);
    expect(hourOfDay("2026-12-12T18:30:00Z", "Asia/Kolkata")).toBe(0);
  });

  it("takes a Date, milliseconds or text", () => {
    expect([new Date(at), Date.parse(at), at].map((moment) => time(moment, "UTC"))).toEqual(["8:00 PM", "8:00 PM", "8:00 PM"]);
  });

  it("knows a zone from a word that isn't one", () => {
    expect(isTimeZone("Asia/Kolkata")).toBe(true);
    expect(isTimeZone("Nowhere/Special")).toBe(false);
    expect(isTimeZone("")).toBe(false);
  });
});

it("adds the year to a past date only when it was another year", () => {
  expect(pastDate("2026-12-12T12:00:00Z", "UTC", "2026-12-30T00:00:00Z")).toBe("12 Dec");
  expect(pastDate("2025-12-12T12:00:00Z", "UTC", "2026-12-30T00:00:00Z")).toBe("12 Dec 2025");
});

it("writes the forms only the website needs", () => {
  const at = "2026-12-12T13:00:00Z";
  expect(weekdayDayMonthTime(at, "Asia/Kolkata")).toBe("Sat 12 Dec, 6:30 PM");
  expect(dayOfMonth(at, "Asia/Kolkata")).toBe("12");
  expect(monthYear(at, "UTC")).toBe("Dec 2026");
  expect(monthYearLong(at, "UTC")).toBe("December 2026");
  expect(zoneLabel(at, "Asia/Kolkata")).toBe("GMT+5:30");
});
