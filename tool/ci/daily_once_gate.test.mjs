import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {decideDailyRun} from "./daily_once_gate.mjs";

const script = fileURLToPath(new URL("./daily_once_gate.mjs", import.meta.url));
const at = (iso) => Date.parse(iso);
const artifact = (name, expired = false) => ({name, expired});

test("the first wake of the day works; later wakes find the artifact and skip", () => {
  const now = at("2026-11-24T00:40:00Z");
  for (const event of ["workflow_run", "schedule"]) {
    assert.deepEqual(decideDailyRun({event, artifacts: [], now}), {run: true, reason: "no run has produced today's artifact yet"});
    assert.deepEqual(decideDailyRun({event, artifacts: [artifact("test-read-map-day-2026-11-24")], now}),
      {run: false, reason: "test-read-map-day-2026-11-24 already exists"});
  }
  // An expired artifact is gone: the day's work is owed again.
  assert.equal(decideDailyRun({event: "schedule", artifacts: [artifact("x", true)], now}).run, true);
});

test("a dispatch always works, whatever exists and whatever the hour", () => {
  assert.deepEqual(decideDailyRun({event: "workflow_dispatch", artifacts: [artifact("x")], now: at("2026-11-24T00:10:00Z"),
    notBeforeHour: 2}), {run: true, reason: "dispatched by hand"});
});

test("the on-time dispatcher's dispatch (scheduled) is gated like the schedule it stands in for", () => {
  const now = at("2026-11-24T05:17:00Z");
  assert.deepEqual(decideDailyRun({event: "workflow_dispatch", scheduledDispatch: true, artifacts: [], now, notBeforeHour: 2}),
    {run: true, reason: "no run has produced today's artifact yet"});
  assert.equal(decideDailyRun({event: "workflow_dispatch", scheduledDispatch: true,
    artifacts: [artifact("proof-reuse-daily-2026-11-23")], now, notBeforeHour: 2}).run, false);
  assert.equal(decideDailyRun({event: "workflow_dispatch", scheduledDispatch: true, artifacts: [],
    now: at("2026-11-24T01:00:00Z"), notBeforeHour: 2}).run, false);
  for (const file of ["test-read-map.yml", "proof-reuse-daily.yml"]) {
    const source = fs.readFileSync(new URL(`../../.github/workflows/${file}`, import.meta.url), "utf8");
    assert.match(source, /^ {2}workflow_dispatch:\n {4}inputs:\n(?: {6}date:\n(?: {8}.*\n)+)? {6}scheduled:\n/mu, file);
    assert.match(source, /SCHEDULED_DISPATCH: \$\{\{ inputs\.scheduled == true \}\}\n {8}run: node tool\/ci\/daily_once_gate\.mjs /u, file);
  }
});

test("--not-before-hour holds early wakes back so the previous day can settle", () => {
  const early = decideDailyRun({event: "workflow_run", artifacts: [], now: at("2026-11-24T01:59:59Z"), notBeforeHour: 2});
  assert.deepEqual(early, {run: false, reason: "before 2:00 UTC"});
  assert.equal(decideDailyRun({event: "workflow_run", artifacts: [], now: at("2026-11-24T02:00:00Z"), notBeforeHour: 2}).run, true);
  assert.throws(() => decideDailyRun({event: "push", artifacts: [], now: 0}), /Unexpected event push/u);
});

