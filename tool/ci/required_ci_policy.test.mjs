import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import test from "node:test";
import {extractSteps} from "../harness/lib/workflow_steps.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const ci = fs.readFileSync(path.join(root, ".github/workflows/ci.yml"), "utf8");
const required = ci.slice(ci.indexOf("\n  required:\n"));
assert.ok(required.startsWith("\n  required:\n"), "missing Required CI job");
const steps = extractSteps(`jobs:\n${required}`);
function command(name) {
  const step = steps.find((entry) => entry.name === name);
  assert.ok(step?.run, `missing Required CI command ${name}`);
  return step.run;
}
const selectedLanes = ["tools", "contracts", "functions", "firestore-rules", "flutter",
  "visual-integration", "admin", "marketing", "capture-freshness", "operations", "docs-policy", "app-builds",
  "workflow-lint"];
// Sprint floor (owner, 8 Nov 2026): app-builds runs and reports but never
// gates Required CI. The other three gate in the merge queue, the first and
// only run of them before main, and only report on main and the nightly.
const queueOnlyGates = ["tools", "operations", "docs-policy"];
const reportingLanes = ["app-builds"];
const gatingLanes = selectedLanes.filter((lane) => ![...reportingLanes, ...queueOnlyGates].includes(lane));
// Plan targets by the lane that owns them.
const buildTargets = ["flutter_build_android", "flutter_build_ios", "flutter_build_web", "flutter_web_smoke"];
const queueOnlyTargets = ["docs", "policy_docs", "operations", "tools"];
const dependencies = [...required.matchAll(/^      - ([a-z-]+)$/gmu)].map((match) => match[1]);
const graph = JSON.parse(fs.readFileSync(path.join(root, "tool/harness/component_graph.json"), "utf8"));
const successfulNeeds = () => {
  const needs = Object.fromEntries(dependencies.map((job) =>
    [job, {result: "success"}]));
  needs.plan.outputs = {mode: "merge_group", ...Object.fromEntries(graph.targets.map(target => [target, "false"]))};
  return needs;
};
// Each event plans in its own mode; Required CI refuses any other pairing.
const NIGHTLY = {EVENT_NAME: "workflow_dispatch", NIGHTLY: "true"};
const PUSH = {EVENT_NAME: "push", GITHUB_REF: "refs/heads/main"};
const modeOf = {pull_request: "pr", merge_group: "merge_group", push: "main", workflow_dispatch: "nightly"};
function run(name, env = {}, cwd = root) {
  const event = env.EVENT_NAME ?? "merge_group";
  const needs = env.NEEDS_JSON ? JSON.parse(env.NEEDS_JSON) : successfulNeeds();
  if (needs.plan?.outputs && !env.KEEP_MODE) needs.plan.outputs.mode = modeOf[event];
  return spawnSync("bash", ["-e", "-o", "pipefail", "-c", command(name)], {
    cwd, encoding: "utf8", timeout: 10000,
    env: {...process.env, NODE_OPTIONS: "", EVENT_NAME: event, ...env, NEEDS_JSON: JSON.stringify(needs)},
  });
}
function passed(result) {
  assert.equal(result.status, 0, result.stderr || result.stdout || result.error?.message);
}
function failed(result) {
  assert.notEqual(result.status, 0, result.stdout);
  assert.equal(result.error, undefined);
}

test("Required CI retains every automated dependency without the human source gate", () => {
  assert.deepEqual([...dependencies].sort(),
    ["plan", "source-preflight", ...queueOnlyGates, ...gatingLanes, "semantic-checks"].sort());
  assert.doesNotMatch(ci, /backend-review|Backend source review|BACKEND_REVIEW_REQUIRED/u);
  passed(run("Require every selected lane"));
  const needs = successfulNeeds();
  for (const lane of gatingLanes) needs[lane].result = "skipped";
  passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)}));
});

