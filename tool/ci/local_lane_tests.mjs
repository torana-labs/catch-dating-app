#!/usr/bin/env node
// Runs, on this machine, the merge queue's lanes for the committed change and
// the test suites inside them. A pull request runs only quick checks, so this
// is where a session finds a failing test before the queue does.
//
// The lanes come from the same planner and Nx selection CI uses, planned as a
// merge-queue entry against origin/main: commit first. For each lane it runs
// the gates verify_local can read from the workflow, then the suites it cannot
// (they need an emulator, a shard matrix or a selection file). A suite this
// machine cannot run is listed at the end as not run, never as passed.
//
//   node tool/ci/local_lane_tests.mjs           # run them
//   node tool/ci/local_lane_tests.mjs --list    # print the lanes and suites
//   node tool/ci/local_lane_tests.mjs --lane functions [--lane flutter]
//
// `node tool/ci/local_pr_gates.mjs` runs this as its "lanes" job.
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import {createRequire} from "node:module";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {usePinnedToolchain} from "../env/pinned_toolchain.mjs";
import {repoRoot} from "../lib/repo_paths.mjs";

const OUT = "build/ci/local-lanes";
const FLUTTER_TESTS = `${OUT}/flutter-tests.json`;
const emulators = (only, project, command) =>
  `firebase emulators:exec --project ${project} --only ${only} "${command}"`;
const screens = (command) => emulators("firestore", "demo-catch-screens", command);
const appScreens = (app) => screens(`cd apps/${app} && CATCH_SCREENS_DO=open,fail,press flutter test --concurrency=2 test/screens && ` +
  "CATCH_SCREENS_TEXT=2 CATCH_SCREENS_DO=open flutter test --concurrency=2 test/screens");

// A cloud session's proxy blocks these services and also catches the Firebase
// CLI's own local calls, so say which failures it explains.
const OUTSIDE_SERVICES = "Behind a network proxy, a screen or callable that says analytics, file storage or payments " +
  "\"isn't answering\" fails for that reason alone. Any other failure is real.";

/**
 * The suites verify_local cannot run, by lane. `ci` is text the lane's workflow
 * must still hold, so a suite CI changes is noticed here
 * (local_lane_tests.test.mjs). `needs` names what the machine must have.
 */
export const SUITES = [
  {lane: "functions", label: "Functions tests", workflow: "functions-ci.yml",
    ci: "npm --prefix functions test", command: "npm --prefix functions test"},
  {lane: "firestore_rules", label: "Firestore and Storage rules and emulator tests", workflow: "firestore-rules-ci.yml",
    ci: "npm --prefix functions run test:rules", needs: ["emulators"],
    command: emulators("firestore,storage", "demo-catch-rules", "npm --prefix functions run test:rules"),
    behindProxy: `Storage rules that read Firestore fail behind a network proxy too. ${OUTSIDE_SERVICES}`},
  {lane: "flutter", label: "Flutter unit and widget tests the change can reach", workflow: "flutter-ci.yml",
    ci: "dart run tool/harness/lib/flutter_test_selection.dart", flutterSelection: true,
    command: `node tool/test/run_flutter_tests.mjs --concurrency=2 --exclude-tags=golden --paths-from ${FLUTTER_TESTS}`},
  {lane: "flutter", label: "Every consumer app screen", workflow: "flutter-ci.yml",
    ci: "CATCH_SCREENS_TEXT=2 CATCH_SCREENS_DO=open", needs: ["emulators"],
    command: `npm --prefix functions run build && ${appScreens("consumer")}`, behindProxy: OUTSIDE_SERVICES},
  {lane: "flutter", label: "Every host app screen", workflow: "flutter-ci.yml",
    ci: "CATCH_SCREENS_TEXT=2 CATCH_SCREENS_DO=open", needs: ["emulators"],
    command: `npm --prefix functions run build && ${appScreens("host")}`, behindProxy: OUTSIDE_SERVICES},
  {lane: "admin", label: "Every Admin page", workflow: "react-surface-validation.yml",
    ci: "node functions/test/screens/admin.cjs", needs: ["emulators", "browser"],
    command: `npm --prefix functions run build && ${screens("node functions/test/screens/admin.cjs")}`},
  {lane: "marketing", label: "Every website page", workflow: "react-surface-validation.yml",
    ci: "node functions/test/screens/website.cjs", needs: ["emulators", "browser"],
    command: "npm --prefix functions run build && node functions/test/screens/buildWebsite.cjs && " +
      screens("node functions/test/screens/website.cjs")},
  {lane: "visual_integration", label: "Headless app journeys", workflow: "visual-integration-ci.yml",
    ci: "bash tool/test_app_shell_integration.sh", command: "bash tool/test_app_shell_integration.sh"},
];

