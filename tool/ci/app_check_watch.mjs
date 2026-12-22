#!/usr/bin/env node
// Daily, report-only: are prod's iOS apps getting App Check tokens from App
// Attest? On 18 Dec 2026 a Flutter upgrade left both iOS apps on the SDK's
// DeviceCheck default, which this project has no key for: every
// ExchangeDeviceCheckToken call failed, App Check refused every read, and
// nothing noticed until the owner opened the app. The App Check provider
// check (tool/ci/ios_app_check_provider_check.sh) now stops such a build
// before TestFlight; this watches what builds in testers' and users' hands do.
//
// It reads two Cloud Monitoring metrics for the last 24 hours, and the 7 days
// before them, from prod:
//
// - serviceruntime.googleapis.com/api/request_count for
//   firebaseappcheck.googleapis.com, by method and response code. No app here
//   uses DeviceCheck, so any ExchangeDeviceCheckToken call is a build on the
//   wrong provider, and a failed App Attest exchange is a build App Check
//   refuses.
// - firebaseappcheck.googleapis.com/services/verification_count, by app and
//   result. An iOS app whose ALLOW verifications drop to none after a week
//   with some has lost App Check.
//
// It keeps one issue in step: opened on the first problem, commented on while
// it lasts, closed when a day is clean. It never reads or prints a token, and
// it uses gcloud's access token only in a request header. The repository is
// public, so the issue and the job's log name the kind of problem only; the
// totals behind it print only with --details, on the operator's own machine.
//
// Usage (App Check watch workflow): GH_TOKEN, GITHUB_REPOSITORY,
// GITHUB_SERVER_URL, GITHUB_RUN_ID set; gcloud authenticated for prod.
// Locally: node tool/ci/app_check_watch.mjs --details (refused in CI).
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {fileURLToPath} from "node:url";

const DAY_MS = 24 * 60 * 60 * 1000;
export const ISSUE_TITLE = "Prod iOS apps are not getting App Check tokens from App Attest";
const FOOTER = "\n\n---\n_Posted by the App Check watch workflow (tool/ci/app_check_watch.mjs). " +
  "Runbook: docs/release_operations.md, \"iOS App Check provider check\"._";
const EXCHANGE = "google.firebase.appcheck.v1.TokenExchangeService.";
export const IOS_APPS = Object.freeze([
  {name: "Consumer iOS", plist: "firebase/prod/ios/GoogleService-Info.plist"},
  {name: "Host iOS", plist: "firebase/prod/host/ios/GoogleService-Info.plist"},
]);

/** GOOGLE_APP_ID from a GoogleService-Info.plist's text. */
export function googleAppId(plistText) {
  const match = plistText.match(/<key>GOOGLE_APP_ID<\/key>\s*<string>([^<]+)<\/string>/u);
  assert.ok(match, "GoogleService-Info.plist has a GOOGLE_APP_ID");
  return match[1].trim();
}

/**
 * Sums Monitoring time series into {key, recent, earlier} rows: recent is the
 * last 24 hours (points ending after recentStart), earlier the days before.
 */
export function sumSeries(series, keyOf, recentStart) {
  const rows = new Map();
  for (const ts of series) {
    const key = keyOf(ts);
    const row = rows.get(key) ?? {key, recent: 0, earlier: 0};
    for (const point of ts.points ?? []) {
      const value = Number(point.value?.int64Value ?? point.value?.doubleValue ?? 0);
      if (Date.parse(point.interval.endTime) > recentStart) row.recent += value;
      else row.earlier += value;
    }
    rows.set(key, row);
  }
  return [...rows.values()];
}

/**
 * What the last 24 hours show. Pure, so every case is testable.
 *
 * @param {object} input
 * @param {Array<{key: string, recent: number, earlier: number}>} input.exchanges Keyed "<method> <code>".
 * @param {Array<{key: string, recent: number, earlier: number}>} input.verifications Keyed "<app_id> <result>".
 * @param {Array<{name: string, appId: string}>} input.apps The iOS apps.
 */