test("Sprint floor: app builds never gate, but their selection output still must exist", () => {
  for (const lane of reportingLanes) assert.ok(!dependencies.includes(lane), lane);
  // A full nightly run selects every lane; it passes once the gating lanes pass.
  const full = successfulNeeds();
  for (const target of graph.targets) full.plan.outputs[target] = "true";
  passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(full), ...NIGHTLY}));
  passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(full)}));
  for (const target of [...buildTargets, ...queueOnlyTargets]) {
    const missing = structuredClone(full);
    delete missing.plan.outputs[target];
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(missing), ...NIGHTLY}));
  }
});

test("tools, operations and docs-policy gate the merge queue, and only report on main and the nightly", () => {
  for (const lane of queueOnlyGates) {
    for (const result of ["failure", "cancelled"]) {
      const needs = successfulNeeds();
      needs[lane].result = result;
      const queue = run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)});
      failed(queue);
      assert.match(queue.stdout, new RegExp(`${lane}=${result}`, "u"));
      for (const env of [NIGHTLY, PUSH]) passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...env}));
    }
  }
  for (const target of queueOnlyTargets) {
    const needs = successfulNeeds();
    for (const lane of queueOnlyGates) needs[lane].result = "skipped";
    needs.plan.outputs[target] = "true";
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)}));
  }
});

test("a plan that deferred its lanes passes only on a pull request, never in the merge queue or on main", () => {
  // A pull request's plan selects no lane; the same skipped jobs under any
  // other event mean the lanes never ran.
  const deferred = successfulNeeds();
  for (const lane of ["source-preflight", ...queueOnlyGates, ...gatingLanes]) {
    if (lane !== "workflow-lint") deferred[lane].result = "skipped";
  }
  deferred.plan.outputs.mode = "pr";
  const attempt = (env) => run("Require every selected lane", {NEEDS_JSON: JSON.stringify(deferred), KEEP_MODE: "1", ...env});
  passed(attempt({EVENT_NAME: "pull_request"}));
  for (const env of [{EVENT_NAME: "merge_group"}, PUSH, NIGHTLY, {...PUSH, QUEUE_RUN: "123"}]) {
    const refused = attempt(env);
    failed(refused);
    assert.match(refused.stdout, /cannot pass on a plan made in 'pr' mode/u);
  }
  for (const [event, mode] of [["pull_request", "merge_group"], ["merge_group", "main"], ["merge_group", "nightly"],
    ["push", "merge_group"], ["merge_group", ""], ["", "pr"], ["schedule", "nightly"]]) {
    const needs = successfulNeeds();
    needs.plan.outputs.mode = mode;
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), KEEP_MODE: "1", EVENT_NAME: event}));
  }
});

for (const lane of gatingLanes) {
  for (const result of ["failure", "cancelled"]) {
    test(`Required CI rejects ${lane}=${result}`, () => {
      const needs = successfulNeeds();
      needs[lane].result = result;
      const output = run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)});
      failed(output);
      assert.match(output.stdout, new RegExp(`${lane}=${result}`, "u"));
    });
  }
}

for (const result of ["failure", "cancelled", "skipped", "", undefined]) {
  test(`Required CI rejects planning without success (${String(result)})`, () => {
    const needs = successfulNeeds();
    if (result === undefined) delete needs.plan;
    else needs.plan.result = result;
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)}));
  });
}

test("Every ready PR validates in parallel; drafts wait until marked ready", () => {
  // The merge queue validates the exact combined source before main moves, so
  // PR validation needs no exclusive admission label or live main recheck.
  assert.doesNotMatch(ci, /ci:admitted|pr_ci_admission|admission/iu);
  const plan = ci.slice(ci.indexOf("\n  plan:\n"), ci.indexOf("\n  source-preflight:\n"));
  assert.match(plan,
    /^    if: \$\{\{ !cancelled\(\) && \(github\.event_name != 'pull_request' \|\| !github\.event\.pull_request\.draft\) \}\}$/mu);
  assert.doesNotMatch(plan, /^    needs:/mu, "planning must not wait for any gate");
  assert.match(required, /^    name: Required CI$/mu);
  assert.match(required,
    /^    if: \$\{\{ !cancelled\(\) && !\(github\.event_name == 'pull_request' && github\.event\.pull_request\.draft\) \}\}$/mu);
  assert.match(ci, /^  group: ci-\$\{\{ github\.event_name \}\}\$\{\{ inputs\.website && '-website' \|\| '' \}\}-\$\{\{ github\.event_name == 'pull_request' && github\.event\.pull_request\.number \|\|/mu);
  // Only PR runs cancel. A newer merge to main replaces only the pending main
  // run, never a running one; merge-queue groups never cancel.
  assert.match(ci, /^  cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \}\}$/mu);
  assert.doesNotMatch(ci, /^  queue: max$/mu, "queue: max would keep every pending main run");
});

