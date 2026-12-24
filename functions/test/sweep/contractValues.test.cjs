"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {build} = require("./contractValues.cjs");

const schema = {type: "object", required: ["startsAt", "endsAt", "expiresAtMillis"], properties: {
  startsAt: {"x-firestore-type": "timestamp"}, endsAt: {"x-firestore-type": "timestamp"},
  expiresAtMillis: {type: "integer"}}};

// A room block needs a night. Samples used to begin at the time of day the sweep
// ran, so from 21:00 to midnight in India one crossed midnight and CI failed.
test("what is ahead starts at one time of day, whenever the sweep runs", () => {
  const timesOfDay = new Set();
  for (let hour = 0; hour < 24; hour += 1) {
    const now = new Date(Date.UTC(2026, 11, 24, hour, 30));
    const {startsAt, endsAt, expiresAtMillis} = build(schema, {now});
    timesOfDay.add(`${startsAt._seconds % 86400} ${endsAt._seconds % 86400}`);
    assert.equal(endsAt._seconds - startsAt._seconds, 3 * 3600);
    assert.equal(expiresAtMillis, endsAt._seconds * 1000);
    assert.ok(startsAt._seconds * 1000 >= now.getTime() + 5 * 86400000, `starts too soon at ${hour}:30`);
  }
  assert.deepEqual([...timesOfDay], [`${13.5 * 3600} ${16.5 * 3600}`]);
});

test("an id is the same tomorrow", () => {
  const ids = [24, 25].map((day) => build({type: "object", required: ["replyId"], properties: {
    replyId: {type: "string", pattern: "^[a-z0-9-]{4,40}$"}}}, {now: new Date(Date.UTC(2026, 11, day))}).replyId);
  assert.equal(ids[0], ids[1]);
});
