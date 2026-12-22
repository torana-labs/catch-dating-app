#!/usr/bin/env node
// Daily: can people still get from a verified phone to a booked walkthrough?
// In December "Text me a code" on /host/walkthrough/ reloaded the page before
// our code ran: no code was sent, nothing was booked, nothing was logged, and
// the owner found it by hand. This watches prod's totals for the steps that
// leave a trace on Google's side and asks for attention when they stop adding
// up. It reads Cloud Monitoring totals only, never a user's record.
//
// Where each total comes from (prod, read-only):
//
// - Codes sent and code failures: serviceruntime.googleapis.com/api/request_count
//   for identitytoolkit.googleapis.com SendVerificationCode, by API key and
//   response code. 200 is a code sent; 400 is a number Firebase would not
//   take (the visitor's mistake); 401, 403, 429 and 5xx are refusals that
//   are ours to fix (app verification, reCAPTCHA, quota).
// - Codes confirmed: the same metric for SignInWithPhoneNumber, 200. A 400 is
//   a wrong code, the visitor's mistake.
// - The API key is told apart by its name (apikeys.keys.list): Firebase's
//   "Browser key" is the website's, its "iOS key" and "Android key" the apps'.
// - Booking page loads, bookings, waitlist and host-lead submissions:
//   run.googleapis.com/request_count for the getwalkthroughslots,
//   bookwalkthrough and joinwaitlist functions, by response code. The page
//   asks for open slots on every load; it is a request the page needs, not
//   tracking.
//
// The rules (each looks at whole days, because a quiet day is normal):
//
// - codes-unconfirmed: the website sent at least 3 codes in 7 days and none
//   was confirmed. The minimum was chosen from prod's own confirm rate so that
//   a false alarm is unlikely; the rate and the working stay off GitHub, like
//   every total here.
// - code-sending-refused: on the website or iOS key, at least 5 code requests
//   in 7 days that were ours to refuse, and under 1 in 5 of the requests we
//   could have served were sent (400s are left out). A broken App Check or
//   reCAPTCHA setup shows here as 401s and 403s. The Android key is left out:
//   automated callers without an App Check token hit it daily and are
//   refused with the same 401 a broken app would get, so a rule on it would
//   fire every day.
// - booking-errors: bookWalkthrough answered with a server error in 7 days.
// - booking-page-unused: the booking page loaded at least 15 times in 14
//   days, with no booking request and no website code request. If 1 load in 5
//   tries to book, 15 loads with none is under a 1-in-25 chance.
//
// What it cannot see: whether a visitor reached the code step (nothing on
// Google's side marks it), which website page a code came from (every page
// shares the browser key), a code confirmed on the booking page with no
// booking request after it, or Android code sending failing for real phones
// (their refusals look like the automated traffic's). So a page that breaks before the code is sent
// is caught only by booking-page-unused, and only once enough people visit.
//
// The repository is public: in CI this prints only "ok" or "needs attention"
// and keeps one issue, "The walkthrough booking check needs attention", with
// no counts, rates or rule names in it. The owner sees the details on their
// own machine with `node tool/ci/booking_check.mjs --details` under their
// gcloud login; that mode refuses to run in CI.
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {DAY_MS, accessToken, apiKeys, pointValue, prodProject, timeSeries} from "../lib/cloud_monitoring.mjs";

export const ISSUE_TITLE = "The walkthrough booking check needs attention";
const FOOTER = "\n\n---\n_Posted by the walkthrough booking check workflow (tool/ci/booking_check.mjs). " +
  "Runbook: docs/release_operations.md, \"Walkthrough booking check\"._";
const AUTH_METHOD = "google.cloud.identitytoolkit.v1.AuthenticationService.";
export const WINDOW_DAYS = 14;
export const RECENT_DAYS = 7;
// Keys whose refused code requests are a problem of ours; see code-sending-refused.
export const REFUSAL_KINDS = Object.freeze(["web", "ios"]);
export const RULES = Object.freeze({
  minWebCodesSent: 3,
  minRefusedCodeRequests: 5,
  maxServedShareWhenRefused: 0.2,
  minBookingPageLoads: 15,
});
const RULE_TEXT = Object.freeze({
  "codes-unconfirmed": "The website sent codes and none was confirmed.",
  "code-sending-refused": "Code requests were refused for reasons that are ours to fix.",
  "booking-errors": "bookWalkthrough answered with a server error.",
  "booking-page-unused": "The booking page loaded many times with no code request and no booking request.",
});

