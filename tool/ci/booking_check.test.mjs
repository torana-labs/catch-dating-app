import assert from "node:assert/strict";
import test from "node:test";
import {ISSUE_TITLE, RULES, assess, decideIssue, formatDetails, keyKind, totals} from "./booking_check.mjs";

const runUrl = "https://example.test/run/1";
const row = (recent, window = recent) => ({recent, window});
// A healthy fortnight: website codes sent and confirmed, a booking, page loads.
const healthy = {
  sends: {"web 200": row(4, 7), "web 400": row(1), "ios 200": row(2), "ios 400": row(3), "android 200": row(5)},
  confirms: {"web 200": row(3, 6), "web 400": row(2), "ios 200": row(2), "android 200": row(5)},
  functions: {"getwalkthroughslots 200": row(9, 20), "getwalkthroughslots 204": row(9, 20), "bookwalkthrough 200": row(1, 2),
    "bookwalkthrough 409": row(1), "joinwaitlist 200": row(2)},
};
const without = (rows, ...keys) => Object.fromEntries(Object.entries(rows).filter(([key]) => !keys.includes(key)));

test("Firebase's auto-created key names say which app a key is", () => {
  assert.equal(keyKind("Browser key (auto created by Firebase)"), "web");
  assert.equal(keyKind("iOS key (auto created by Firebase)"), "ios");
  assert.equal(keyKind("Android key (auto created by Firebase)"), "android");
  assert.equal(keyKind("Catch website maps"), "other");
});

test("totals split the last 7 days from the 14-day window", () => {
  const end = new Date("2026-12-22T00:00:00Z");
  const point = (endTime, value) => ({interval: {endTime}, value: {int64Value: String(value)}});
  const rows = totals([
    {key: "a", points: [point("2026-12-21T00:00:00Z", 3), point("2026-12-12T00:00:00Z", 5)]},
    {key: "a", points: [point("2026-12-20T00:00:00Z", 1)]},
  ], (ts) => ts.key, end);
  assert.deepEqual(rows, {a: {recent: 4, window: 9}});
});

test("a healthy fortnight is ok, and its issue is left alone or closed", () => {
  const assessment = assess(healthy);
  assert.equal(assessment.status, "ok");
  assert.deepEqual(assessment.fired, []);
  assert.deepEqual(decideIssue({assessment, openIssue: null, runUrl}), {action: "none"});
  assert.equal(decideIssue({assessment, openIssue: {number: 7}, runUrl}).action, "close");
});

test("quiet weeks are ok: no traffic is not a problem, and bookings falling is not alerted", () => {
  assert.equal(assess({sends: {}, confirms: {}, functions: {}}).status, "ok");
  assert.equal(assess({...healthy, functions: without(healthy.functions, "bookwalkthrough 200", "bookwalkthrough 409")}).status, "ok");
});

test("website codes sent with none confirmed need attention, from the minimum up", () => {
  const sent = (count) => ({...healthy, sends: {...healthy.sends, "web 200": row(count)}, confirms: without(healthy.confirms, "web 200")});
  assert.deepEqual(assess(sent(RULES.minWebCodesSent)).fired, ["codes-unconfirmed"]);
  assert.deepEqual(assess(sent(RULES.minWebCodesSent - 1)).fired, []);
  // Wrong codes are the visitor's mistake, not a confirmation and not an alert of their own.
  assert.deepEqual(assess({...sent(1), confirms: {"web 400": row(9)}}).fired, []);
});

test("code requests refused for reasons of ours need attention; bad numbers do not", () => {
  const refused = (code, count, served = 0) => ({...healthy, sends: {...healthy.sends, [`android ${code}`]: row(count),
    "android 200": row(served)}});
  assert.deepEqual(assess(refused(401, RULES.minRefusedCodeRequests)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(429, 40, 9)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(503, 5, 1)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(401, RULES.minRefusedCodeRequests - 1)).fired, []);
  // Enough sent codes beside the refusals: some devices fail app verification.
  assert.deepEqual(assess(refused(401, 6, 4)).fired, []);
  assert.deepEqual(assess(refused(400, 80)).fired, []);
});

test("a bookWalkthrough server error needs attention; a refusal does not", () => {
  assert.deepEqual(assess({...healthy, functions: {...healthy.functions, "bookwalkthrough 500": row(1)}}).fired, ["booking-errors"]);
  assert.deepEqual(assess({...healthy, functions: {...healthy.functions, "bookwalkthrough 429": row(4)}}).fired, []);
});

test("a busy booking page with no code and no booking request needs attention (the walkthrough bug)", () => {
  // The bug sent no code at all, so the code rules stay quiet; only the page loads show it.
  const broken = (loads) => ({sends: without(healthy.sends, "web 200", "web 400"), confirms: without(healthy.confirms, "web 200", "web 400"),
    functions: {"getwalkthroughslots 200": row(loads, loads), "getwalkthroughslots 204": row(loads, loads)}});
  assert.deepEqual(assess(broken(RULES.minBookingPageLoads)).fired, ["booking-page-unused"]);
  assert.deepEqual(assess(broken(RULES.minBookingPageLoads - 1)).fired, []);
  // Preflight 204s are not page loads.
  assert.deepEqual(assess({...broken(0), functions: {"getwalkthroughslots 204": row(40)}}).fired, []);
  // Any booking request, or any website code request, in the window means the page reaches the server.
  assert.deepEqual(assess({...broken(30), functions: {...broken(30).functions, "bookwalkthrough 409": row(0, 1)}}).fired, []);
  assert.deepEqual(assess({...broken(30), sends: {...broken(30).sends, "web 400": row(0, 1)}}).fired, []);
});

test("the public issue carries no totals, rates or rule names", () => {
  const assessment = assess({sends: {"android 401": row(400)}, confirms: {},
    functions: {"getwalkthroughslots 200": row(30), "bookwalkthrough 500": row(2)}});
  // A booking request that errored still reached the server, so the page is not "unused".
  assert.deepEqual(assessment.fired, ["code-sending-refused", "booking-errors"]);
  for (const decision of [decideIssue({assessment, openIssue: null, runUrl}), decideIssue({assessment, openIssue: {number: 3}, runUrl})]) {
    assert.ok(decision.body);
    const withoutLinks = decision.body.replace(/https?:\/\/\S+/gu, "").replace(/#\d+/gu, "");
    assert.doesNotMatch(withoutLinks, /\d/u, "no number in the public body");
    for (const rule of assessment.fired) assert.ok(!decision.body.includes(rule));
    assert.match(decision.body, /booking_check\.mjs --details/u);
  }
  assert.equal(decideIssue({assessment, openIssue: null, runUrl}).title, ISSUE_TITLE);
  assert.doesNotMatch(ISSUE_TITLE, /\d/u);
});

test("the private details name the rules and the totals", () => {
  const details = formatDetails(assess({...healthy, functions: {...healthy.functions, "bookwalkthrough 500": row(2)}}));
  assert.match(details, /needs attention/u);
  assert.match(details, /fired booking-errors/u);
  assert.match(details, /booking page loads 20/u);
  assert.match(details, /walkthroughs booked 1/u);
});
