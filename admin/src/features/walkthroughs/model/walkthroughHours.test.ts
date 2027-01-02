import {describe, expect, it} from "vitest";
import {sampleWalkthroughHours, sampleWalkthroughs, walkthroughConfirmationText} from "../../../shared/api/walkthroughsApi";
import {addDays, hoursProblem, indiaDate, timeChoices} from "./walkthroughHours";

const hours = (...weeklyWindows: typeof sampleWalkthroughHours.weeklyWindows) => ({...sampleWalkthroughHours, weeklyWindows});

describe("walkthrough hours", () => {
  it("accepts several sets of hours in one day", () => {
    expect(hoursProblem(sampleWalkthroughHours)).toBeNull();
    expect(hoursProblem(hours({weekday: 2, start: "15:00", end: "24:00"}, {weekday: 2, start: "11:00", end: "15:00"}))).toBeNull();
  });

  it.each([
    ["end after they start", hours({weekday: 1, start: "18:00", end: "10:00"})],
    ["shorter than one walkthrough", {...hours({weekday: 1, start: "10:00", end: "10:30"}), slotMinutes: 45 as const}],
    ["overlap", hours({weekday: 7, start: "10:00", end: "13:00"}, {weekday: 7, start: "12:30", end: "15:00"})],
    ["at least one set of hours", hours()],
  ])("says when hours %s", (words, value) => {
    expect(hoursProblem(value)).toContain(words);
  });

  it("lets booking be turned off with no hours", () => {
    expect(hoursProblem({...hours(), enabled: false})).toBeNull();
  });

  it("keeps a saved value the lists don't offer", () => {
    expect(timeChoices("10:10", false)).toContain("10:10");
    expect(timeChoices("24:00", true).at(-1)).toBe("24:00");
    expect(timeChoices("10:00", false)).not.toContain("24:00");
  });

  it("counts days in India, where the bookings are", () => {
    expect(indiaDate(Date.parse("2026-10-31T19:00:00.000Z"))).toBe("2026-11-01");
    expect(addDays("2026-12-31", 1)).toBe("2027-01-01");
  });
});

it("writes the host a message with the time and their own booking page", () => {
  const [booking] = sampleWalkthroughs(Date.parse("2026-11-01T06:30:00.000Z"));
  expect(walkthroughConfirmationText(booking!, (path) => `https://example.com${path}`))
    .toMatch(/^Hi Kavya, your .+ walkthrough is confirmed for Mon 2 Nov, 11:00 IST\. To change the time: https:\/\/example\.com\/start\/walkthrough\/manage\?booking=wt-a+$/u);
  expect(walkthroughConfirmationText({...booking!, name: null}, String)).toMatch(/^Hi, your/u);
});