test("Required CI on main needs no delivery artifacts or release authority", () => {
  // Main delivery planning, the Firebase package and the v3 authority existed
  // only for the retired mobile release workflow.
  for (const retired of [/finalize-plan/u, /package-firebase/u, /harness-success/u,
    /ci-delivery-authority/u, /firebase-delivery-/u, /deploy_required|DEPLOY_REQUIRED/u]) {
    assert.doesNotMatch(ci, retired);
  }
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-required-main-"));
  try {
    // A gh call would fail; Required CI on main reads only this run's needs.
    const gh = path.join(directory, "gh");
    fs.writeFileSync(gh, "#!/bin/sh\nexit 99\n", {mode: 0o755});
    passed(run("Require every selected lane", {PATH: `${directory}:${process.env.PATH}`,
      EVENT_NAME: "push", GITHUB_REF: "refs/heads/main"}));
  } finally {
    fs.rmSync(directory, {recursive: true, force: true});
  }
});

for (const target of graph.targets) {
  test(`Required CI rejects selected but skipped ${target} in the queue and the nightly`, () => {
    const needs = successfulNeeds();
    for (const lane of gatingLanes) needs[lane].result = "skipped";
    needs.plan.outputs[target] = "true";
    if ([...buildTargets, ...queueOnlyTargets].includes(target)) {
      // Sprint floor: outside the queue a reporting lane's target does not gate.
      passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...NIGHTLY}));
      return;
    }
    for (const env of [{EVENT_NAME: "pull_request"}, {EVENT_NAME: "merge_group"}, NIGHTLY]) {
      const output = run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...env});
      failed(output);
      assert.match(output.stderr, new RegExp(`Selected lane ${target} lacks successful execution`));
    }
    // Positive controls ensure each declared target is understood by the gate.
    const passedNeeds = successfulNeeds();
    passedNeeds.plan.outputs[target] = "true";
    passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(passedNeeds)}));
    delete passedNeeds.plan.outputs[target];
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(passedNeeds)}));
  });
}


for (const result of ["failure", "cancelled", "skipped", undefined]) {
  test(`Required CI rejects incomplete source preflight (${result})`, () => {
    const needs = successfulNeeds();
    if (result === undefined) delete needs["source-preflight"];
    else needs["source-preflight"].result = result;
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs)}));
  });
}

test("only a pull request or the website train's validation leaves out the source preflight", () => {
  const needs = successfulNeeds();
  needs["source-preflight"].result = "skipped";
  const attempt = (env) => run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...env});
  passed(attempt({EVENT_NAME: "pull_request"}));
  passed(attempt({EVENT_NAME: "workflow_dispatch", WEBSITE: "true"}));
  for (const env of [{EVENT_NAME: "merge_group"}, PUSH, NIGHTLY]) failed(attempt(env));
  for (const event of ["pull_request", "workflow_dispatch"]) {
    needs["source-preflight"].result = "failure";
    failed(attempt({EVENT_NAME: event, WEBSITE: "true"}));
  }
});

test("Required CI accepts merge-queue-proven lanes only when this source's queue run is cited", () => {
  // A successful queue run of the exact source proves every lane and the
  // source preflight, so main re-runs none of them.
  const needs = successfulNeeds();
  for (const lane of ["source-preflight", ...gatingLanes]) needs[lane].result = "skipped";
  for (const target of graph.targets) needs.plan.outputs[target] = "true";
  passed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...PUSH, QUEUE_RUN: "39822205436"}));
  failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(needs), ...PUSH, QUEUE_RUN: ""}));
  // Without the queue proof, a skipped selected lane or preflight still fails.
  const lane = successfulNeeds();
  lane.functions.result = "skipped";
  lane.plan.outputs.functions = "true";
  failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(lane)}));
  const preflight = successfulNeeds();
  preflight["source-preflight"].result = "skipped";
  failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(preflight)}));
  // A queue run never excuses a failed or cancelled job.
  for (const result of ["failure", "cancelled"]) {
    const broken = structuredClone(needs);
    broken["source-preflight"].result = result;
    failed(run("Require every selected lane", {NEEDS_JSON: JSON.stringify(broken), ...PUSH, QUEUE_RUN: "39822205436"}));
  }
});

