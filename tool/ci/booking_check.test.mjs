import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {ISSUE_TITLE, RULES, assess, decideIssue, formatDetails, keyKind, publicSummary, totals} from "./booking_check.mjs";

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
  const refused = (code, count, served = 0, kind = "ios") => ({...healthy, sends: {...healthy.sends, [`${kind} ${code}`]: row(count),
    [`${kind} 200`]: row(served)}});
  assert.deepEqual(assess(refused(401, RULES.minRefusedCodeRequests)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(429, 40, 9)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(503, 5, 1)).fired, ["code-sending-refused"]);
  assert.deepEqual(assess(refused(401, RULES.minRefusedCodeRequests - 1)).fired, []);
  // Enough sent codes beside the refusals: some devices fail app verification.
  assert.deepEqual(assess(refused(401, 6, 4)).fired, []);
  assert.deepEqual(assess(refused(400, 80)).fired, []);
  assert.deepEqual(assess(refused(403, 5, 0, "web")).fired, ["code-sending-refused"]);
});

test("refused Android code requests are not alerted: automated traffic gets the same 401", () => {
  const scanned = {...healthy, sends: {...healthy.sends, "android 401": row(400), "android 200": row(0)}};
  assert.deepEqual(assess(scanned).fired, []);
  assert.match(formatDetails(assess(scanned)), /android code requests sent 0, refused for reasons of ours 400 \(not alerted/u);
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
  const assessment = assess({sends: {"web 401": row(400)}, confirms: {},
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
  for (const action of ["open", "comment", "close", "none"]) {
    const summary = publicSummary(assessment, {action});
    assert.doesNotMatch(summary, /\d/u, "no number in the public log line");
    for (const rule of assessment.fired) assert.ok(!summary.includes(rule));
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

// End to end in CI mode: fake gcloud and gh on PATH, and Cloud Monitoring and
// API key answers carrying distinctive totals. Nothing the job prints or
// sends to GitHub may carry one, nor a rule name, whether the run succeeds
// or a GitHub write fails.
const TOTALS = ["7919", "6151", "4271"];
function runCiWithFakes(t, {failWrites = false, args = []} = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "booking-check-"));
  t.after(() => fs.rmSync(dir, {recursive: true, force: true}));
  const ghLog = path.join(dir, "gh.log");
  fs.writeFileSync(path.join(dir, "gcloud"), "#!/bin/sh\necho fake-access-token\n", {mode: 0o755});
  fs.writeFileSync(path.join(dir, "gh"), `#!/usr/bin/env node
const fs = require("node:fs");
const args = process.argv.slice(2);
const input = args.includes("body=@-") ? fs.readFileSync(0, "utf8") : "";
fs.appendFileSync(${JSON.stringify(ghLog)}, JSON.stringify({args, input}) + "\\n");
if (args.includes("-X")) {
  if (${failWrites}) { process.stderr.write("HTTP 502: Bad Gateway"); process.exit(1); }
  process.stdout.write("{}");
} else process.stdout.write("[]");
`, {mode: 0o755});
  const recent = new Date(Date.now() - 60 * 60 * 1000).toISOString();
  const series = (labels, value) => ({resource: {labels}, metric: {labels: {response_code: labels.code}},
    points: [{interval: {endTime: recent}, value: {int64Value: value}}]});
  const answers = {
    keys: {keys: [{uid: "k1", displayName: "Browser key (auto created by Firebase)"}]},
    send: {timeSeries: [series({credential_id: "apikey:k1", code: "200"}, TOTALS[0])]},
    confirm: {timeSeries: []},
    run: {timeSeries: [series({service_name: "getwalkthroughslots", code: "200"}, TOTALS[1]),
      series({service_name: "bookwalkthrough", code: "500"}, TOTALS[2])]},
  };
  fs.writeFileSync(path.join(dir, "fetch.mjs"), `
const answers = ${JSON.stringify(answers)};
globalThis.fetch = async (input) => {
  const url = decodeURIComponent(String(input));
  const body = url.includes("apikeys.googleapis.com") ? answers.keys
    : url.includes("SendVerificationCode") ? answers.send
    : url.includes("SignInWithPhoneNumber") ? answers.confirm : answers.run;
  return {ok: true, status: 200, json: async () => body};
};`);
  const result = spawnSync(process.execPath, ["--import", path.join(dir, "fetch.mjs"), "tool/ci/booking_check.mjs", ...args], {
    encoding: "utf8",
    env: {...process.env, PATH: `${dir}:${process.env.PATH}`, CI: "true", GITHUB_ACTIONS: "true",
      GITHUB_REPOSITORY: "example/repo", GITHUB_SERVER_URL: "https://example.test", GITHUB_RUN_ID: "1",
      GITHUB_STEP_SUMMARY: path.join(dir, "summary.md")},
  });
  const read = (file) => (fs.existsSync(file) ? fs.readFileSync(file, "utf8") : "");
  return {result, published: [result.stdout, result.stderr, read(ghLog), read(path.join(dir, "summary.md"))].join("\n")};
}

test("in CI, the log, the step summary and the issue carry no totals or rule names, even when a GitHub write fails", (t) => {
  for (const failWrites of [false, true]) {
    const {result, published} = runCiWithFakes(t, {failWrites});
    assert.equal(result.status, failWrites ? 1 : 0, result.stderr);
    assert.match(published, failWrites ? /Walkthrough booking check failed: HTTP 502/u : /needs attention; issue: open/u);
    for (const total of TOTALS) assert.ok(!published.includes(total), `CI output leaks ${total}`);
    for (const rule of ["codes-unconfirmed", "booking-errors", "booking-page-unused"]) {
      assert.ok(!published.includes(rule), `CI output names ${rule}`);
    }
  }
});

test("--details refuses to run in CI and prints nothing from prod", (t) => {
  const {result, published} = runCiWithFakes(t, {args: ["--details"]});
  assert.equal(result.status, 1);
  assert.match(result.stderr, /never in CI/u);
  for (const total of TOTALS) assert.ok(!published.includes(total));
});