/** web, ios, android or other, from an API key's Firebase-made name. */
export function keyKind(displayName) {
  if (/^Browser key\b/iu.test(displayName)) return "web";
  if (/^iOS key\b/iu.test(displayName)) return "ios";
  if (/^Android key\b/iu.test(displayName)) return "android";
  return "other";
}

/**
 * Sums series into {key: {recent, window}}: recent is the last RECENT_DAYS,
 * window all WINDOW_DAYS.
 */
export function totals(series, keyOf, end) {
  const recentStart = end.getTime() - RECENT_DAYS * DAY_MS;
  const rows = {};
  for (const ts of series) {
    const key = keyOf(ts);
    const row = rows[key] ?? (rows[key] = {recent: 0, window: 0});
    for (const point of ts.points ?? []) {
      const value = pointValue(point);
      row.window += value;
      if (Date.parse(point.interval.endTime) > recentStart) row.recent += value;
    }
  }
  return rows;
}

const zero = {recent: 0, window: 0};
const sum = (rows, predicate) => Object.entries(rows).filter(([key]) => predicate(key))
  .reduce((acc, [, row]) => ({recent: acc.recent + row.recent, window: acc.window + row.window}), zero);
const ours = (code) => code === 401 || code === 403 || code === 429 || code >= 500;

/**
 * The rules over the totals. Pure, so every case is testable.
 *
 * @param {object} input
 * @param {Record<string, {recent: number, window: number}>} input.sends Keyed "<kind> <code>".
 * @param {Record<string, {recent: number, window: number}>} input.confirms Keyed "<kind> <code>".
 * @param {Record<string, {recent: number, window: number}>} input.functions Keyed "<service> <code>".
 */
export function assess({sends, confirms, functions}) {
  const kindCode = (key) => ({kind: key.split(" ")[0], code: Number(key.split(" ")[1])});
  const webCodesSent = sum(sends, (key) => key === "web 200").recent;
  const webCodeRequests = sum(sends, (key) => kindCode(key).kind === "web").window;
  const webConfirmed = sum(confirms, (key) => key === "web 200").recent;
  const fired = [];
  if (webCodesSent >= RULES.minWebCodesSent && webConfirmed === 0) fired.push("codes-unconfirmed");
  const kinds = [...new Set(Object.keys(sends).map((key) => kindCode(key).kind))].filter((kind) => kind !== "other");
  const refusedByKind = Object.fromEntries(kinds.map((kind) => {
    const refused = sum(sends, (key) => kindCode(key).kind === kind && ours(kindCode(key).code)).recent;
    const served = sum(sends, (key) => key === `${kind} 200`).recent;
    return [kind, {refused, served}];
  }));
  if (Object.entries(refusedByKind).some(([kind, {refused, served}]) => REFUSAL_KINDS.includes(kind) &&
    refused >= RULES.minRefusedCodeRequests &&
    served / (served + refused) < RULES.maxServedShareWhenRefused)) {
    fired.push("code-sending-refused");
  }
  const service = (name) => (key) => key.split(" ")[0] === name;
  const bookingServerErrors = sum(functions, (key) => service("bookwalkthrough")(key) && Number(key.split(" ")[1]) >= 500).recent;
  if (bookingServerErrors > 0) fired.push("booking-errors");
  const pageLoads = sum(functions, (key) => key === "getwalkthroughslots 200").window;
  const bookingRequests = sum(functions, service("bookwalkthrough")).window;
  if (pageLoads >= RULES.minBookingPageLoads && bookingRequests === 0 && webCodeRequests === 0) {
    fired.push("booking-page-unused");
  }
  return {
    status: fired.length ? "needs attention" : "ok",
    fired,
    details: {
      webCodesSent, webConfirmed, webCodeRequests, refusedByKind, bookingServerErrors, pageLoads, bookingRequests,
      bookings: sum(functions, (key) => key === "bookwalkthrough 200").recent,
      waitlistAccepted: sum(functions, (key) => key === "joinwaitlist 200").recent,
    },
  };
}

/** What to do with the one issue. Public text: no counts, rates or rule names. */
export function decideIssue({assessment, openIssue, runUrl}) {
  if (assessment.status === "ok") {
    return openIssue ? {action: "close", issue: openIssue.number,
      body: `The walkthrough booking check is clean again: ${runUrl}${FOOTER}`} : {action: "none"};
  }
  const body = [
    `The walkthrough booking check needs attention: ${runUrl}`,
    "",
    "The details stay off GitHub. Run `node tool/ci/booking_check.mjs --details` with a gcloud login that can read " +
      "prod's Cloud Monitoring to see which rule fired and the totals behind it.",
  ].join("\n") + FOOTER;
  return openIssue ? {action: "comment", issue: openIssue.number, body} : {action: "open", title: ISSUE_TITLE, body};
}

