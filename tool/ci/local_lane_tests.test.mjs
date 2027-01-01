import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {repoRoot} from "../lib/repo_paths.mjs";
import {comparedLanes} from "../nx/lanes.mjs";
import {ELSEWHERE, GATE_LANES, SUITES, parseArgs, planLanes, selectedLanes, testPaths} from "./local_lane_tests.mjs";

// Lanes the other jobs of local_pr_gates.mjs run: operations, affected
// (tools, docs and policy checks), and the Mac-only iOS build, which no queue
// entry selects.
const OTHER_JOBS = ["docs", "operations", "policy_docs", "tools", "flutter_build_ios"];
const everything = {emulators: true, browser: true};

test("every lane is run here, run by another local job, or named as not run", () => {
  const known = new Set([...GATE_LANES, ...SUITES.map(({lane}) => lane), ...Object.keys(ELSEWHERE), ...OTHER_JOBS]);
  assert.deepEqual(comparedLanes.filter((lane) => !known.has(lane)), []);
  assert.deepEqual([...known].filter((lane) => !comparedLanes.includes(lane)), []);
});

test("each suite still matches a step of its lane's workflow", () => {
  for (const {label, workflow, ci} of SUITES) {
    const text = fs.readFileSync(path.join(repoRoot, ".github/workflows", workflow), "utf8");
    assert.ok(text.includes(ci), `${workflow} no longer runs "${ci}". Update "${label}" in tool/ci/local_lane_tests.mjs.`);
  }
});

test("a selection plans its lanes' gates and suites and nothing else", () => {
  const {run, notRun} = planLanes(["functions", "docs"], everything);
  assert.deepEqual(run.map(({command}) => command),
    ["node tool/harness/verify_local.mjs --target functions", "npm --prefix functions test"]);
  assert.deepEqual(notRun, []);
  assert.deepEqual(planLanes([], everything), {run: [], notRun: []});
});

test("a suite this machine cannot run is named, never dropped in silence", () => {
  const {run, notRun} = planLanes(["firestore_rules", "admin", "capture_freshness"], {emulators: false, browser: false});
  assert.deepEqual(run.map(({label}) => label), ["The gates of firestore_rules"]);
  assert.match(notRun.join("\n"), /rules and emulator tests: this machine has no emulators/u);
  assert.match(notRun.join("\n"), /Every Admin page: this machine has no emulators or browser/u);
  assert.match(notRun.join("\n"), /iPhone captures: need a Mac/u);
});

test("the lanes are read from the selector's outputs, and test paths from its shards", () => {
  assert.deepEqual(selectedLanes("admin=true\nflutter=false\napp_roles=[]\nfirestore_rules=true\n"), ["admin", "firestore_rules"]);
  assert.deepEqual(testPaths({shards: [
    {groups: [{package: ".", files: ["test/a_test.dart"]}, {package: "apps/host", files: ["test/b_test.dart"]}]},
    {groups: [{package: "packages/platform", files: ["test/c_test.dart"]}]},
  ]}), ["test/a_test.dart", "apps/host/test/b_test.dart", "packages/platform/test/c_test.dart"]);
});

test("parseArgs takes --list and repeated --lane", () => {
  assert.deepEqual(parseArgs(["--list", "--lane", "functions", "--lane", "flutter"]), {list: true, lanes: ["functions", "flutter"]});
  assert.throws(() => parseArgs(["--lane"]), /Unknown argument/u);
});
