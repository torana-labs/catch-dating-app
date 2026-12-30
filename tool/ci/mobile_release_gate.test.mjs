import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {test} from "node:test";
import YAML from "yaml";
import {BETA_WORKFLOW, buildArtifact, CHECK_WORKFLOWS, chosenBuilds, commitOfBuild, decideGate, proofArtifact,
  resolveGate, trustedRun} from "./mobile_release_gate.mjs";

const A = "a".repeat(40);
const B = "b".repeat(40);
const repository = "example/app";
const read = (file) => fs.readFileSync(new URL(`../../${file}`, import.meta.url), "utf8");
const run = (over = {}) => ({id: 1, path: BETA_WORKFLOW, head_branch: "main", event: "schedule", head_sha: A,
  repository: {full_name: repository}, head_repository: {full_name: repository}, ...over});
const ios = {platform: "ios", app: "host", build: "12"};
const android = {platform: "android", app: "host", build: "34"};

test("a release names one build per chosen store", () => {
  const input = {app: "host", iosBuild: "12", androidVersionCode: "34"};
  assert.deepEqual(chosenBuilds({...input, platform: "both"}), [ios, android]);
  assert.deepEqual(chosenBuilds({...input, platform: "ios"}), [ios]);
  assert.deepEqual(chosenBuilds({...input, platform: "android"}), [android]);
  assert.throws(() => chosenBuilds({...input, platform: "both", iosBuild: ""}), /ios build number is missing/u);
  assert.throws(() => chosenBuilds({...input, platform: "web"}), /Unknown platform/u);
  assert.throws(() => chosenBuilds({...input, app: "other", platform: "ios"}), /Unknown app/u);
});

test("only the named workflows on this repository's main are evidence", () => {
  assert.equal(trustedRun(run(), [BETA_WORKFLOW], repository), true);
  for (const wrong of [{path: ".github/workflows/ci.yml"}, {head_branch: "feature"}, {event: "pull_request"},
    {head_repository: {full_name: "fork/app"}}, {repository: {full_name: "fork/app"}}, {head_sha: "abc"}]) {
    assert.equal(trustedRun(run(wrong), [BETA_WORKFLOW], repository), false, JSON.stringify(wrong));
  }
  assert.equal(trustedRun(null, [BETA_WORKFLOW], repository), false);
});

test("a build's commit is its record, or a named commit Mobile Beta built", () => {
  assert.equal(commitOfBuild({build: ios, runs: [run(), run({id: 2})]}), A);
  assert.equal(commitOfBuild({build: ios, runs: [], buildCommit: B, namedRuns: [run({head_sha: B})]}), B);
  assert.throws(() => commitOfBuild({build: ios, runs: []}), /Run again with build_commit/u);
  assert.throws(() => commitOfBuild({build: ios, runs: [], buildCommit: B}), /No Mobile Beta run on main built/u);
  assert.throws(() => commitOfBuild({build: ios, runs: [run()], buildCommit: B}), /was built from a+, not b+/u);
  assert.throws(() => commitOfBuild({build: ios, runs: [run(), run({head_sha: B})]}), /More than one commit/u);
  assert.throws(() => commitOfBuild({build: ios, runs: [], buildCommit: "main"}), /full 40-character/u);
});

test("a commit owes the checks until it has passed, once however many builds share it", () => {
  assert.deepEqual(decideGate([B, A, A], new Set([A])), {commits: [A, B], owed: [B]});
  assert.deepEqual(decideGate([A], new Set([A])).owed, []);
  assert.throws(() => decideGate([], new Set()), /at least one build commit/u);
});

function fakeGitHub({artifacts, runs, beta = []}) {
  return (endpoint) => {
    const name = /artifacts\?name=([^&]+)/u.exec(endpoint)?.[1];
    if (name) {
      return {artifacts: (artifacts[decodeURIComponent(name)] ?? []).map((entry) =>
        ({name: decodeURIComponent(name), expired: false, workflow_run: {id: entry.id}, ...entry}))};
    }
    const id = /actions\/runs\/(\d+)$/u.exec(endpoint)?.[1];
    if (id) return runs[id];
    if (endpoint.includes("mobile-beta.yml/runs")) return {workflow_runs: beta};
    throw new Error(`unexpected read ${endpoint}`);
  };
}

