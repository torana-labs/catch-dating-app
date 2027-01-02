import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {EARLY_MINUTES, decideFromApi, decideScheduledRun, latestOccurrence, scheduledTitle} from "./scheduled_dispatch_gate.mjs";

const script = fileURLToPath(new URL("./scheduled_dispatch_gate.mjs", import.meta.url));
const workflow = (name) => fs.readFileSync(new URL(`../../.github/workflows/${name}`, import.meta.url), "utf8");
const at = (iso) => Date.parse(iso);
const title = scheduledTitle("Deploy backend");
const cron = "13 21 * * *";
const dispatched = (iso, extra = {}) => ({id: 7, event: "workflow_dispatch", display_title: title, created_at: iso, ...extra});
const decide = (now, runs) => decideScheduledRun({event: "schedule", cron, title, runs, now: at(now)});

test("the on-time dispatch's title is the workflow name with (scheduled)", () => {
  assert.equal(title, "Deploy backend (scheduled)");
});

test("a dispatch always runs: the on-time dispatch itself, and any run by hand", () => {
  for (const event of ["workflow_dispatch", "workflow_run", "push"]) {
    assert.deepEqual(decideScheduledRun({event, title, runs: [dispatched("2026-12-14T21:13:01Z")], now: at("2026-12-14T21:13:05Z")}),
      {run: true, reason: `a ${event} run always runs`});
  }
});

