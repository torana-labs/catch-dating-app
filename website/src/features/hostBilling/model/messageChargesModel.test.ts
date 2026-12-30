import {describe, expect, it} from "vitest";
import {chargeBars, chargesRequest, messageRate, parseMessageCharges, recentDates, type MessageCharges} from
  "./messageChargesModel";

const day = 24 * 60 * 60 * 1000;
const from = Date.parse("2026-12-01T00:00:00+05:30");
const reply: MessageCharges = {organizerId: "lantern", period: "dates", fromMillis: from, toMillis: from + 30 * day,
  billing: null, currency: "INR", count: 9, freeCount: 0, unpricedCount: 0, amountMinor: 103, byKind: [], byEvent: [],
  otherEvents: null, byDay: [{day: "2026-12-01", count: 4, amountMinor: 46}, {day: "2026-12-05", count: 3, amountMinor: 34},
    {day: "2026-12-30", count: 2, amountMinor: 23}]};

describe("message charges", () => {
  it("asks for whole days in India, the last one included", () => {
    expect(chargesRequest("lantern", "dates", {from: "2026-12-01", to: "2026-12-01"}))
      .toEqual({organizerId: "lantern", period: "dates", fromMillis: from, toMillis: from + day});
    expect(chargesRequest("lantern", "last", {from: "", to: ""})).toEqual({organizerId: "lantern", period: "last"});
    // 23:00 UTC is already the next day in India.
    expect(recentDates(Date.parse("2026-12-19T23:00:00Z"))).toEqual({from: "2026-11-21", to: "2026-12-20"});
  });
  it("asks nothing for dates out of order, unfinished or over a year", () => {
    for (const dates of [{from: "2026-12-02", to: "2026-12-01"}, {from: "", to: "2026-12-01"},
      {from: "2025-11-30", to: "2026-12-01"}]) {
      expect(chargesRequest("lantern", "dates", dates)).toBeNull();
    }
    expect(chargesRequest("lantern", "dates", {from: "2025-12-01", to: "2026-12-01"})).not.toBeNull();
  });
  it("adds days up into at most six bars and loses none", () => {
    expect(chargeBars(reply).map((bar) => [bar.label, bar.value])).toEqual([["1 Dec", 7], ["6 Dec", 0],
      ["11 Dec", 0], ["16 Dec", 0], ["21 Dec", 0], ["26 Dec", 2]]);
    // From midday to midday covers three days in India.
    expect(chargeBars({...reply, fromMillis: from + day / 2, toMillis: from + 2.5 * day}).map((bar) => bar.label))
      .toEqual(["1 Dec", "2 Dec", "3 Dec"]);
    expect(chargeBars({...reply, fromMillis: null, toMillis: null, byDay: []})).toEqual([]);
  });
  it("shows a rate in full and refuses a reply it can't read", () => {
    expect(messageRate(115_000)).toBe("₹0.115");
    expect(messageRate(863_100)).toBe("₹0.8631");
    expect(parseMessageCharges(reply)).toEqual(reply);
    for (const odd of [null, {}, {...reply, count: "9"}, {...reply, byDay: [{day: "2026-12-01"}]}]) {
      expect(parseMessageCharges(odd)).toBeNull();
    }
  });
});
