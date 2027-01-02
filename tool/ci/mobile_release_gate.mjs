#!/usr/bin/env node
// A mobile release waits for the checks that need a Mac. Mobile Beta runs them
// with every test build, on the same commit. mobile-production.yml asks this
// gate, before anyone is asked to approve, which commit each chosen build was
// made from and whether those checks passed for exactly that commit.
//
// The commit comes from the artifact `mobile-build-<platform>-<app>-<build>`
// that Mobile Beta keeps for every build it uploads (90 days). For a build with
// no such record, the operator names the commit (`build_commit`), and a Mobile
// Beta run on main must have built it. It must also be in main's history.
//
// Whether the checks passed is read from GitHub's own record of the jobs, never
// from a file: code that runs in a job could write a file for any commit.
// Anything unread, unknown or ambiguous stops the release.
//
// Usage: node tool/ci/mobile_release_gate.mjs (GH_TOKEN, GITHUB_REPOSITORY, APP,
// PLATFORM, IOS_BUILD, ANDROID_VERSION_CODE, BUILD_COMMIT set).
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {fileURLToPath} from "node:url";

const SHA = /^[0-9a-f]{40}$/u;
export const BETA_WORKFLOW = ".github/workflows/mobile-beta.yml";
/** The workflows that run the Mac checks, and the name each gives the job that calls them. */
export const CHECK_WORKFLOWS = Object.freeze({
  [BETA_WORKFLOW]: "Mac checks",
  ".github/workflows/mac-release-checks.yml": "checks",
});
/** The jobs of _mac-release-checks.yml. Each must succeed; a skipped one is no pass. */
export const MAC_JOBS = Object.freeze(["macOS goldens & Widgetbook determinism", "macOS native app-shell smoke"]);
export const buildArtifact = ({platform, app, build}) => `mobile-build-${platform}-${app}-${build}`;

/** The builds a release names, one per chosen store. Pure. */
export function chosenBuilds({app, platform, iosBuild, androidVersionCode}) {
  assert.ok(["consumer", "host"].includes(app), `Unknown app: ${app}`);
  assert.ok(["both", "ios", "android"].includes(platform), `Unknown platform: ${platform}`);
  const builds = [];
  if (platform !== "android") builds.push({platform: "ios", app, build: iosBuild});
  if (platform !== "ios") builds.push({platform: "android", app, build: androidVersionCode});
  for (const {build, platform: store} of builds) assert.match(build ?? "", /^[0-9]+$/u, `The ${store} build number is missing.`);
  return builds;
}

const pathOf = (run) => String(run?.path ?? "").split("@")[0];

/** Whether `run` is one of these workflows, run on this repository's main. Pure. */
export function trustedRun(run, workflows, repository) {
  return ownRun(run, workflows, repository) && run.head_branch === "main";
}

/**
 * Whether `run` is one of these workflows in this repository, on any branch.
 * For a commit of main that is enough: a run takes its workflow file and its
 * code from its own head commit, so the branch's name says nothing more.
 */
function ownRun(run, workflows, repository) {
  return workflows.includes(pathOf(run)) &&
    ["schedule", "workflow_dispatch"].includes(run.event) &&
    run.repository?.full_name === repository && run.head_repository?.full_name === repository &&
    SHA.test(run.head_sha ?? "");
}

/**
 * The commit a build was made from. `runs` are the trusted Mobile Beta runs
 * that kept this build's record; `namedRuns` those that built `buildCommit`. Pure.
 */
export function commitOfBuild({build, runs, buildCommit = "", namedRuns = []}) {
  const name = `${build.platform} ${build.app} build ${build.build}`;
  if (buildCommit) assert.match(buildCommit, SHA, "build_commit must be a full 40-character commit SHA.");
  const recorded = [...new Set(runs.map((run) => run.head_sha))];
  assert.ok(recorded.length <= 1, `More than one commit is recorded for ${name}: ${recorded.join(", ")}.`);
  if (recorded.length === 1) {
    assert.ok(!buildCommit || buildCommit === recorded[0], `${name} was built from ${recorded[0]}, not ${buildCommit}.`);
    return recorded[0];
  }
  assert.ok(buildCommit, `No Mobile Beta record says which commit ${name} was built from. ` +
    "Run again with build_commit set to it: the Mobile Beta run that uploaded the build shows its commit.");
  assert.ok(namedRuns.some((run) => run.head_sha === buildCommit), `No Mobile Beta run on main built ${buildCommit}.`);
  return buildCommit;
}

/**
 * What the Mac checks say about `commit`: "passed", or else "running",
 * "failed" or "missing" with the run to look at. `checked` holds each run of a
 * check workflow with its jobs (latest attempt). Pure.
 */
export function macChecks({commit, checked, repository}) {
  let best = {state: "missing", url: null};
  for (const {run, jobs} of checked) {
    if (run?.head_sha !== commit || !ownRun(run, Object.keys(CHECK_WORKFLOWS), repository)) continue;
    const results = MAC_JOBS.map((name) => jobs.filter((job) => job.name === `${CHECK_WORKFLOWS[pathOf(run)]} / ${name}`));
    if (results.some((found) => found.length !== 1)) {
      // GitHub lists a called workflow's jobs only once they start.
      if (run.status !== "completed") best = {state: "running", url: run.html_url};
      continue;
    }
    if (results.every(([job]) => job.conclusion === "success")) return {state: "passed", url: run.html_url};
    if (results.some(([job]) => job.status !== "completed")) best = {state: "running", url: run.html_url};
    else if (best.state === "missing" && results.some(([job]) => job.conclusion !== "skipped")) best = {state: "failed", url: run.html_url};
  }
  return best;
}

