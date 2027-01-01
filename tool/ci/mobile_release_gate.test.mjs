import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {test} from "node:test";
import YAML from "yaml";
import {BETA_WORKFLOW, buildArtifact, CHECK_WORKFLOWS, chosenBuilds, commitOfBuild, MAC_JOBS, macChecks, refusal,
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

const BY_HAND = ".github/workflows/mac-release-checks.yml";
const url = "https://example.test/run/1";
/** A run of a check workflow with its two Mac jobs, each as [conclusion, status]. */
function checkedRun(first = "success", second = "success", over = {}) {
  const shown = run({html_url: url, status: "completed", ...over});
  const jobs = [first, second].map((conclusion, index) => ({name: `${CHECK_WORKFLOWS[shown.path]} / ${MAC_JOBS[index]}`,
    conclusion, status: conclusion === null ? "in_progress" : "completed"}));
  return {run: shown, jobs: [{name: "iOS host", conclusion: "failure", status: "completed"}, ...jobs]};
}
const stateOf = (...checked) => macChecks({commit: A, checked, repository}).state;

test("a commit has passed only when both Mac jobs succeeded in one run of exactly that commit", () => {
  assert.deepEqual(macChecks({commit: A, checked: [checkedRun()], repository}), {state: "passed", url});
  assert.equal(stateOf(checkedRun("success", "success", {path: BY_HAND, event: "workflow_dispatch", head_branch: "mac-checks/aaaaaaaa"})),
    "passed", "a run on a branch whose head is the commit runs only that commit");
  for (const other of ["failure", "cancelled", "timed_out", "skipped", "neutral"]) {
    assert.notEqual(stateOf(checkedRun("success", other)), "passed", other);
    assert.notEqual(stateOf(checkedRun(other, "success")), "passed", other);
  }
  assert.equal(stateOf(checkedRun("success", "failure")), "failed");
  assert.equal(stateOf(checkedRun("skipped", "skipped")), "missing", "skipped is not a result");
  assert.equal(stateOf(checkedRun("success", null)), "running");
  assert.equal(stateOf(), "missing");
  // One job from each of two runs is not a pass, and a later pass outweighs a failure.
  assert.equal(stateOf(checkedRun("success", "failure"), checkedRun("failure", "success")), "failed");
  assert.equal(stateOf(checkedRun("failure", "failure"), checkedRun()), "passed");
});

test("another commit's, workflow's, event's or repository's run is no pass", () => {
  for (const over of [{head_sha: B}, {event: "pull_request"}, {event: "push"}, {repository: {full_name: "fork/app"}},
    {head_repository: {full_name: "fork/app"}}]) {
    assert.equal(stateOf(checkedRun("success", "success", over)), "missing", JSON.stringify(over));
  }
  const {run: beta, jobs} = checkedRun();
  assert.equal(stateOf({run: {...beta, path: ".github/workflows/ci.yml"}, jobs}), "missing");
  // A job with the right name that the check workflow did not call, and a missing or doubled job.
  assert.equal(stateOf({run: beta, jobs: MAC_JOBS.map((name) => ({name, conclusion: "success", status: "completed"}))}), "missing");
  assert.equal(stateOf({run: beta, jobs: jobs.slice(0, 2)}), "missing");
  assert.equal(stateOf({run: beta, jobs: [...jobs, jobs[1]]}), "missing");
  assert.equal(stateOf({run: {...beta, status: "in_progress"}, jobs: []}), "running", "its Mac jobs are not listed yet");
});

test("a refusal says what to do, and starts the checks at the commit itself", () => {
  assert.match(refusal({commit: A, state: "running", url}), /still running: https:.*Start this release again/u);
  for (const state of ["failed", "missing"]) {
    const text = refusal({commit: A, state, url});
    assert.ok(text.includes(`git push origin ${A}:refs/heads/mac-checks/aaaaaaaa\n`), state);
    assert.ok(text.includes("gh workflow run mac-release-checks.yml --ref mac-checks/aaaaaaaa\n"), state);
    assert.match(text, /needs a new test build/u);
  }
  assert.match(refusal({commit: A, state: "failed", url}), /did not pass: https:.*Re-run failed jobs/u);
});

function fakeGitHub({artifacts = {}, runs = {}, beta = [], checked = [], history = "ahead"}) {
  return (endpoint) => {
    const name = /artifacts\?name=([^&]+)/u.exec(endpoint)?.[1];
    if (name) {
      return {artifacts: (artifacts[decodeURIComponent(name)] ?? []).map((entry) =>
        ({name: decodeURIComponent(name), expired: false, workflow_run: {id: entry.id}, ...entry}))};
    }
    if (endpoint.includes("/compare/")) return {status: history};
    const jobsOf = /actions\/runs\/(\d+)\/jobs\?/u.exec(endpoint)?.[1];
    if (jobsOf) return {jobs: checked.find(({run: {id}}) => id === Number(jobsOf))?.jobs ?? []};
    const id = /actions\/runs\/(\d+)$/u.exec(endpoint)?.[1];
    if (id) return runs[id];
    const listed = /workflows\/([\w-]+\.yml)\/runs\?(.*)$/u.exec(endpoint);
    if (listed?.[2].startsWith("branch=main")) return {workflow_runs: beta};
    if (listed) {
      return {workflow_runs: checked.map(({run: entry}) => entry).filter((entry) =>
        entry.path.endsWith(`/${listed[1]}`) && listed[2].includes(`head_sha=${entry.head_sha}`))};
    }
    throw new Error(`unexpected read ${endpoint}`);
  };
}

test("the gate finds each build's commit, and its own test build's checks", () => {
  const artifacts = {[buildArtifact(ios)]: [{id: 1}], [buildArtifact(android)]: [{id: 1}]};
  const resolve = (over) => resolveGate({repository, builds: [ios, android], get: fakeGitHub({artifacts, runs: {1: run()}, ...over})});
  assert.deepEqual(resolve({checked: [checkedRun()]}), [{commit: A, state: "passed", url}], "two builds of one commit ask once");
  assert.equal(resolve({checked: []})[0].state, "missing");
  assert.equal(resolve({checked: [checkedRun("success", "success", {head_sha: B})]})[0].state, "missing");
  for (const history of ["diverged", "behind", undefined]) {
    assert.throws(() => resolve({checked: [checkedRun()], history: history ?? null}), /not in main's history/u, String(history));
  }
  assert.throws(() => resolve({runs: {1: run({head_branch: "feature"})}}), /Run again with build_commit/u);
});

test("a build with no record needs its commit named, and an unreadable answer stops the release", () => {
  const github = {beta: [run({head_sha: B})]};
  assert.throws(() => resolveGate({repository, builds: [android], get: fakeGitHub(github)}), /Run again with build_commit/u);
  assert.deepEqual(resolveGate({repository, builds: [android], buildCommit: B, get: fakeGitHub(github)}),
    [{commit: B, state: "missing", url: null}]);
  assert.throws(() => resolveGate({repository, builds: [ios], get: () => ({})}), /Could not read/u);
  assert.throws(() => resolveGate({repository, builds: [ios], get: () => { throw new Error("HTTP 503"); }}), /HTTP 503/u);
});

test("the gate's exit status is the release's: only a pass is zero", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "release-gate-"));
  const answers = fakeGitHub({artifacts: {[buildArtifact(ios)]: [{id: 1}]}, runs: {1: run()}, checked: [checkedRun()]});
  const gate = (second) => {
    // Every read the gate makes, answered by a stand-in for the GitHub CLI.
    const {run: shown, jobs} = checkedRun("success", second);
    const reads = [`repos/${repository}/actions/artifacts?name=${buildArtifact(ios)}&per_page=100`, `repos/${repository}/actions/runs/1`,
      `repos/${repository}/compare/${A}...main`,
      ...Object.keys(CHECK_WORKFLOWS).map((file) => `repos/${repository}/actions/workflows/${path.basename(file)}/runs?head_sha=${A}&per_page=100`)];
    fs.writeFileSync(path.join(dir, "answers.json"), JSON.stringify({...Object.fromEntries(reads.map((read) => [read, answers(read)])),
      [`repos/${repository}/actions/runs/${shown.id}/jobs?per_page=100`]: {jobs}}));
    fs.writeFileSync(path.join(dir, "gh"), `#!${process.execPath}
const answer = JSON.parse(require("node:fs").readFileSync(${JSON.stringify(path.join(dir, "answers.json"))}, "utf8"))[process.argv[3]];
if (!answer) { console.error("unexpected read " + process.argv[3]); process.exit(1); }
console.log(JSON.stringify(answer));
`, {mode: 0o755});
    return spawnSync(process.execPath, [new URL("./mobile_release_gate.mjs", import.meta.url).pathname], {encoding: "utf8", env: {
      PATH: `${dir}:${process.env.PATH}`, GITHUB_REPOSITORY: repository, APP: "host", PLATFORM: "ios", IOS_BUILD: "12"}});
  };
  try {
    const passed = gate("success");
    assert.equal(passed.status, 0, passed.stderr);
    assert.match(passed.stdout, /passed the Mac checks/u);
    const failed = gate("failure");
    assert.equal(failed.status, 1);
    assert.match(failed.stdout, /Re-run failed jobs/u);
    assert.match(failed.stderr, /::error::A build's commit has not passed/u);
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }
});