// Lanes whose own steps verify_local reads and runs. The others are covered by
// the suites above, by other jobs of local_pr_gates.mjs (its "web" job runs the
// Admin and website unit tests, "affected" the tool checks), or named below.
export const GATE_LANES = ["contracts", "functions", "firestore_rules", "flutter"];

/** What no Linux or cloud session can finish, for the lanes that contain it. */
export const ELSEWHERE = {
  flutter_build_android: "Android builds: need the Android SDK. The merge queue reports them.",
  flutter_build_web: "Flutter web builds: the merge queue reports them.",
  flutter_web_smoke: "The Flutter web smoke: the merge queue reports it.",
  admin: "Admin Storybook accessibility: `npm run check:admin` runs it when Playwright's browser is installed. The merge queue runs it.",
  marketing: "Website Storybook accessibility and pictures: need Playwright's browser. The merge queue runs them.",
  capture_freshness: "iPhone captures: need a Mac. A website release renders them.",
};

/** The lanes and suites for a selection. Pure. */
export function planLanes(selected, available) {
  const run = [];
  const notRun = [];
  const gates = GATE_LANES.filter((lane) => selected.includes(lane));
  if (gates.length > 0) {
    run.push({label: `The gates of ${gates.join(", ")}`,
      command: `node tool/harness/verify_local.mjs ${gates.map((lane) => `--target ${lane}`).join(" ")}`});
  }
  for (const suite of SUITES.filter(({lane}) => selected.includes(lane))) {
    const missing = (suite.needs ?? []).filter((need) => !available[need]);
    if (missing.length === 0) run.push(suite);
    else notRun.push(`${suite.label}: this machine has no ${missing.join(" or ")}. The merge queue runs it.`);
  }
  for (const [lane, text] of Object.entries(ELSEWHERE)) if (selected.includes(lane)) notRun.push(text);
  return {run, notRun};
}

/** The lanes written as `lane=true` by tool/nx/select_lanes.mjs. Pure. */
export function selectedLanes(outputs) {
  return [...outputs.matchAll(/^([a-z_]+)=true$/gmu)].map(([, lane]) => lane);
}

/** Repository paths of every test in the selector's shards. Pure. */
export function testPaths(plan) {
  return plan.shards.flatMap(({groups}) => groups.flatMap(({package: folder, files}) =>
    files.map((file) => folder === "." ? file : `${folder}/${file}`)));
}

function capture(command, args) {
  const result = spawnSync(command, args, {cwd: repoRoot, encoding: "utf8", maxBuffer: 64 * 1024 * 1024});
  return {status: result.status ?? 1, stdout: result.stdout ?? "", stderr: result.stderr ?? ""};
}

function must(command, args) {
  const result = capture(command, args);
  if (result.status !== 0) throw new Error(`${command} ${args.join(" ")} failed:\n${result.stderr || result.stdout}`);
  return result.stdout.trim();
}

/** What CI's plan job would select for this commit in the merge queue. */
function selectLanes(base) {
  const file = (name) => path.join(repoRoot, OUT, name);
  const planned = capture(process.execPath, ["tool/harness.mjs", "plan", "--base", base, "--head", "HEAD", "--mode", "merge_group", "--json"]);
  // An unmapped path makes the planner exit non-zero with a usable plan; CI
  // stops there, so say so here.
  if (planned.status !== 0) throw new Error(`The planner cannot place every changed path:\n${planned.stderr}`);
  fs.writeFileSync(file("plan.json"), planned.stdout);
  fs.writeFileSync(file("outputs.txt"), "");
  must(process.execPath, ["tool/nx/select_lanes.mjs", "--plan", `${OUT}/plan.json`, "--base", base, "--head", "HEAD",
    "--github-output", `${OUT}/outputs.txt`]);
  return selectedLanes(fs.readFileSync(file("outputs.txt"), "utf8"));
}

