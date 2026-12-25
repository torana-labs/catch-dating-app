import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";

import {carriedFaults, chooseFaults, importersOf, kinds, placesFor, randomFrom, reachedFrom, reportFor, reviewedPath, weekOf}
  from "./planted_faults.mjs";

const files = new Map(Object.entries({
  "events/seats.js": ['const policy_1 = require("./policy");', "function book(tx, ref, seats) {",
    "    if (seats.left < 1 && !seats.waitlist) {", "        return false;", "    }",
    "    tx.set(ref, { left: seats.left - 1 });", "    const name = seats.name ?? \"Event\";",
    "    if (seats.kind === \"table\")", "        return true;", "}"].join("\n"),
  "events/policy.js": "    // if (x === 1)\n    return true;",
  "events/seats.test.js": 'const seats_1 = require("./seats");\n    if (a === b)',
  "events/handlers.js": 'const seats_1 = require("./seats");',
  "events/handlers.test.js": 'const handlers_1 = require("./handlers");',
  "index.js": 'const handlers_1 = require("./events/handlers");',
}));

test("each kind makes its mistake and leaves the line readable", () => {
  const change = (kind, line) => kinds[kind][1](line);
  assert.equal(change("turned a condition around", "    if (a && b) {"), "    if (!(a && b)) {");
  assert.equal(change("swapped equal and not equal", "x === y"), "x !== y");
  assert.equal(change("let either condition do", "a && b && c"), "a || b && c");
  assert.equal(change("dropped a write", "    await tx.delete(ref);"), "    void 0;");
  assert.equal(change("counted one off", "docs.length - 1"), "docs.length - 2");
  assert.equal(change("returned the opposite", "return false;"), "return true;");
  assert.equal(change("lost a fallback", 'a ?? "Event";'), "a ?? undefined;");
});

test("tests, comments and compiler helpers are never touched", () => {
  const places = placesFor(new Map([...files, ["a.js", "    if (k2 === undefined) k2 = k;\n    q.limit(size + 1);"]]));
  const touched = Object.values(places).flat();
  assert.ok(touched.length > 5);
  assert.ok(touched.every(({file}) => ["events/seats.js", "events/policy.js"].includes(file)));
  assert.ok(!touched.some(({file, index}) => file === "events/policy.js" && index === 0));
});

test("a fallback that changes nothing is not planted", () => {
  for (const line of ["a ?? null;", "a ?? false,", "a ?? make();"]) assert.ok(!kinds["lost a fallback"][0].test(line), line);
});

test("the same seed plants the same faults, another seed others, and no line twice", () => {
  const pick = (seed) => chooseFaults({files, seed, count: 6}).map(({file, index}) => `${file}:${index}`);
  assert.deepEqual(pick("2026-W52"), pick("2026-W52"));
  assert.notDeepEqual(pick("2026-W52"), pick("2027-W01"));
  assert.equal(new Set(pick("2026-W52")).size, 6);
  const random = randomFrom("x");
  assert.ok(Array.from({length: 50}, random).every((value) => value >= 0 && value < 1));
});

test("a fault stays listed until a test notices it or someone says why it is harmless", () => {
  const [fault] = chooseFaults({files, seed: "a", count: 1});
  const body = reportFor([{...fault, noticedBy: null}, {...fault, noticedBy: "a unit test"}]);
  assert.match(body, /Tests noticed 1\./u);
  assert.deepEqual(carriedFaults(files, body), [fault]);
  assert.deepEqual(chooseFaults({files, seed: "b", count: 3, carried: [fault]})[0], fault);
  assert.ok(!chooseFaults({files, seed: "a", count: 9, carried: [fault], reviewed: [fault]})
    .some(({file, index}) => file === fault.file && index === fault.index));
  assert.deepEqual(carriedFaults(new Map(), body), []);
  assert.deepEqual(carriedFaults(files, undefined), []);
  assert.equal(reportFor([{...fault, noticedBy: "a unit test"}]), null);
});

test("only the tests that can reach a file run for it", () => {
  assert.deepEqual(reachedFrom("events/policy.js", importersOf(files)).sort(),
    ["events/handlers.js", "events/handlers.test.js", "events/policy.js", "events/seats.js", "events/seats.test.js"]);
});

test("weeks follow the calendar", () => {
  assert.equal(weekOf(new Date("2026-12-25T00:00:00Z")), "2026-W52");
  assert.equal(weekOf(new Date("2027-01-01T00:00:00Z")), "2026-W53");
  assert.equal(weekOf(new Date("2027-01-04T00:00:00Z")), "2027-W01");
});

test("every reviewed fault says why", () => {
  const {faults} = JSON.parse(fs.readFileSync(reviewedPath, "utf8"));
  for (const {file, was, now, why} of faults) assert.ok(file && was && now && why?.length > 20, file);
});