test("a late scheduled run skips when its occurrence's on-time dispatch already started", () => {
  // GitHub starts the 21:13 schedule 12-14 hours late; the Worker dispatched at 21:13.
  const late = decide("2026-12-15T09:40:00Z", [dispatched("2026-12-14T21:13:02Z")]);
  assert.equal(late.run, false);
  assert.match(late.reason, /on-time dispatch for 2026-12-14T21:13:00\.000Z already started \(run 7, /u);
  // Even a scheduled run that started on time finds a dispatch from that minute.
  assert.equal(decide("2026-12-14T21:13:40Z", [dispatched("2026-12-14T21:13:02Z")]).run, false);
});

test("with no on-time dispatch for its occurrence, the scheduled run does the work", () => {
  assert.deepEqual(decide("2026-12-15T09:40:00Z", []),
    {run: true, reason: "no on-time dispatch for 2026-12-14T21:13:00.000Z; this scheduled run does it"});
  for (const [label, run] of [
    ["the previous day's dispatch", dispatched("2026-12-13T21:13:02Z")],
    ["a dispatch by hand, titled as the workflow", dispatched("2026-12-14T21:20:00Z", {display_title: "Deploy backend"})],
    ["another event with the title", dispatched("2026-12-14T21:20:00Z", {event: "schedule"})],
    ["a dispatch more than EARLY_MINUTES before the cron", dispatched(new Date(at("2026-12-14T21:13:00Z") -
      (EARLY_MINUTES * 60 + 1) * 1000).toISOString())],
  ]) assert.equal(decide("2026-12-15T09:40:00Z", [run]).run, true, label);
  // A dispatcher clock a little early still counts.
  assert.equal(decide("2026-12-15T09:40:00Z", [dispatched("2026-12-14T21:12:30Z")]).run, false);
});

test("a simulated week: the Worker dispatches on time, and every late fallback skips except on the day it missed", () => {
  const runs = [];
  const worked = [];
  for (let day = 14; day <= 20; day += 1) {
    const occurrence = `2026-12-${day}T21:13:00Z`;
    // The Worker misses the 17th (a GitHub outage, a lapsed token).
    if (day !== 17) runs.push(dispatched(`2026-12-${day}T21:13:03Z`, {id: day}));
    const fallback = new Date(at(occurrence) + 12.5 * 60 * 60 * 1000).toISOString();
    if (decide(fallback, runs).run) worked.push(fallback);
  }
  assert.deepEqual(worked, ["2026-12-18T09:43:00.000Z"]);
});

test("a failed read fails open: the scheduled run works and the reason names the error", () => {
  const input = {repository: "example-org/example-repo", workflow: "backend-deploy.yml", title, now: at("2026-12-15T09:40:00Z"),
    readPayload: () => ({schedule: cron})};
  // A good read still decides as usual, from the right window.
  const asked = [];
  const skipped = decideFromApi({...input, listRuns: (endpoint) => {
    asked.push(endpoint);
    return {workflow_runs: [dispatched("2026-12-14T21:13:02Z")]};
  }});
  assert.equal(skipped.run, false);
  assert.deepEqual(asked, ["repos/example-org/example-repo/actions/workflows/backend-deploy.yml/runs?branch=main&event=workflow_dispatch&created=%3E%3D2026-12-14&per_page=100"]);
  for (const [label, override, pattern] of [
    ["a rate limit", {listRuns: () => { throw new Error("gh: API rate limit exceeded (HTTP 403)\nmore detail"); }},
      /\(gh: API rate limit exceeded \(HTTP 403\)\)/u],
    ["a server error", {listRuns: () => { throw new Error("HTTP 502: Bad Gateway"); }}, /HTTP 502: Bad Gateway/u],
    ["a garbled response", {listRuns: () => JSON.parse("<html>")}, /JSON/u],
    ["an unreadable payload", {readPayload: () => { throw new Error("ENOENT: no such file"); }}, /ENOENT/u],
    ["a payload with no cron", {readPayload: () => ({}), listRuns: () => ({workflow_runs: []})}, /daily/u],
  ]) {
    const decision = decideFromApi({...input, listRuns: () => ({workflow_runs: []}), ...override});
    assert.equal(decision.run, true, label);
    assert.equal(decision.failedOpen, true, label);
    assert.match(decision.reason, /^could not read the on-time dispatches \(.+\), so this scheduled run does the work$/u, label);
    assert.match(decision.reason, pattern, label);
    assert.doesNotMatch(decision.reason, /\n/u, label);
  }
});

test("latestOccurrence reads daily crons only", () => {
  assert.equal(new Date(latestOccurrence(cron, at("2026-12-15T09:40:00Z"))).toISOString(), "2026-12-14T21:13:00.000Z");
  assert.equal(new Date(latestOccurrence(cron, at("2026-12-14T21:13:00Z"))).toISOString(), "2026-12-14T21:13:00.000Z");
  assert.throws(() => latestOccurrence("47 * * * *", 0), /daily/u);
  assert.throws(() => decideScheduledRun({event: "schedule", title, runs: [], now: 0}), /daily/u);
});

test("each gated workflow: a read-only gate on schedule only, titled as its on-time run, before any work", () => {
  for (const [file, firstJobs] of [
    ["backend-deploy.yml", ["pick"]],
    ["mobile-beta.yml", ["plan"]],
    ["data-validation.yml", ["validate"]],
  ]) {
    const source = workflow(file);
    const name = source.match(/^name: (.+)$/mu)[1];
    const jobs = source.slice(source.indexOf("\njobs:\n"));
    const gate = jobs.slice(jobs.indexOf("  on-time:\n"), jobs.indexOf("\n\n", jobs.indexOf("  on-time:\n")));
    assert.match(gate, /^ {4}if: \$\{\{ github\.event_name == 'schedule' \}\}$/mu, file);
    assert.match(gate, /^ {4}permissions:\n {6}actions: read\n {6}contents: read\n {4}outputs:/mu, file);
    assert.ok(gate.includes(`run: node tool/ci/scheduled_dispatch_gate.mjs --workflow ${file} --title "${scheduledTitle(name)}"`), file);
    assert.doesNotMatch(gate, /write/u, file);
    assert.match(source, new RegExp(`^run-name: \\$\\{\\{ inputs\\.scheduled && '${scheduledTitle(name).replace(/[.*+?^${}()|[\]\\]/gu, "\\$&")}' \\|\\| '${name}' \\}\\}$`, "mu"), file);
    for (const job of firstJobs) {
      const block = jobs.slice(jobs.indexOf(`\n  ${job}:\n`));
      assert.match(block, /^ {4}needs: on-time$/mu, `${file} ${job}`);
      // A skipped gate (any dispatch) lets the job run; a scheduled run needs the gate's yes.
      assert.match(block.slice(0, block.indexOf("runs-on:")), /!cancelled\(\)[\s\S]*github\.event_name (?:==|!=) 'schedule'[\s\S]*needs\.on-time\.outputs\.run == 'true'/u,
        `${file} ${job}`);
    }
  }
});

test("Deploy backend: the on-time dispatch takes the scheduled path, and ignores the manual inputs", () => {
  const source = workflow("backend-deploy.yml");
  assert.match(source, /github\.event_name == 'workflow_dispatch' && inputs\.scheduled\) \}\}\n {4}runs-on: ubuntu-latest/u);
  assert.equal(source.split("(github.event_name == 'schedule' || inputs.scheduled) &&").length - 1, 2);
  assert.equal(source.split("github.event_name == 'workflow_dispatch' && !inputs.scheduled && inputs.environment ==").length - 1, 2);
  assert.equal(source.split("full: ${{ inputs.full == true && !inputs.scheduled }}").length - 1, 2);
  assert.equal(source.split("functions: ${{ !inputs.scheduled && inputs.functions || '' }}").length - 1, 2);
});