const workflowOf = (file) => YAML.parse(read(file));

// The wiring: a store submission cannot start unless the gate passed.
test("Mobile Production submits only after the gate, runs no Mac check and can't write to the repository", () => {
  const source = read(".github/workflows/mobile-production.yml");
  const {jobs, permissions} = YAML.parse(source);
  assert.equal(jobs.gate.needs, "inputs");
  assert.match(jobs.gate.steps.at(-1).run, /^node tool\/ci\/mobile_release_gate\.mjs$/u);
  assert.equal(jobs.gate["continue-on-error"], undefined);
  assert.equal(jobs.gate.steps.at(-1)["continue-on-error"], undefined);
  assert.deepEqual(Object.keys(jobs), ["inputs", "gate", "ios", "android"]);
  for (const [store, other] of [["ios", "android"], ["android", "ios"]]) {
    assert.deepEqual(jobs[store].needs, ["inputs", "gate"], store);
    // No status function: GitHub then requires every needed job to succeed.
    assert.equal(jobs[store].if, `\${{ github.ref == 'refs/heads/main' && inputs.platform != '${other}' }}`, store);
  }
  for (const granted of [permissions, ...Object.values(jobs).map((job) => job.permissions ?? {})]) {
    assert.notEqual(granted.contents, "write");
    assert.notEqual(granted.actions, "write");
  }
  for (const job of Object.values(jobs)) {
    for (const step of job.steps) assert.equal(step.with?.ref, undefined, "it checks out only the commit it runs on");
  }
});