/** What to do about a commit that has not passed, in words for the person releasing. Pure. */
export function refusal({commit, state, url}) {
  if (state === "running") return `The Mac checks for ${commit} are still running: ${url}. Start this release again once they pass.`;
  const branch = `mac-checks/${commit.slice(0, 8)}`;
  return [
    state === "failed" ?
      `The Mac checks for ${commit} did not pass: ${url}. If the app is at fault, fix it and make a new test build. ` +
        "If not, open that run and choose \"Re-run failed jobs\", or start them again:" :
      `The Mac checks never ran for ${commit}. Make a new test build, which runs them, or start them for this commit:`,
    `  git push origin ${commit}:refs/heads/${branch}`,
    `  gh workflow run mac-release-checks.yml --ref ${branch}`,
    "Then start this release again. A build made before test builds ran these checks needs a new test build.",
  ].join("\n");
}

/**
 * Every commit released, and what the Mac checks say about it. Reads GitHub
 * through `get(endpoint)`, which returns parsed JSON or throws.
 */
export function resolveGate({repository, builds, buildCommit = "", get}) {
  const runsHolding = (name, workflows) => {
    const {artifacts} = get(`repos/${repository}/actions/artifacts?name=${encodeURIComponent(name)}&per_page=100`);
    assert.ok(Array.isArray(artifacts), `Could not read the ${name} artifacts.`);
    const ids = [...new Set(artifacts.filter((artifact) => artifact.name === name && !artifact.expired)
      .map((artifact) => artifact.workflow_run?.id))].filter(Number.isInteger);
    return ids.map((id) => get(`repos/${repository}/actions/runs/${id}`))
      .filter((run) => trustedRun(run, workflows, repository));
  };
  const commits = builds.map((build) => {
    const runs = runsHolding(buildArtifact(build), [BETA_WORKFLOW]);
    let namedRuns = [];
    if (runs.length === 0 && SHA.test(buildCommit)) {
      const listed = get(`repos/${repository}/actions/workflows/mobile-beta.yml/runs?branch=main&head_sha=${buildCommit}&per_page=100`);
      assert.ok(Array.isArray(listed.workflow_runs), "Could not read the Mobile Beta runs.");
      namedRuns = listed.workflow_runs.filter((run) => trustedRun(run, [BETA_WORKFLOW], repository));
    }
    return commitOfBuild({build, runs, buildCommit, namedRuns});
  });
  return [...new Set(commits)].sort().map((commit) => {
    const {status} = get(`repos/${repository}/compare/${commit}...main`);
    assert.ok(["ahead", "identical"].includes(status), `${commit} is not in main's history (GitHub says: ${status}).`);
    const checked = Object.keys(CHECK_WORKFLOWS).flatMap((workflow) => {
      const listed = get(`repos/${repository}/actions/workflows/${workflow.split("/").at(-1)}/runs?head_sha=${commit}&per_page=100`);
      assert.ok(Array.isArray(listed.workflow_runs), `Could not read the runs of ${workflow}.`);
      return listed.workflow_runs.map((run) => {
        const {jobs} = get(`repos/${repository}/actions/runs/${run.id}/jobs?per_page=100`);
        assert.ok(Array.isArray(jobs), `Could not read the jobs of run ${run.id}.`);
        return {run, jobs};
      });
    });
    return {commit, ...macChecks({commit, checked, repository})};
  });
}

function get(endpoint) {
  const result = spawnSync("gh", ["api", endpoint], {encoding: "utf8", maxBuffer: 32 * 1024 * 1024});
  assert.equal(result.status, 0, result.stderr || `Could not read ${endpoint}`);
  return JSON.parse(result.stdout);
}

function main() {
  const {GITHUB_REPOSITORY: repository, APP, PLATFORM, IOS_BUILD, ANDROID_VERSION_CODE, BUILD_COMMIT,
    GITHUB_STEP_SUMMARY} = process.env;
  assert.match(repository ?? "", /^[\w.-]+\/[\w.-]+$/u, "GITHUB_REPOSITORY is required");
  const builds = chosenBuilds({app: APP, platform: PLATFORM, iosBuild: IOS_BUILD, androidVersionCode: ANDROID_VERSION_CODE});
  const commits = resolveGate({repository, builds, buildCommit: BUILD_COMMIT ?? "", get});
  const text = commits.map(({commit, state, url}) => state === "passed" ?
    `- ${commit}: passed the Mac checks (${url})` : refusal({commit, state, url})).join("\n\n");
  console.log(text);
  if (GITHUB_STEP_SUMMARY) fs.appendFileSync(GITHUB_STEP_SUMMARY, `## Mac checks for this release\n\n${text}\n`);
  assert.ok(commits.length > 0 && commits.every(({state}) => state === "passed"),
    "A build's commit has not passed the Mac checks. What to do is written above.");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try { main(); } catch (error) { console.error(`::error::${error.message}`); process.exitCode = 1; }
}
