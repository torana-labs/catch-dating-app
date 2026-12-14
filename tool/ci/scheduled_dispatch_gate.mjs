#!/usr/bin/env node
// Skips a scheduled run that its on-time dispatch already did (#2651, owner
// decision, 14 Dec 2026). GitHub starts this repository's scheduled runs
// 12-14 hours late, so a Cloudflare Worker (infra/cron-dispatcher) dispatches
// the time-sensitive daily workflows at their cron time instead, with
// `scheduled: true`, which titles the run "<workflow name> (scheduled)". Each
// workflow keeps its `schedule:` as a fallback for a day the Worker misses;
// its gate job runs this, and a scheduled run then works only when no on-time
// dispatch has started since the cron occurrence it stands for. A dispatch
// always runs.
//
//   node tool/ci/scheduled_dispatch_gate.mjs --workflow <file> --title <scheduled run title>
//
// Needs GH_TOKEN, GITHUB_REPOSITORY, GITHUB_EVENT_NAME and, for a schedule
// event, GITHUB_EVENT_PATH (its payload names the cron that fired); writes
// run=true|false and reason=<text> to GITHUB_OUTPUT. Reads the Actions API,
// writes nothing.
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {fileURLToPath} from "node:url";

const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;
/**
 * An on-time dispatch counts from this many minutes before its cron, so a
 * dispatcher whose clock runs a little early still stands in for the schedule.
 */
export const EARLY_MINUTES = 10;

/** The run-name a workflow gives its on-time dispatch (`scheduled: true`). */
export const scheduledTitle = (name) => `${name} (scheduled)`;

/** The latest occurrence at or before `now` of a daily "M H * * *" cron, in UTC milliseconds. */
export function latestOccurrence(cron, now) {
  const match = /^(\d{1,2}) (\d{1,2}) \* \* \*$/u.exec(cron ?? "");
  assert.ok(match, `Only daily "M H * * *" crons are supported, found "${cron}"`);
  const [minute, hour] = [Number(match[1]), Number(match[2])];
  assert.ok(minute < 60 && hour < 24, `Invalid cron "${cron}"`);
  const day = new Date(now);
  const today = Date.UTC(day.getUTCFullYear(), day.getUTCMonth(), day.getUTCDate(), hour, minute);
  return today <= now ? today : today - DAY;
}

/** Whether a run is an on-time dispatch titled `title` created from `from` (milliseconds) on. */
export const isOnTimeDispatch = (run, title, from) => run?.event === "workflow_dispatch" &&
  run.display_title === title && Date.parse(run.created_at) >= from;

/**
 * Whether this run does the day's work. Pure, so every case is testable.
 *
 * @param {object} input
 * @param {string} input.event GITHUB_EVENT_NAME.
 * @param {string} [input.cron] The cron that fired a scheduled run.
 * @param {string} input.title The on-time dispatch's run title (scheduledTitle).
 * @param {Array<{id:number, event:string, display_title:string, created_at:string}>} input.runs
 *   The workflow's recent dispatched runs on main.
 * @param {number} input.now Milliseconds since the epoch.
 * @returns {{run:boolean, reason:string}}
 */
export function decideScheduledRun({event, cron, title, runs, now}) {
  if (event !== "schedule") return {run: true, reason: `a ${event} run always runs`};
  const occurrence = latestOccurrence(cron, now);
  const at = new Date(occurrence).toISOString();
  const onTime = runs.find((run) => isOnTimeDispatch(run, title, occurrence - EARLY_MINUTES * MINUTE));
  if (onTime) {
    return {run: false, reason: `the on-time dispatch for ${at} already started (run ${onTime.id}, ${onTime.created_at})`};
  }
  return {run: true, reason: `no on-time dispatch for ${at}; this scheduled run does it`};
}

function parseArgs(argv) {
  const args = {};
  for (let index = 0; index < argv.length; index += 2) {
    const [flag, value] = [argv[index], argv[index + 1]];
    assert.ok(value, `${flag} needs a value`);
    if (flag === "--workflow") args.workflow = value;
    else if (flag === "--title") args.title = value;
    else throw new Error(`Unknown argument: ${flag}`);
  }
  assert.match(args.workflow ?? "", /^[\w.-]+\.ya?ml$/u, "--workflow needs a workflow file name");
  assert.ok(args.title, "--title needs the on-time dispatch's run title");
  return args;
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  const repository = process.env.GITHUB_REPOSITORY;
  assert.match(repository ?? "", /^[\w.-]+\/[\w.-]+$/u, "GITHUB_REPOSITORY is required");
  const event = process.env.GITHUB_EVENT_NAME;
  const now = Date.now();
  let decision;
  if (event === "schedule") {
    const payload = JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH, "utf8"));
    // The occurrence can be the previous UTC day, and the dispatch a little before it.
    const from = new Date(latestOccurrence(payload.schedule, now) - EARLY_MINUTES * MINUTE).toISOString().slice(0, 10);
    const listed = spawnSync("gh", ["api",
      `repos/${repository}/actions/workflows/${args.workflow}/runs?branch=main&event=workflow_dispatch&created=%3E%3D${from}&per_page=100`],
    {encoding: "utf8", maxBuffer: 16 * 1024 * 1024});
    assert.equal(listed.status, 0, listed.stderr);
    const runs = JSON.parse(listed.stdout).workflow_runs ?? [];
    decision = decideScheduledRun({event, cron: payload.schedule, title: args.title, runs, now});
  } else {
    decision = decideScheduledRun({event, title: args.title, runs: [], now});
  }
  console.log(`${decision.run ? "Run" : "Skip"}: ${decision.reason}`);
  if (process.env.GITHUB_OUTPUT) {
    fs.appendFileSync(process.env.GITHUB_OUTPUT, `run=${decision.run}\nreason=${decision.reason}\n`);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