test("the gate accepts a pass only from the Mac check workflows on main", () => {
  const artifacts = {[buildArtifact(ios)]: [{id: 1}], [proofArtifact(A)]: [{id: 2}]};
  const gate = (proof, over = {}) => resolveGate({repository, builds: [ios],
    get: fakeGitHub({artifacts: {...artifacts, ...over}, runs: {1: run(), 2: run({id: 2, event: "workflow_dispatch", ...proof})}})});
  for (const path of CHECK_WORKFLOWS) assert.deepEqual(gate({path}).owed, [], path);
  assert.deepEqual(gate({path: ".github/workflows/ci.yml"}).owed, [A], "another workflow's artifact is not a pass");
  assert.deepEqual(gate({path: CHECK_WORKFLOWS[0], head_branch: "feature"}).owed, [A], "a branch's copy of the workflow is not a pass");
  assert.deepEqual(gate({path: CHECK_WORKFLOWS[0]}, {[proofArtifact(A)]: [{id: 2, expired: true}]}).owed, [A]);
  assert.deepEqual(gate({}, {[proofArtifact(A)]: []}).owed, [A]);
});

test("a build with no record needs its commit named, and an unreadable answer stops the release", () => {
  const github = {artifacts: {}, runs: {}, beta: [run({head_sha: B})]};
  assert.throws(() => resolveGate({repository, builds: [android], get: fakeGitHub(github)}), /Run again with build_commit/u);
  assert.deepEqual(resolveGate({repository, builds: [android], buildCommit: B, get: fakeGitHub(github)}).owed, [B]);
  assert.throws(() => resolveGate({repository, builds: [ios], get: () => ({})}), /Could not read/u);
  assert.throws(() => resolveGate({repository, builds: [ios], get: () => { throw new Error("HTTP 503"); }}), /HTTP 503/u);
});

// The wiring: a store submission cannot start unless the gate answered and
// every commit it says is owed passed the checks.
test("Mobile Production submits only after the gate and the Mac checks", () => {
  const {jobs} = YAML.parse(read(".github/workflows/mobile-production.yml"));
  assert.equal(jobs.gate.needs, "inputs");
  assert.match(jobs.gate.steps.find((step) => step.id === "gate").run, /^node tool\/ci\/mobile_release_gate\.mjs$/u);
  assert.equal(jobs.gate.outputs.owed, "${{ steps.gate.outputs.owed }}");
  assert.equal(jobs["mac-checks"].uses, "./.github/workflows/_mac-release-checks.yml");
  assert.equal(jobs["mac-checks"].strategy.matrix.commit, "${{ fromJSON(needs.gate.outputs.owed) }}");
  assert.equal(jobs["mac-checks"].with.ref, "${{ matrix.commit }}");
  for (const [store, other] of [["ios", "android"], ["android", "ios"]]) {
    const job = jobs[store];
    assert.deepEqual(job.needs, ["inputs", "gate", "mac-checks"], store);
    const allowed = (needs, platform = "both") => Function("github", "inputs", "needs", "cancelled",
      `return ${job.if.replace(/^\$\{\{|\}\}$/gu, "").replaceAll("needs.mac-checks", 'needs["mac-checks"]')}`)(
      {ref: "refs/heads/main"}, {platform}, needs, () => false);
    const needs = (gate, owed, checks, inputs = "success") => ({inputs: {result: inputs},
      gate: {result: gate, outputs: {owed}}, "mac-checks": {result: checks}});
    assert.equal(allowed(needs("success", "[]", "skipped")), true, "every commit already passed");
    assert.equal(allowed(needs("success", `["${A}"]`, "success")), true, "the owed checks just passed");
    assert.equal(allowed(needs("success", "[]", "skipped"), other), false, "a store not chosen stays out");
    for (const refused of [needs("success", `["${A}"]`, "skipped"), needs("success", "", "skipped"),
      needs("success", `["${A}"]`, "failure"), needs("success", `["${A}"]`, "cancelled"),
      needs("failure", "", "skipped"), needs("skipped", "", "skipped"), needs("success", "[]", "skipped", "failure")]) {
      assert.equal(allowed(refused), false, `${store} ${JSON.stringify(refused)}`);
    }
  }
});