/** The public log and step-summary line: the verdict and the issue action only. */
export function publicSummary(assessment, decision) {
  return `Walkthrough booking check (prod): ${assessment.status}; issue: ${decision.action}\n`;
}

/** The owner's private view: which rules fired and the totals behind them. */
export function formatDetails(assessment) {
  const d = assessment.details;
  const lines = [
    `Walkthrough booking check (prod): ${assessment.status}`,
    ...assessment.fired.map((rule) => `  fired ${rule}: ${RULE_TEXT[rule]}`),
    "",
    `Last ${RECENT_DAYS} days:`,
    `  website codes sent ${d.webCodesSent}, confirmed ${d.webConfirmed}`,
    ...Object.entries(d.refusedByKind).map(([kind, {refused, served}]) =>
      `  ${kind} code requests sent ${served}, refused for reasons of ours ${refused}` +
      (REFUSAL_KINDS.includes(kind) ? "" : " (not alerted: automated traffic)")),
    `  walkthroughs booked ${d.bookings}, bookWalkthrough server errors ${d.bookingServerErrors}`,
    `  waitlist and host-lead submissions accepted ${d.waitlistAccepted}`,
    `Last ${WINDOW_DAYS} days:`,
    `  booking page loads ${d.pageLoads}, booking requests ${d.bookingRequests}, website code requests ${d.webCodeRequests}`,
  ];
  return `${lines.join("\n")}\n`;
}

/** Reads prod's totals with gcloud's credentials and assesses them. */
export async function collect({end = new Date()} = {}) {
  const project = prodProject();
  const token = accessToken();
  const start = new Date(end.getTime() - WINDOW_DAYS * DAY_MS);
  const kindByCredential = Object.fromEntries((await apiKeys({project, token}))
    .map((key) => [`apikey:${key.uid}`, keyKind(key.displayName)]));
  const auth = async (method) => totals(await timeSeries({project, token, start, end,
    filter: 'metric.type="serviceruntime.googleapis.com/api/request_count" AND resource.type="consumed_api" ' +
      `AND resource.labels.service="identitytoolkit.googleapis.com" AND resource.labels.method="${AUTH_METHOD}${method}"`,
    groupBy: ["resource.labels.credential_id", "metric.labels.response_code"]}),
  (ts) => `${kindByCredential[ts.resource.labels.credential_id] ?? "other"} ${ts.metric.labels.response_code}`, end);
  const functions = totals(await timeSeries({project, token, start, end,
    filter: 'metric.type="run.googleapis.com/request_count" AND resource.type="cloud_run_revision" AND (' +
      ["getwalkthroughslots", "bookwalkthrough", "joinwaitlist"]
        .map((name) => `resource.labels.service_name="${name}"`).join(" OR ") + ")",
    groupBy: ["resource.labels.service_name", "metric.labels.response_code"]}),
  (ts) => `${ts.resource.labels.service_name} ${ts.metric.labels.response_code}`, end);
  return assess({sends: await auth("SendVerificationCode"), confirms: await auth("SignInWithPhoneNumber"), functions});
}

async function main() {
  const inCi = process.env.CI === "true" || process.env.GITHUB_ACTIONS === "true";
  if (process.argv.includes("--details")) {
    assert.ok(!inCi, "--details prints prod totals; run it on your own machine, never in CI.");
    process.stdout.write(formatDetails(await collect()));
    return;
  }
  const repository = process.env.GITHUB_REPOSITORY;
  assert.match(repository ?? "", /^[\w.-]+\/[\w.-]+$/u, "GITHUB_REPOSITORY is required (or pass --details locally)");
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
  // Public log: the verdict only.
  const summary = publicSummary(assessment, decision);
  process.stdout.write(summary);
  if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary);
}

// The totals exist only in the assessment, and only formatDetails prints them,
// so no public message can carry one; a failure prints its own message, never
// a dump of the data it was working on.
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  await main().catch((error) => {
    process.stderr.write(`Walkthrough booking check failed: ${String(error?.message ?? error).slice(0, 1000)}\n`);
    process.exitCode = 1;
  });
}