test("the semantic gates block every pull request and merge-queue entry, the nightly and an unproven main push", () => {
  const job = ci.slice(ci.indexOf("\n  semantic-checks:\n"), ci.indexOf("\n  required:\n"));
  assert.match(job, /name: Semantic checks\n/u);
  assert.match(job, /needs: \[plan\]\n/u);
  assert.match(job, /runs-on: ubuntu-24\.04\n/u);
  // Every queue entry, the nightly, a non-draft pull request and a main push
  // without queue proof; never plan-selected.
  assert.match(job, /producer_attempt == format\('\{0\}', github\.run_attempt\)/u);
  // The nightly is ci-nightly.yml's dispatch with `nightly` set (26 Nov 2026).
  assert.match(job, /github\.event_name == 'merge_group' \|\| \(github\.event_name == 'workflow_dispatch' && inputs\.nightly\)/u);
  assert.match(job, /github\.event_name == 'pull_request' && !github\.event\.pull_request\.draft/u);
  assert.match(job, /github\.event_name == 'push' && !needs\.plan\.outputs\.queue_verified_run/u);
  assert.doesNotMatch(job, /needs\.plan\.outputs\.(?!producer_attempt|queue_verified_run)/u);
  assert.doesNotMatch(job, /continue-on-error/u, "a pull request's failed gate blocks it");
  assert.match(job, /node tool\/ci\/semantic_gates\.mjs run --candidates --timings build\/ci\/semantic-timings\.json/u);
  assert.match(job, /fetch-depth: 0/u);
  // Every setup a gate may declare (tool/lib/semantic_gates.mjs admits no
  // Flutter or browser): Node, root and Functions dependencies, and ripgrep.
  for (const step of [/- run: npm ci\n/u, /- run: npm --prefix functions ci --ignore-scripts\n/u,
    /uses: \.\/\.github\/actions\/install-ripgrep\n/u, /uses: \.\/\.github\/actions\/generate-contracts\n/u]) {
    assert.match(job, step);
  }

  const withGate = (result, env) => {
    const needs = successfulNeeds();
    needs["semantic-checks"].result = result;
    return {NEEDS_JSON: JSON.stringify(needs), ...env};
  };
  const blocking = {
    "pull request": {EVENT_NAME: "pull_request"},
    "merge-queue entry": {EVENT_NAME: "merge_group"},
    "nightly": {EVENT_NAME: "workflow_dispatch", NIGHTLY: "true"},
    "main push with no queue proof": {EVENT_NAME: "push", GITHUB_REF: "refs/heads/main", QUEUE_RUN: ""},
  };
  for (const [label, env] of Object.entries(blocking)) {
    passed(run("Require every selected lane", withGate("success", env)), `${label}: passing gates`);
    // A failed gate fails Required CI (so a main push or nightly opens Main CI
    // alert), and a skipped job (a wrong if:) cannot pass either.
    failed(run("Require every selected lane", withGate("failure", env)), `${label}: failed gates`);
    failed(run("Require every selected lane", withGate("skipped", env)), `${label}: skipped gates`);
  }
  // A main push the merge queue proved skips the job: the queue run already
  // passed these gates on this exact commit.
  passed(run("Require every selected lane",
    withGate("skipped", {EVENT_NAME: "push", GITHUB_REF: "refs/heads/main", QUEUE_RUN: "123456"})));
  // Another dispatch (full or base_sha) is not the nightly, so a skipped gate job passes.
  passed(run("Require every selected lane", withGate("skipped", {EVENT_NAME: "workflow_dispatch", NIGHTLY: "false"})));
});
