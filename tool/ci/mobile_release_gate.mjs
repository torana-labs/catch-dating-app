#!/usr/bin/env node
// A mobile release waits for the checks that need a Mac. No pull request, merge
// queue entry, main push or nightly runs them, so mobile-production.yml asks
// this gate, before anyone is asked to approve, which commit each chosen build
// was made from and whether that commit already passed.
//
// The commit comes from the artifact `mobile-build-<platform>-<app>-<build>`
// that Mobile Beta keeps for every build it uploads (90 days). For a build with
// no such record, the operator names the commit (`build_commit`), and a Mobile
// Beta run on main must have built it. A commit has passed when an artifact
// `mac-release-checks-<commit>` exists from mac-release-checks.yml or
// mobile-production.yml on main. Anything unread, unknown or ambiguous stops
// the release: the gate never passes on an answer it did not get.
//
// Usage: node tool/ci/mobile_release_gate.mjs (GH_TOKEN, GITHUB_REPOSITORY, APP,
// PLATFORM, IOS_BUILD, ANDROID_VERSION_CODE, BUILD_COMMIT, GITHUB_OUTPUT set).
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {fileURLToPath} from "node:url";

const SHA = /^[0-9a-f]{40}$/u;
export const BETA_WORKFLOW = ".github/workflows/mobile-beta.yml";
export const CHECK_WORKFLOWS = Object.freeze([
  ".github/workflows/mac-release-checks.yml", ".github/workflows/mobile-production.yml"]);
export const buildArtifact = ({platform, app, build}) => `mobile-build-${platform}-${app}-${build}`;
export const proofArtifact = (commit) => `mac-release-checks-${commit}`;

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

/** Whether `run` is one of these workflows, run on this repository's main. Pure. */
export function trustedRun(run, workflows, repository) {
  return workflows.includes(String(run?.path ?? "").split("@")[0]) && run.head_branch === "main" &&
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

/** The gate's outputs: every commit released, and those that still owe the checks. Pure. */
export function decideGate(commits, passed) {
  const unique = [...new Set(commits)].sort();
  assert.ok(unique.length > 0 && unique.every((commit) => SHA.test(commit)), "A release needs at least one build commit.");
  return {commits: unique, owed: unique.filter((commit) => !passed.has(commit))};
}

/** Reads GitHub through `get(endpoint)`, which returns parsed JSON or throws. */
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
  const passed = new Set(commits.filter((commit) => runsHolding(proofArtifact(commit), CHECK_WORKFLOWS).length > 0));
  return decideGate(commits, passed);
}

function get(endpoint) {
  const result = spawnSync("gh", ["api", endpoint], {encoding: "utf8", maxBuffer: 32 * 1024 * 1024});
  assert.equal(result.status, 0, result.stderr || `Could not read ${endpoint}`);
  return JSON.parse(result.stdout);
}

function main() {
  const {GITHUB_REPOSITORY: repository, APP, PLATFORM, IOS_BUILD, ANDROID_VERSION_CODE, BUILD_COMMIT, GITHUB_OUTPUT,
    GITHUB_STEP_SUMMARY} = process.env;
  assert.match(repository ?? "", /^[\w.-]+\/[\w.-]+$/u, "GITHUB_REPOSITORY is required");
  const builds = chosenBuilds({app: APP, platform: PLATFORM, iosBuild: IOS_BUILD, androidVersionCode: ANDROID_VERSION_CODE});
  const gate = resolveGate({repository, builds, buildCommit: BUILD_COMMIT ?? "", get});
  const text = gate.commits.map((commit) => `- ${commit}: ${gate.owed.includes(commit)
    ? "runs the Mac checks now, before approval" : "already passed the Mac checks"}`).join("\n");
  console.log(text);
  if (GITHUB_STEP_SUMMARY) fs.appendFileSync(GITHUB_STEP_SUMMARY, `## Mac checks for this release\n\n${text}\n`);
  if (GITHUB_OUTPUT) fs.appendFileSync(GITHUB_OUTPUT, `owed=${JSON.stringify(gate.owed)}\n`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try { main(); } catch (error) { console.error(`::error::${error.message}`); process.exitCode = 1; }
}
