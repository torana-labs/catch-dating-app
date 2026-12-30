"use strict";

const assert = require("node:assert/strict");
const {test} = require("node:test");
const {unsampled, verdict} = require("./admin.cjs");
const reviewed = [{page: "/safety/a", what: "shows nothing when the load fails", doing: "failing adminGetOverview", why: "Not drawn there."}];
const row = (pattern, doing, what) => ({target: pattern, pattern, problems: [{doing, what}]});

test("a judged exception covers its own page, action and fault, and nothing else", () => {
  const covered = row("/safety/actions/*", "failing adminGetOverview", "shows nothing when the load fails");
  assert.deepEqual(verdict({rows: [covered], unopened: []}, reviewed), []);
  for (const other of [
    row("/people/*", "failing adminGetOverview", "shows nothing when the load fails"),
    row("/safety/actions/*", "failing adminListSafetyActions", "shows nothing when the load fails"),
    row("/safety/actions/*", "failing adminGetOverview", "crashed: sample"),
  ]) assert.equal(verdict({rows: [other], unopened: []}, reviewed).length, 1);
});

test("a page nobody opened fails the check", () => {
  assert.match(verdict({rows: [], unopened: ["/new/:thingId"]}, reviewed)[0], /never opened/u);
});

test("every id in an Admin page address has a sample, so the page is opened", () => {
  assert.deepEqual(unsampled(), []);
});
