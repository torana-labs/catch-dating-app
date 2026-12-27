import assert from "node:assert/strict";
import test from "node:test";
import {inQuietHours, localDay, localMinute, quietHoursEnd,
  quietUntil, reachedDailyLimit, sendingLimits} from "./quietHours";

const IST = "Asia/Kolkata";
const night = {startMinute: 21 * 60, endMinute: 8 * 60};

test("quiet hours can run past midnight", () => {
  for (const [minute, quiet] of [[1259, false], [1260, true], [1400, true],
    [100, true], [479, true], [480, false], [720, false]] as const) {
    assert.equal(inQuietHours(night, minute), quiet, String(minute));
  }
  assert.equal(inQuietHours({startMinute: 540, endMinute: 600}, 570), true);
  assert.equal(inQuietHours({startMinute: 540, endMinute: 600}, 600), false);
  assert.equal(inQuietHours({startMinute: 600, endMinute: 600}, 600), false);
});

test("a message held at night goes out in the morning", () => {
  for (const at of ["2026-09-24T22:30:00+05:30", "2026-09-24T02:15:00+05:30"]) {
    const now = Date.parse(at);
    const end = quietHoursEnd(night, IST, now);
    assert.ok(end !== null && end > now);
    const minute = localMinute(end, IST);
    assert.ok(minute >= 480 && minute <= 495, `${at} ended at ${minute}`);
  }
});

test("a message in the day is not held", () => {
  const noon = Date.parse("2026-09-24T12:00:00+05:30");
  assert.equal(quietHoursEnd(night, IST, noon), null);
  assert.equal(quietHoursEnd(null, IST,
    Date.parse("2026-09-24T22:30:00+05:30")), null);
});

test("the day and minute are the place's own", () => {
  const at = Date.parse("2026-09-24T20:00:00Z");
  assert.equal(localDay(at, IST), "2026-09-25");
  assert.equal(localMinute(at, IST), 90);
  assert.equal(localDay(at, "America/New_York"), "2026-09-24");
  assert.equal(localMinute(Date.parse("2026-09-24T18:30:00Z"), IST), 0);
});

test("a document's own limits win over the defaults", () => {
  assert.deepEqual(sendingLimits(undefined),
    {timeZone: IST, quietHours: night, dailyLimit: 4});
  assert.deepEqual(sendingLimits({timezone: "Asia/Kathmandu",
    messagingQuietHours: {startMinute: 0, endMinute: 0}, messagingDailyCap: 0}),
  {timeZone: "Asia/Kathmandu", quietHours: {startMinute: 0, endMinute: 0},
    dailyLimit: 0});
  assert.deepEqual(sendingLimits({timezone: "", messagingDailyCap: -1,
    messagingQuietHours: {startMinute: "late", endMinute: 480}}),
  {timeZone: IST, quietHours: night, dailyLimit: 4});
});

test("a daily limit of zero means no limit", () => {
  assert.equal(reachedDailyLimit(4, 3), false);
  assert.equal(reachedDailyLimit(4, 4), true);
  assert.equal(reachedDailyLimit(0, 99), false);
});

test("news and campaigns wait for morning where the person is", () => {
  const night = Date.parse("2026-12-10T22:30:00+05:30");
  const hour = (at: number | null, zone: string) =>
    at === null ? null : Math.floor(localMinute(at, zone) / 60);
  const wait = (person: Parameters<typeof quietUntil>[1], at = night) =>
    quietUntil("organizerNews", person, at);
  assert.equal(hour(wait({city: "in-mh-mumbai"}), IST), 8);
  assert.equal(wait({city: "us-ny-new-york"}), null, "it is noon there");
  assert.equal(hour(wait({}), IST), 8, "no city: the home time zone");
  // The city wins over the number, and a number's country stands in for it.
  assert.equal(wait({city: "us-ny-new-york", phoneE164: "+919812345678"}), null);
  assert.equal(hour(quietUntil("organizerCampaign",
    {phoneE164: "+919812345678"}, night), IST), 8);
  assert.equal(quietUntil("organizerCampaign",
    {phoneE164: "+919812345678"}, Date.parse("2026-12-10T12:00:00+05:30")),
  null);
});

test("what a person must know never waits", () => {
  const night = Date.parse("2026-12-10T22:30:00+05:30");
  for (const type of ["eventCancelled", "eventChanged", "chatMessage",
    "conversationReply", "staffTask", "eventDayNotice"] as const) {
    assert.equal(quietUntil(type, {city: "in-mh-mumbai"}, night), null, type);
  }
});
