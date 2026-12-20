import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {fakeIssueApi} from "../../../tool/lib/github_issues.mjs";
import {alertTitle, classify, settleAlert} from "./metaTrafficAlert.mjs";

const runUrl = "https://github.com/example/repo/actions/runs/1";
const blockA = "Meta traffic permissions block a.test: add it in Events Manager → dataset → Settings → Traffic permissions (pixel 1)";
const blockB = "Meta traffic permissions block b.test: add it in Events Manager → dataset → Settings → Traffic permissions (pixel 1)";
const blocked = (...failures) => ({kind: "blocked", failures});
const writes = state => state.log.filter(([name]) => !["listOpen", "get", "texts"].includes(name));

test("a block opens one issue, and later runs with the same block write nothing", () => {
  const {api, state} = fakeIssueApi();
  assert.deepEqual(settleAlert(api, blocked(blockA), {runUrl}), {action: "opened", issue: 1});
  const opened = writes(state).length;
  for (let run = 0; run < 96; run++) assert.equal(settleAlert(api, blocked(blockA), {runUrl}).action, "kept");
  assert.equal(writes(state).length, opened, "no comment, label or update per run");
  const [issue] = state.issues;
  assert.equal(issue.title, alertTitle);
  assert.deepEqual(issue.comments, []);
  assert.match(issue.body, /#2980/u);
  assert.ok(issue.body.includes(`- ${blockA}`));
});

test("a changed set of blocked hosts rewrites the body in place", () => {
  const {api, state} = fakeIssueApi();
  settleAlert(api, blocked(blockA), {runUrl});
  assert.equal(settleAlert(api, blocked(blockA, blockB), {runUrl}).action, "updated");
  assert.equal(state.issues.length, 1);
  assert.ok(state.issues[0].body.includes(`- ${blockB}`));
  assert.deepEqual(state.issues[0].comments, []);
});

test("an allowed run closes the open alert with one comment, and does nothing when none is open", () => {
  const {api, state} = fakeIssueApi();
  settleAlert(api, blocked(blockA), {runUrl});
  assert.deepEqual(settleAlert(api, {kind: "allowed", failures: []}, {runUrl}), {action: "closed", issue: 1});
  assert.equal(state.issues[0].state, "closed");
  assert.equal(state.issues[0].comments.length, 1);
  const before = writes(state).length;
  assert.deepEqual(settleAlert(api, {kind: "allowed", failures: []}, {runUrl}), {action: "none", issue: null});
  assert.equal(writes(state).length, before);
});

test("Meta not answering neither opens nor closes the alert", () => {
  const {api, state} = fakeIssueApi();
  assert.deepEqual(settleAlert(api, {kind: "unavailable", failures: ["x"]}, {runUrl}), {action: "none", issue: null});
  settleAlert(api, blocked(blockA), {runUrl});
  assert.deepEqual(settleAlert(api, {kind: "unavailable", failures: ["x"]}, {runUrl}), {action: "none", issue: 1});
  assert.equal(state.issues[0].state, "open");
});

test("classifies the check's outcome", async () => {
  assert.equal((await classify(async () => ({}))).kind, "allowed");
  const result = await classify(async () => {throw new Error(`${blockA}\nMeta's pixel configuration for b.test did not load (HTTP 503)`);});
  assert.deepEqual(result, {kind: "blocked", failures: [blockA]}, "the alert lists blocked hosts only");
  assert.equal((await classify(async () => {throw new Error("Meta's pixel configuration for a.test did not load (HTTP 503)");})).kind,
    "unavailable");
});

test("observability runs the alert with issue write access and the files its sparse checkout needs", () => {
  const observability = fs.readFileSync(new URL("../../../.github/workflows/website-production-observability.yml", import.meta.url), "utf8");
  for (const file of ["website/scripts/next/metaTrafficAlert.mjs", "tool/lib/github_issues.mjs"]) {
    assert.ok(observability.includes(`            ${file}\n`), `the sparse checkout includes ${file}`);
  }
  assert.match(observability, /^    permissions:\n      contents: read\n      issues: write\n/mu);
  const step = observability.slice(observability.indexOf("Check Meta lets the pixel run"));
  assert.match(step, /GH_TOKEN: \$\{\{ github\.token \}\}/u);
  assert.match(step, /run: node website\/scripts\/next\/metaTrafficAlert\.mjs$/mu);
});