export function assess({exchanges, verifications, apps}) {
  // problems carry the totals (private); kinds say the same without them (public).
  const problems = [];
  const kinds = new Set();
  const method = (row) => row.key.split(" ")[0];
  const code = (row) => Number(row.key.split(" ")[1]);
  const deviceCheck = exchanges.filter((row) => method(row) === `${EXCHANGE}ExchangeDeviceCheckToken` && row.recent > 0);
  for (const row of deviceCheck) {
    problems.push(`${row.recent} ExchangeDeviceCheckToken call(s) answered ${code(row)}. No app here uses DeviceCheck, ` +
      "so an iOS build in use takes its App Check provider from a default, not from OutmoreAppCheckProviderFactory.");
    kinds.add("An iOS build in use calls ExchangeDeviceCheckToken. No app here uses DeviceCheck, so it takes its App " +
      "Check provider from a default, not from OutmoreAppCheckProviderFactory.");
  }
  const appAttestFailures = exchanges.filter((row) => method(row).startsWith(`${EXCHANGE}ExchangeAppAttest`) &&
    code(row) >= 400 && row.recent > 0);
  for (const row of appAttestFailures) {
    problems.push(`${row.recent} ${method(row).slice(EXCHANGE.length)} call(s) answered ${code(row)}: ` +
      "App Check refused an App Attest exchange.");
    kinds.add("App Check refused App Attest exchanges.");
  }
  const allows = apps.map((app) => {
    const row = verifications.find((candidate) => candidate.key === `${app.appId} ALLOW`) ?? {recent: 0, earlier: 0};
    return {...app, recent: row.recent, earlier: row.earlier};
  });
  for (const app of allows.filter((candidate) => candidate.recent === 0 && candidate.earlier > 0)) {
    problems.push(`${app.name} (${app.appId}) had no ALLOW App Check verifications in the last 24 hours, ` +
      `after ${app.earlier} in the 7 days before.`);
    kinds.add(`${app.name} had no ALLOW App Check verifications in the last 24 hours, after some in the week before.`);
  }
  return {status: problems.length ? "problem" : "clean", problems, kinds: [...kinds], allows};
}

/** What to do with the one watch issue. Public text: problem kinds, no totals. */
export function decideIssue({assessment, openIssue, runUrl}) {
  if (assessment.status === "clean") {
    return openIssue ? {action: "close", issue: openIssue.number,
      body: `The last 24 hours are clean: no DeviceCheck exchanges, no failed App Attest exchanges and every iOS app ` +
        `still verified. ${runUrl}${FOOTER}`} : {action: "none"};
  }
  const body = [
    `Prod App Check, last 24 hours: ${runUrl}`,
    "",
    ...assessment.kinds.map((kind) => `- ${kind}`),
    "",
    "The totals stay off GitHub: `node tool/ci/app_check_watch.mjs --details` prints them with a gcloud login " +
      "that can read prod's Cloud Monitoring.",
    "",
    "Builds that predate the native factory (#3004) keep making these calls until testers and users update, so " +
      "first check which build is in use. A build made after it points at the factory line in each app's " +
      "`AppDelegate.swift`, or at a Flutter or Firebase upgrade that changed native startup; the App Check " +
      "provider check should have stopped it before TestFlight. Firebase console, App Check, APIs, shows the same " +
      "request metrics.",
  ].join("\n") + FOOTER;
  return openIssue ? {action: "comment", issue: openIssue.number, body} : {action: "open", title: ISSUE_TITLE, body};
}

function run(command, args) {
  const result = spawnSync(command, args, {encoding: "utf8", maxBuffer: 16 * 1024 * 1024, timeout: 120_000});
  assert.equal(result.status, 0, `${command} failed: ${(result.stderr ?? "").slice(0, 500)}`);
  return result.stdout;
}

async function timeSeries({project, token, filter, groupBy, start, end}) {
  const series = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({
      filter, "interval.startTime": start.toISOString(), "interval.endTime": end.toISOString(),
      "aggregation.alignmentPeriod": "86400s", "aggregation.perSeriesAligner": "ALIGN_SUM",
      "aggregation.crossSeriesReducer": "REDUCE_SUM",
    });
    for (const field of groupBy) params.append("aggregation.groupByFields", field);
    if (pageToken) params.set("pageToken", pageToken);
    const response = await fetch(`https://monitoring.googleapis.com/v3/projects/${project}/timeSeries?${params}`,
      {headers: {Authorization: `Bearer ${token}`}});
    const body = await response.json();
    assert.ok(response.ok, `Cloud Monitoring answered ${response.status}: ${body?.error?.message ?? ""}`);
    series.push(...(body.timeSeries ?? []));
    pageToken = body.nextPageToken ?? "";
  } while (pageToken);
  return series;
}

