import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {IOS_APPS, ISSUE_TITLE, assess, decideIssue, formatDetails, googleAppId, sumSeries} from "./app_check_watch.mjs";

const EXCHANGE = "google.firebase.appcheck.v1.TokenExchangeService.";
const apps = [{name: "Consumer iOS", appId: "1:1:ios:aa"}, {name: "Host iOS", appId: "1:1:ios:bb"}];
const runUrl = "https://example.test/run/1";
const row = (key, recent, earlier = 0) => ({key, recent, earlier});
const healthy = {
  exchanges: [row(`${EXCHANGE}ExchangeAppAttestAssertion 200`, 7, 20), row(`${EXCHANGE}ExchangeDebugToken 403`, 35)],
  verifications: [row("1:1:ios:aa ALLOW", 700, 3000), row("1:1:ios:bb ALLOW", 500, 900), row("UNKNOWN DENY", 40, 500)],
  apps,
};

test("the watched iOS apps are prod's two GoogleService-Info.plist app ids", () => {
  const ids = IOS_APPS.map((app) => googleAppId(fs.readFileSync(app.plist, "utf8")));
  assert.equal(ids.length, 2);
  for (const id of ids) assert.match(id, /^1:\d+:ios:[0-9a-f]+$/u);
  assert.notEqual(ids[0], ids[1]);
});

test("series are summed into the last 24 hours and the days before", () => {
  const recentStart = Date.parse("2026-12-18T00:00:00Z");
  const point = (endTime, value) => ({interval: {endTime}, value: {int64Value: String(value)}});
  const rows = sumSeries([
    {key: "a", points: [point("2026-12-18T10:00:00Z", 3), point("2026-12-17T10:00:00Z", 5)]},
    {key: "a", points: [point("2026-12-18T10:00:00Z", 1)]},
    {key: "b", points: [point("2026-12-16T10:00:00Z", 2)]},
  ], (ts) => ts.key, recentStart);
  assert.deepEqual(rows, [row("a", 4, 5), row("b", 0, 2)]);
});

test("App Attest exchanges, debug-token refusals and unknown denials alone are clean", () => {
  const assessment = assess(healthy);
  assert.equal(assessment.status, "clean");
  assert.deepEqual(assessment.allows.map(({recent}) => recent), [700, 500]);
  assert.deepEqual(decideIssue({assessment, openIssue: null, runUrl}), {action: "none"});
});

test("any DeviceCheck exchange is a build on the wrong provider (the 18 Dec outage)", () => {
  const assessment = assess({...healthy, exchanges: [...healthy.exchanges,
    row(`${EXCHANGE}ExchangeDeviceCheckToken 400`, 39, 150)]});
  assert.equal(assessment.status, "problem");
  assert.match(assessment.problems[0], /^39 ExchangeDeviceCheckToken call\(s\) answered 400/u);
  const decision = decideIssue({assessment, openIssue: null, runUrl});
  assert.equal(decision.action, "open");
  assert.equal(decision.title, ISSUE_TITLE);
  assert.match(decision.body, /OutmoreAppCheckProviderFactory/u);
  // DeviceCheck calls only in the days before are not today's problem.
  assert.equal(assess({...healthy, exchanges: [row(`${EXCHANGE}ExchangeDeviceCheckToken 400`, 0, 150)]}).status, "clean");
});

test("a failed App Attest exchange is a problem; a failed debug or Play Integrity one is not", () => {
  const assessment = assess({...healthy, exchanges: [row(`${EXCHANGE}ExchangeAppAttestAttestation 403`, 2),
    row(`${EXCHANGE}ExchangePlayIntegrityToken 403`, 12)]});
  assert.deepEqual(assessment.problems, ["2 ExchangeAppAttestAttestation call(s) answered 403: App Check refused an App Attest exchange."]);
});

test("an iOS app whose ALLOW verifications drop to none after a week with some is a problem", () => {
  const assessment = assess({...healthy, verifications: [row("1:1:ios:aa ALLOW", 0, 3000), row("UNKNOWN DENY", 900)]});
  assert.equal(assessment.problems.length, 1);
  assert.match(assessment.problems[0], /^Consumer iOS \(1:1:ios:aa\) had no ALLOW/u);
  // An app nobody used all week is not a drop.
  assert.equal(assess({...healthy, verifications: [row("1:1:ios:aa ALLOW", 10, 30)]}).status, "clean");
});

test("the one issue is commented on while the problem lasts and closed on a clean day", () => {
  const problem = assess({...healthy, exchanges: [row(`${EXCHANGE}ExchangeDeviceCheckToken 400`, 3)]});
  assert.equal(decideIssue({assessment: problem, openIssue: {number: 9}, runUrl}).action, "comment");
  const closed = decideIssue({assessment: assess(healthy), openIssue: {number: 9}, runUrl});
  assert.equal(closed.action, "close");
  assert.equal(closed.issue, 9);
  for (const total of ["700", "500", "3000", "900"]) assert.ok(!closed.body.includes(total), `closed body leaks ${total}`);
});

test("the public issue names the problem without its totals; --details keeps them", () => {
  const assessment = assess({...healthy, exchanges: [...healthy.exchanges, row(`${EXCHANGE}ExchangeDeviceCheckToken 400`, 39)],
    verifications: [row("1:1:ios:aa ALLOW", 0, 3000)]});
  const {body} = decideIssue({assessment, openIssue: null, runUrl});
  assert.match(body, /calls ExchangeDeviceCheckToken/u);
  assert.match(body, /Consumer iOS had no ALLOW/u);
  for (const total of ["39", "3000", "1:1:ios:aa"]) assert.ok(!body.includes(total), `public body leaks ${total}`);
  assert.match(body, /app_check_watch\.mjs --details/u);
  const details = formatDetails(assessment);
  assert.match(details, /39 ExchangeDeviceCheckToken/u);
  assert.match(details, /after 3000 in the 7 days before/u);
});