// A run on main can write what other runs of main trust. So the checks run
// only the commit their run was started on, and can't save a cache.
test("the Mac checks take no commit, save no cache and run with every test build", () => {
  const shared = workflowOf(".github/workflows/_mac-release-checks.yml");
  assert.deepEqual(shared.on, {workflow_call: null}, "no input names a commit");
  assert.equal(shared["cache-mode"], "read");
  assert.deepEqual(Object.values(shared.jobs).map((job) => job.name), MAC_JOBS);
  for (const [id, job] of Object.entries(shared.jobs)) {
    assert.equal(job.if, undefined, id);
    assert.equal(job.needs, undefined, id);
    assert.equal(job["continue-on-error"], undefined, id);
    assert.equal(job["cache-mode"], undefined, `${id} keeps the workflow's setting`);
    assert.equal(job["runs-on"], "macos-26", id);
    assert.deepEqual(job.steps.find((step) => step.uses?.startsWith("actions/checkout@")).with, {"persist-credentials": false}, id);
  }
  const byHand = workflowOf(BY_HAND);
  assert.deepEqual(byHand.on, {workflow_dispatch: null});
  const {jobs: beta} = workflowOf(BETA_WORKFLOW);
  for (const [file, job] of [[BY_HAND, byHand.jobs.checks], [BETA_WORKFLOW, beta["mac-checks"]]]) {
    assert.deepEqual({name: job.name, uses: job.uses, with: job.with, mode: job["cache-mode"]},
      {name: CHECK_WORKFLOWS[file], uses: "./.github/workflows/_mac-release-checks.yml", with: undefined, mode: undefined}, file);
  }
  assert.equal(beta["mac-checks"].needs, "plan", "testers get their build without waiting for them");
  for (const store of ["ios", "android"]) assert.ok(!beta[store].needs.includes("mac-checks"), store);
  assert.ok(beta.alert.needs.includes("mac-checks"), "a nightly whose checks fail reaches the owner");
});

test("a run that checks out a typed-in commit can't save a cache", () => {
  for (const file of fs.readdirSync(new URL("../../.github/workflows/", import.meta.url)).filter((name) => name.endsWith("-baselines.yml") || name === "ui-capture-render.yml")) {
    const workflow = workflowOf(`.github/workflows/${file}`);
    assert.ok(workflow.on.workflow_dispatch.inputs.ref, file);
    assert.equal(workflow["cache-mode"], "read", file);
    for (const [id, job] of Object.entries(workflow.jobs)) assert.equal(job["cache-mode"], undefined, `${file} ${id}`);
  }
});

// The nightly builds again only when the last one that reached testers is out of date.
test("a nightly counts a run whose builds succeeded, whatever its Mac checks said", () => {
  const {jobs} = workflowOf(BETA_WORKFLOW);
  const script = jobs.plan.steps.find((step) => step.id === "plan").run;
  const filter = /jobs\?per_page=100" --jq '([^']+)'/u.exec(script)[1];
  const built = (results) => {
    const answer = spawnSync("jq", ["-r", filter], {encoding: "utf8",
      input: JSON.stringify({jobs: Object.entries(results).map(([name, conclusion]) => ({name, conclusion}))})});
    assert.equal(answer.status, 0, answer.stderr);
    return answer.stdout.trim() === "true";
  };
  const base = {[jobs.plan.name]: "success", "iOS host": "success", "Android host": "success"};
  const mac = `${jobs["mac-checks"].name} / ${MAC_JOBS[0]}`;
  assert.equal(built(base), true);
  assert.equal(built({...base, [mac]: "failure"}), true);
  assert.equal(built({...base, "Android host": "skipped"}), true);
  for (const wrong of ["failure", "cancelled", null]) assert.equal(built({...base, "iOS host": wrong}), false, String(wrong));
  for (const wrong of ["skipped", "failure"]) assert.equal(built({...base, [jobs.plan.name]: wrong}), false, wrong);
  assert.equal(built({}), false);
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