test("Mobile Beta: the on-time dispatch builds both apps and platforms only on change, and a skipped run is no build", () => {
  const source = workflow("mobile-beta.yml");
  assert.match(source, /APP: \$\{\{ !inputs\.scheduled && inputs\.app \|\| 'both' \}\}/u);
  assert.match(source, /PLATFORM: \$\{\{ !inputs\.scheduled && inputs\.platform \|\| 'both' \}\}/u);
  assert.match(source, /ANDROID_UPLOAD: \$\{\{ github\.event_name != 'workflow_dispatch' \|\| inputs\.scheduled \|\| inputs\.android_upload \}\}/u);
  assert.match(source, /NIGHTLY: \$\{\{ github\.event_name == 'schedule' \|\| inputs\.scheduled \}\}/u);
  assert.match(source, /if \[\[ "\$NIGHTLY" == true \]\]; then/u);
  assert.doesNotMatch(source, /EVENT_NAME/u);
  // The last build skips runs whose plan job the gate skipped.
  // mobile_release_gate.test.mjs runs the filter that decides it.
  assert.match(source, /\[\.jobs\[\] \| select\(\.name == "Decide what to build"\) \| \.conclusion\] == \["success"\]/u);
  assert.match(source, /if \[\[ "\$built" == true \]\]; then last="\$sha"; break; fi/u);
});

test("the CLI reads the cron from the schedule payload, lists that window's dispatches and writes its outputs", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "scheduled-gate-"));
  try {
    const bin = path.join(dir, "bin");
    fs.mkdirSync(bin);
    fs.writeFileSync(path.join(bin, "gh"), `#!/usr/bin/env node
const endpoint = process.argv.at(-1);
require("node:fs").appendFileSync(${JSON.stringify(path.join(dir, "calls"))}, endpoint + "\\n");
console.log(JSON.stringify({workflow_runs: JSON.parse(process.env.FAKE_RUNS)}));
`, {mode: 0o755});
    const event = path.join(dir, "event.json");
    // A cron for one minute ago, so the occurrence is now's and the window is today.
    const now = new Date(Date.now() - 60 * 1000);
    const schedule = `${now.getUTCMinutes()} ${now.getUTCHours()} * * *`;
    fs.writeFileSync(event, JSON.stringify({schedule}));
    const occurrence = latestOccurrence(schedule, Date.now());
    const run = (eventName, runs) => {
      const output = path.join(dir, `out-${eventName}-${runs.length}`);
      const result = spawnSync(process.execPath, [script, "--workflow", "backend-deploy.yml", "--title", title], {encoding: "utf8",
        env: {...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`, GITHUB_REPOSITORY: "example-org/example-repo",
          GITHUB_EVENT_NAME: eventName, GITHUB_EVENT_PATH: event, GITHUB_OUTPUT: output, FAKE_RUNS: JSON.stringify(runs)}});
      assert.equal(result.status, 0, result.stderr);
      return fs.readFileSync(output, "utf8");
    };
    assert.match(run("schedule", []), /^run=true\nreason=no on-time dispatch for /u);
    assert.match(run("schedule", [dispatched(new Date(occurrence + 2000).toISOString())]), /^run=false\nreason=the on-time dispatch for /u);
    assert.match(run("workflow_dispatch", []), /^run=true\nreason=a workflow_dispatch run always runs\n$/u);
    const from = new Date(occurrence - EARLY_MINUTES * 60 * 1000).toISOString().slice(0, 10);
    // A dispatch lists nothing.
    assert.deepEqual(fs.readFileSync(path.join(dir, "calls"), "utf8").trim().split("\n"), Array(2).fill(
      `repos/example-org/example-repo/actions/workflows/backend-deploy.yml/runs?branch=main&event=workflow_dispatch&created=%3E%3D${from}&per_page=100`));
    // gh failing (a rate limit, a 5xx, no network) fails open: run=true, a warning, exit 0.
    fs.writeFileSync(path.join(bin, "gh"), "#!/bin/sh\necho 'HTTP 503: Service Unavailable' >&2\nexit 1\n", {mode: 0o755});
    const output = path.join(dir, "out-failed");
    const failed = spawnSync(process.execPath, [script, "--workflow", "backend-deploy.yml", "--title", title], {encoding: "utf8",
      env: {...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`, GITHUB_REPOSITORY: "example-org/example-repo",
        GITHUB_EVENT_NAME: "schedule", GITHUB_EVENT_PATH: event, GITHUB_OUTPUT: output}});
    assert.equal(failed.status, 0, failed.stderr);
    assert.match(failed.stdout, /^::warning title=On-time dispatch check failed::could not read the on-time dispatches \(HTTP 503: Service Unavailable\)/mu);
    assert.equal(fs.readFileSync(output, "utf8"),
      "run=true\nreason=could not read the on-time dispatches (HTTP 503: Service Unavailable), so this scheduled run does the work\n");
    const bad = spawnSync(process.execPath, [script, "--workflow", "a b", "--title", title], {encoding: "utf8"});
    assert.notEqual(bad.status, 0);
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }
});