/** Reads prod's metrics with gcloud's credentials and assesses them. */
export async function collect({end = new Date()} = {}) {
  const project = JSON.parse(fs.readFileSync(".firebaserc", "utf8")).projects.prod;
  const apps = IOS_APPS.map((app) => ({name: app.name, appId: googleAppId(fs.readFileSync(app.plist, "utf8"))}));
  const token = run("gcloud", ["auth", "print-access-token", "--quiet"]).trim();
  const start = new Date(end.getTime() - 8 * DAY_MS);
  const recentStart = end.getTime() - DAY_MS + 60_000;
  const exchanges = sumSeries(await timeSeries({project, token, start, end,
    filter: 'metric.type="serviceruntime.googleapis.com/api/request_count" AND resource.type="consumed_api" ' +
      'AND resource.labels.service="firebaseappcheck.googleapis.com"',
    groupBy: ["resource.labels.method", "metric.labels.response_code"]}),
  (ts) => `${ts.resource.labels.method} ${ts.metric.labels.response_code}`, recentStart);
  const verifications = sumSeries(await timeSeries({project, token, start, end,
    filter: 'metric.type="firebaseappcheck.googleapis.com/services/verification_count"',
    groupBy: ["metric.labels.app_id", "metric.labels.result"]}),
  (ts) => `${ts.metric.labels.app_id} ${ts.metric.labels.result}`, recentStart);
  return assess({exchanges, verifications, apps});
}

/** The operator's private view: every problem with its totals, and each app's ALLOW count. */
export function formatDetails(assessment) {
  return [`App Check watch (prod, last 24 hours): ${assessment.status}`,
    ...assessment.problems.map((problem) => `- ${problem}`),
    ...assessment.allows.map((app) =>
      `- ${app.name}: ${app.recent} ALLOW verification(s) in the last 24 hours, ${app.earlier} in the 7 days before`),
  ].join("\n") + "\n";
}

async function main() {
  if (process.argv.includes("--details")) {
    assert.ok(process.env.CI !== "true" && process.env.GITHUB_ACTIONS !== "true",
      "--details prints prod totals; run it on your own machine, never in CI.");
    process.stdout.write(formatDetails(await collect()));
    return;
  }
  const repository = process.env.GITHUB_REPOSITORY;
  assert.match(repository ?? "", /^[\w.-]+\/[\w.-]+$/u, "GITHUB_REPOSITORY is required");
  const assessment = await collect();
  const gh = (args, input) => spawnSync("gh", args, {encoding: "utf8", input, maxBuffer: 32 * 1024 * 1024});
  const listed = gh(["api", `repos/${repository}/issues?state=open&creator=github-actions%5Bbot%5D&per_page=100`]);
  assert.equal(listed.status, 0, listed.stderr);
  const openIssue = JSON.parse(listed.stdout).find((issue) => issue.title === ISSUE_TITLE && !issue.pull_request) ?? null;
  const runUrl = `${process.env.GITHUB_SERVER_URL}/${repository}/actions/runs/${process.env.GITHUB_RUN_ID}`;
  const decision = decideIssue({assessment, openIssue, runUrl});
  const write = (args, input) => {
    const result = gh(args, input);
    assert.equal(result.status, 0, result.stderr);
  };
  if (decision.action === "open") {
    write(["api", "-X", "POST", `repos/${repository}/issues`, "-f", `title=${decision.title}`,
      "-f", "labels[]=status: todo", "-f", "labels[]=priority: high", "-F", "body=@-"], decision.body);
  } else if (decision.action === "comment" || decision.action === "close") {
    write(["api", "-X", "POST", `repos/${repository}/issues/${decision.issue}/comments`, "-F", "body=@-"], decision.body);
    if (decision.action === "close") {
      write(["api", "-X", "PATCH", `repos/${repository}/issues/${decision.issue}`, "-f", "state=closed", "-f", "state_reason=completed"]);
    }
  }
  // Public log: the status and the problem kinds, no totals.
  const summary = [`App Check watch (prod, last 24 hours): ${assessment.status}; issue: ${decision.action}`,
    ...assessment.kinds.map((kind) => `- ${kind}`)].join("\n") + "\n";
  process.stdout.write(summary);
  if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary);
}

// The totals exist only in the assessment, and only formatDetails prints them,
// so no public message can carry one; a failure prints its own message, never
// a dump of the data it was working on.
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await main().catch((error) => {
    process.stderr.write(`App Check watch failed: ${String(error?.message ?? error).slice(0, 1000)}\n`);
    process.exitCode = 1;
  });
}
