import assert from "node:assert/strict";
import test from "node:test";
import {dayFirst} from "./dayFirst";

const evening = Date.UTC(2026, 11, 12, 13, 0);

test("dates read day first, as in the apps", () => {
  const zone = "Asia/Kolkata";
  assert.equal(dayFirst(evening, zone), "12 Dec");
  assert.equal(dayFirst(evening, zone, {weekday: true}), "Sat 12 Dec");
  assert.equal(dayFirst(evening, zone, {year: true}), "12 Dec 2026");
  assert.equal(dayFirst(evening, zone, {time: true}), "12 Dec, 6:30 PM");
  assert.equal(dayFirst(evening, zone,
    {weekday: true, time: true, zone: true}),
  "Sat 12 Dec, 6:30 PM GMT+5:30");
});

test("the place's own clock decides the day", () => {
  const late = Date.UTC(2026, 11, 12, 20, 0);
  assert.equal(dayFirst(late, "Asia/Kolkata", {weekday: true, time: true}),
    "Sun 13 Dec, 1:30 AM");
  assert.throws(() => dayFirst(late, "Nowhere/Land"));
});