function hasBrowser() {
  try {
    const {chromium} = createRequire(path.join(repoRoot, "functions/test/screens/admin.cjs"))("playwright");
    return fs.existsSync(chromium.executablePath());
  } catch {
    return false;
  }
}

/** Puts the pinned Firebase CLI on PATH from the folder CI caches, installing it when missing. */
function hasEmulators() {
  if (capture("java", ["-version"]).status !== 0) return false;
  const version = fs.readFileSync(path.join(repoRoot, "tool/ci/toolchain.env"), "utf8").match(/^FIREBASE_TOOLS_VERSION=(\S+)$/mu)[1];
  const prefix = path.join(os.homedir(), ".cache/firebase-tools");
  const firebase = path.join(prefix, "bin/firebase");
  const pinned = () => fs.existsSync(firebase) && capture(firebase, ["--version"]).stdout.trim() === version;
  if (!pinned()) {
    console.log(`Installing firebase-tools ${version} in ${prefix}.`);
    capture("npm", ["install", "--global", "--prefix", prefix, "--no-audit", "--no-fund", `firebase-tools@${version}`]);
  }
  if (!pinned()) return false;
  process.env.PATH = `${path.dirname(firebase)}${path.delimiter}${process.env.PATH}`;
  return true;
}

export function parseArgs(argv) {
  const args = {list: false, lanes: []};
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--list") args.list = true;
    else if (argv[index] === "--lane" && argv[index + 1]) args.lanes.push(argv[++index]);
    else throw new Error(`Unknown argument: ${argv[index]}`);
  }
  return args;
}

function writeFlutterSelection(base) {
  must("dart", ["run", "tool/harness/lib/flutter_test_selection.dart", "--base", base, "--head", must("git", ["rev-parse", "HEAD"]),
    "--full", "false", "--commit-window", "false", "--output", `${OUT}/flutter-plan.json`]);
  const tests = testPaths(JSON.parse(fs.readFileSync(path.join(repoRoot, OUT, "flutter-plan.json"), "utf8")));
  fs.writeFileSync(path.join(repoRoot, FLUTTER_TESTS), JSON.stringify({tests}));
  return tests.length;
}

function main(argv) {
  const args = parseArgs(argv);
  fs.mkdirSync(path.join(repoRoot, OUT), {recursive: true});
  const base = must("git", ["merge-base", "origin/main", "HEAD"]);
  const lanes = args.lanes.length > 0 ? args.lanes : selectLanes(base);
  console.log(`The merge queue's lanes for this change: ${lanes.join(", ") || "none"}`);
  if (args.list) {
    const {run, notRun} = planLanes(lanes, {emulators: true, browser: true});
    for (const {label} of run) console.log(`  - ${label}`);
    for (const text of notRun) console.log(`  not here - ${text}`);
    return 0;
  }
  const problem = usePinnedToolchain();
  if (problem) throw new Error(problem);
  const wants = (need) => SUITES.some((suite) => lanes.includes(suite.lane) && suite.needs?.includes(need));
  const {run, notRun} = planLanes(lanes, {emulators: wants("emulators") && hasEmulators(), browser: wants("browser") && hasBrowser()});
  const failed = [];
  for (const {label, command, flutterSelection, behindProxy} of run) {
    console.log(`\n==> ${label}`);
    if (flutterSelection && writeFlutterSelection(base) === 0) {
      console.log("No test can reach this change.");
      continue;
    }
    // One at a time: Flutter locks its own folder and the emulators share a port.
    const {status} = spawnSync("bash", ["-eo", "pipefail", "-c", command], {cwd: repoRoot, stdio: "inherit"});
    if (status !== 0) failed.push(behindProxy && process.env.HTTPS_PROXY ? `${label}. ${behindProxy}` : label);
  }
  if (notRun.length > 0) console.log(`\nNot run here, so not checked:\n${notRun.map((text) => `- ${text}`).join("\n")}`);
  console.log(failed.length === 0 ? "\nEvery lane suite this machine can run passed." : `\nFailed:\n${failed.map((label) => `- ${label}`).join("\n")}`);
  return failed.length === 0 ? 0 : 1;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
