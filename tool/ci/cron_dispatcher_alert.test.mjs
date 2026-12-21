import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {DISPATCHES} from "../../infra/cron-dispatcher/src/index.mjs";
import {fakeIssueApi} from "../lib/github_issues.mjs";
import {
  SILENCE_HOURS,
  WATCHDOG_NAME,
  WATCHDOG_WORKFLOW,
  alertTitle,
  dispatcherHeard,
  settleAlert,
  windowStart,
} from "./cron_dispatcher_alert.mjs";
import {scheduledTitle} from "./scheduled_dispatch_gate.mjs";

const now = Date.parse("2026-12-21T01:00:00Z");
const from = windowStart(now);
const runUrl = "https://github.com/example/repo/actions/runs/7";
const onTime = (iso) => ({event: "workflow_dispatch", display_title: "Scheduled run watchdog (scheduled)", created_at: iso});
const dryRun = (iso) => ({event: "workflow_dispatch", display_title: "Scheduled run watchdog", created_at: iso});
const workflow = fs.readFileSync(new URL(`../../.github/workflows/${WATCHDOG_WORKFLOW}`, import.meta.url), "utf8");

test("only an on-time watchdog dispatch inside the last 2 hours counts as the dispatcher", () => {
  assert.equal(SILENCE_HOURS, 2);
  assert.equal(from, Date.parse("2026-12-20T23:00:00Z"));
  assert.equal(dispatcherHeard([onTime("2026-12-21T00:47:05Z")], from), true);
  assert.equal(dispatcherHeard([onTime("2026-12-20T22:47:05Z")], from), false, "older than the window");
  assert.equal(dispatcherHeard([dryRun("2026-12-21T00:30:00Z")], from), false, "a dry run by hand");
  assert.equal(dispatcherHeard([{...onTime("2026-12-21T00:47:05Z"), event: "schedule"}], from), false, "the late fallback");
  assert.equal(dispatcherHeard([], from), false);
});

test("a silent dispatcher opens one alert, and later silent runs keep it without a comment", () => {
  const {api, state} = fakeIssueApi();
  assert.deepEqual(settleAlert(api, {runs: [], from, runUrl}), {action: "opened", issue: 1});
  assert.deepEqual(settleAlert(api, {runs: [dryRun("2026-12-21T00:30:00Z")], from, runUrl}), {action: "kept", issue: 1});
  assert.equal(state.issues.length, 1);
  const [issue] = state.issues;
  assert.equal(issue.title, alertTitle);
  assert.deepEqual(issue.comments, []);
  assert.match(issue.body, /since 2026-12-20T23:00:00\.000Z/u);
  assert.match(issue.body, /infra\/cron-dispatcher\/README\.md/u);
  assert.equal(issue.body.split("\n").find((line) => line.startsWith("Dispatcher history:")),
    `Dispatcher history: #2651. Found by ${runUrl}.`);
});

test("the first run that hears the dispatcher closes the alert with one comment", () => {
  const {api, state} = fakeIssueApi({issues: [{number: 4, title: alertTitle, body: "silent"}]});
  assert.deepEqual(settleAlert(api, {runs: [onTime("2026-12-21T00:47:05Z")], from, runUrl}), {action: "closed", issue: 4});
  assert.equal(state.issues[0].state, "closed");
  assert.equal(state.issues[0].comments.length, 1);
  assert.deepEqual(settleAlert(api, {runs: [onTime("2026-12-21T00:47:05Z")], from, runUrl}), {action: "none", issue: null});
  assert.equal(state.issues[0].comments.length, 1);
});

test("a runs listing that failed neither opens nor closes the alert", () => {
  const quiet = fakeIssueApi();
  assert.deepEqual(settleAlert(quiet.api, {runs: null, from, runUrl}), {action: "none", issue: null});
  assert.equal(quiet.state.issues.length, 0);
  const open = fakeIssueApi({issues: [{number: 2, title: alertTitle, body: "silent"}]});
  assert.deepEqual(settleAlert(open.api, {runs: null, from, runUrl}), {action: "none", issue: 2});
  assert.equal(open.state.issues[0].state, "open");
});

test("two silent runs at once leave one alert open", () => {
  let raced = false;
  const {api, state} = fakeIssueApi({between: (name) => {
    // The other run opens its issue between this run's check and its open.
    if (name === "create" && !raced) {
      raced = true;
      state.issues.push({number: 9, title: alertTitle, body: "other run", comments: [], labels: [], state: "open"});
    }
  }});
  const settled = settleAlert(api, {runs: [], from, runUrl});
  const open = state.issues.filter((issue) => issue.state === "open").map((issue) => issue.number);
  assert.equal(open.length, 1);
  assert.deepEqual(open, [settled.issue]);
});

test("the Worker's watchdog dispatch is the run the alert looks for", () => {
  // The Worker dispatches the watchdog hourly, never as a dry run...
  const entry = DISPATCHES.find((item) => item.workflow === WATCHDOG_WORKFLOW);
  assert.equal(entry.cron, "47 * * * *");
  assert.deepEqual(entry.inputs, {dry_run: "false"});
  // ...and only a dispatch with dry_run off gets the on-time title.
  assert.match(workflow, new RegExp(`^name: ${WATCHDOG_NAME}$`, "mu"));
  assert.ok(workflow.includes("run-name: ${{ github.event_name == 'workflow_dispatch' && !inputs.dry_run && " +
    `'${scheduledTitle(WATCHDOG_NAME)}' || '${WATCHDOG_NAME}' }}`));
});

test("the alert step runs last, whatever the check did, and dry runs write nothing", () => {
  const step = /- name: Alert while the on-time dispatcher is silent\n([\s\S]*)$/u.exec(workflow)?.[1] ?? "";
  assert.ok(step, "the step is the workflow's last");
  assert.match(step, /if: \$\{\{ !cancelled\(\) \}\}/u);
  assert.match(step, /DRY_RUN: \$\{\{ github\.event_name == 'workflow_dispatch' && inputs\.dry_run \}\}/u);
  assert.match(step, /if \[\[ "\$DRY_RUN" == "true" \]\]; then args\+=\(--dry-run\); fi/u);
  assert.match(step, /node tool\/ci\/cron_dispatcher_alert\.mjs "\$\{args\[@\]\}"/u);
  assert.doesNotMatch(step, /continue-on-error/u, "an issue it cannot write fails the run");
});