test("the CLI asks the Actions API for the exact artifact name and writes its outputs", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "daily-gate-"));
  try {
    const bin = path.join(dir, "bin");
    fs.mkdirSync(bin);
    fs.writeFileSync(path.join(bin, "gh"), `#!/usr/bin/env node
const endpoint = process.argv.at(-1);
require("node:fs").appendFileSync(${JSON.stringify(path.join(dir, "calls"))}, endpoint + "\\n");
const exists = endpoint.includes("name=proof-reuse-daily-2026-11-23&");
console.log(JSON.stringify({artifacts: exists ? [{name: "proof-reuse-daily-2026-11-23", expired: false},
  {name: "proof-reuse-daily-2026-11-23-other", expired: false}] : [{name: "near-miss", expired: false}]}));
`, {mode: 0o755});
    let runs = 0;
    const run = (name, event, extra = {}) => {
      const output = path.join(dir, `out-${name}-${runs += 1}`);
      const result = spawnSync(process.execPath, [script, "--artifact", name], {encoding: "utf8",
        env: {...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`, GITHUB_REPOSITORY: "example-org/example-repo",
          GITHUB_EVENT_NAME: event, GITHUB_OUTPUT: output, SCHEDULED_DISPATCH: "", ...extra}});
      assert.equal(result.status, 0, result.stderr);
      return fs.readFileSync(output, "utf8");
    };
    assert.match(run("proof-reuse-daily-2026-11-23", "schedule"), /^run=false\nreason=proof-reuse-daily-2026-11-23 already exists\n$/u);
    // Only an exact name counts.
    assert.match(run("test-read-map-day-2026-11-24", "workflow_run"), /^run=true\n/u);
    // SCHEDULED_DISPATCH=true gates a dispatch; without it a dispatch always runs.
    assert.match(run("proof-reuse-daily-2026-11-23", "workflow_dispatch", {SCHEDULED_DISPATCH: "true"}),
      /^run=false\nreason=proof-reuse-daily-2026-11-23 already exists\n$/u);
    assert.match(run("proof-reuse-daily-2026-11-23", "workflow_dispatch"), /^run=true\nreason=dispatched by hand\n$/u);
    assert.deepEqual(fs.readFileSync(path.join(dir, "calls"), "utf8").trim().split("\n"), [
      "repos/example-org/example-repo/actions/artifacts?name=proof-reuse-daily-2026-11-23&per_page=100",
      "repos/example-org/example-repo/actions/artifacts?name=test-read-map-day-2026-11-24&per_page=100",
      "repos/example-org/example-repo/actions/artifacts?name=proof-reuse-daily-2026-11-23&per_page=100",
      "repos/example-org/example-repo/actions/artifacts?name=proof-reuse-daily-2026-11-23&per_page=100",
    ]);
    const bad = spawnSync(process.execPath, [script, "--artifact", "a b"], {encoding: "utf8"});
    assert.notEqual(bad.status, 0);
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }
});

/*
 * The daily prod watches (App Check watch, Walkthrough booking check) are
 * report-only checks whose late fallback schedule must never hide a missed
 * day: their marker is uploaded only after the check succeeded, so the gate
 * skips a day that was done and nothing else. The rules the simulation below
 * follows are read from each workflow first, so it is the workflow's
 * behavior, not a copy of it.
 */
const prodWatches = [
  {file: "app-check-watch.yml", job: "watch", marker: "app-check-watch-day", check: "node tool/ci/app_check_watch.mjs"},
  {file: "booking-check.yml", job: "check", marker: "booking-check-day", check: "node tool/ci/booking_check.mjs"},
];
const gatedWake = "github.event_name == 'schedule' || inputs.scheduled == true";

/** The job's block of the workflow: from `  <job>:` to the next job or the end. */
function jobBlock(source, job) {
  const start = source.indexOf(`\n  ${job}:\n`);
  assert.ok(start >= 0, `job ${job}`);
  const rest = source.slice(start + 1);
  const next = rest.slice(1).search(/\n {2}[\w-]+:\n/u);
  return next < 0 ? rest : rest.slice(0, next + 2);
}

test("the daily prod watches: the gate decides the on-time dispatch and the schedule, and fails open", () => {
  for (const {file, job, marker} of prodWatches) {
    const source = fs.readFileSync(new URL(`../../.github/workflows/${file}`, import.meta.url), "utf8");
    assert.match(source, /^ {2}workflow_dispatch:\n {4}inputs:\n {6}scheduled:\n(?: {8}.*\n)+/mu, file);
    assert.match(source, new RegExp(String.raw`SCHEDULED_DISPATCH: \$\{\{ inputs\.scheduled == true \}\}\n {8}run: node tool/ci/daily_once_gate\.mjs --artifact "${marker}-\$DAY"\n`, "u"), file);
    const check = jobBlock(source, job);
    assert.match(check, /^ {4}needs: gate$/mu, file);
    // Only the gate's own "false" skips; a failed gate leaves run empty and the check runs.
    const condition = check.match(/^ {4}if: \$\{\{ (.+) \}\}$/mu)?.[1];
    assert.equal(condition, "!cancelled() && github.ref == 'refs/heads/main' && needs.gate.outputs.run != 'false'", file);
  }
});

test("the daily prod watches: a late fallback skips after a completed on-time run, and runs if it failed or never started", () => {
  for (const {file, job, marker, check} of prodWatches) {
    const source = fs.readFileSync(new URL(`../../.github/workflows/${file}`, import.meta.url), "utf8");
    const steps = jobBlock(source, job).split(/\n(?= {6}- )/u);
    const checkAt = steps.findIndex((step) => step.includes(`run: ${check}`));
    const markerAt = steps.findIndex((step) => step.includes("actions/upload-artifact@"));
    assert.ok(checkAt > 0 && markerAt > checkAt, `${file}: the marker is uploaded after the check`);
    // Every step from the check on runs only if the steps before it succeeded:
    // no always(), failure() or continue-on-error lets a failed check upload the marker.
    for (const step of steps.slice(checkAt)) assert.doesNotMatch(step, /always\(\)|failure\(\)|continue-on-error/u, file);
    for (const step of steps.slice(checkAt + 1)) assert.ok(step.includes(`if: \${{ ${gatedWake} }}`), `${file}: only gated wakes mark the day`);
    assert.ok(steps[markerAt].includes(`name: ${marker}-\${{ env.MARKER }}`), file);

    // A UTC day of wakes, as the workflow handles them.
    const day = "2026-12-23";
    const simulate = (wakes) => {
      const artifacts = [];
      return wakes.map(({event, scheduledDispatch = false, checkSucceeds = true, hour}) => {
        const {run} = decideDailyRun({event, scheduledDispatch, artifacts, now: Date.parse(`${day}T${hour}:00Z`)});
        const marks = event === "schedule" || scheduledDispatch;
        if (run && checkSucceeds && marks) artifacts.push(artifact(`${marker}-${day}`));
        return run;
      });
    };
    const onTime = (checkSucceeds) => ({event: "workflow_dispatch", scheduledDispatch: true, checkSucceeds, hour: "04:23"});
    const lateFallback = {event: "schedule", hour: "11:51"};
    assert.deepEqual(simulate([onTime(true), lateFallback]), [true, false], `${file}: done on time, the fallback skips`);
    assert.deepEqual(simulate([onTime(false), lateFallback]), [true, true], `${file}: the on-time check failed, the fallback runs`);
    assert.deepEqual(simulate([lateFallback]), [true], `${file}: the Worker missed the day, the fallback runs`);
    // A run by hand works at any time, before or after the day's check, and never stands in for it.
    const byHand = (hour) => ({event: "workflow_dispatch", hour});
    assert.deepEqual(simulate([byHand("02:00"), onTime(true), byHand("05:00"), lateFallback]), [true, true, true, false], file);
  }
});