test("the reusable Mac checks record a pass only when both Mac jobs passed", () => {
  const {jobs, on} = YAML.parse(read(".github/workflows/_mac-release-checks.yml"));
  assert.deepEqual(Object.keys(on), ["workflow_call"]);
  assert.deepEqual(jobs.proof.needs, ["goldens", "native-smoke"]);
  assert.equal(jobs.proof.if, undefined, "the default condition needs every job to succeed");
  for (const id of ["goldens", "native-smoke"]) {
    assert.equal(jobs[id].if, undefined, id);
    assert.equal(jobs[id]["continue-on-error"], undefined, id);
    assert.equal(jobs[id]["runs-on"], "macos-26", id);
    assert.equal(jobs[id].steps.find((step) => step.uses?.startsWith("actions/checkout@")).with.ref, "${{ inputs.ref }}", id);
  }
  const upload = jobs.proof.steps.find((step) => step.uses?.startsWith("actions/upload-artifact@"));
  assert.equal(upload.with.name, "mac-release-checks-${{ inputs.ref }}");
  assert.deepEqual(Object.keys(YAML.parse(read(CHECK_WORKFLOWS[0])).on), ["workflow_dispatch"], "started by hand only");
});

// A run on main can write main's caches and the record this gate trusts, so
// no code from outside main's history may run in it.
test("the Mac checks run only code from the history of the branch they run on", () => {
  const {jobs} = YAML.parse(read(".github/workflows/_mac-release-checks.yml"));
  assert.equal(jobs.commit.if, undefined);
  assert.equal(jobs.commit["continue-on-error"], undefined);
  for (const id of ["goldens", "native-smoke"]) assert.equal(jobs[id].needs, "commit", id);
  const [step, ...others] = jobs.commit.steps;
  assert.deepEqual(others, [], "it checks out and runs nothing of the commit");
  assert.equal(step.env.COMMIT, "${{ inputs.ref }}");
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "mac-commit-"));
  fs.writeFileSync(path.join(dir, "gh"), `#!/bin/sh\n[ "$2" = "repos/$GITHUB_REPOSITORY/compare/$COMMIT...${B}" ] && [ -n "$ANSWER" ] && echo "$ANSWER"\n`, {mode: 0o755});
  const passes = (answer, commit = A) => spawnSync("bash", ["-c", step.run], {encoding: "utf8", env: {
    PATH: `${dir}:${process.env.PATH}`, ANSWER: answer, COMMIT: commit, GITHUB_SHA: B, GITHUB_REF_NAME: "main",
    GITHUB_REPOSITORY: repository}}).status === 0;
  try {
    assert.equal(passes("identical"), true, "the branch's head");
    assert.equal(passes("ahead"), true, "an earlier commit of the branch");
    for (const answer of ["diverged", "behind", ""]) assert.equal(passes(answer), false, `refused: ${answer || "no answer"}`);
    for (const commit of ["main", A.slice(0, 7), "", `${A}/../x`]) assert.equal(passes("ahead", commit), false, `refused: ${commit}`);
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }

  // By hand it takes no commit: it checks the head of the branch it runs on.
  const byHand = YAML.parse(read(CHECK_WORKFLOWS[0]));
  assert.equal(byHand.on.workflow_dispatch, null);
  assert.equal(byHand.jobs.checks.with.ref, "${{ github.sha }}");
});

test("Mobile Beta records the commit of every build it uploads, under the names the gate reads", () => {
  const {jobs} = YAML.parse(read(".github/workflows/mobile-beta.yml"));
  const names = Object.values(jobs).flatMap((job) => (job.steps ?? []).map((step) => step.with?.name ?? ""))
    .filter((name) => name.startsWith("mobile-build-"));
  const fill = (template, build) => template.replace("${{ matrix.role }}", build.app)
    .replace(/\$\{\{ steps\.lane\.outputs\.(?:build_number|version_code) \}\}/u, build.build);
  assert.deepEqual(names.map((name) => fill(name, name.includes("-ios-") ? ios : android)).sort(),
    [buildArtifact(ios), buildArtifact(android)].sort());
  const fastfile = read("fastlane/Fastfile");
  assert.match(fastfile, /write_step_outputs\(build_number: build_number,/u);
  assert.match(fastfile, /write_step_outputs\(version_code: version_code\)/u);
});
