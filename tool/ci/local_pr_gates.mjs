#!/usr/bin/env node
// Runs, locally and before a PR, `verify_local --preflight` and the CI jobs
// it does not cover: "Semantic checks" (.github/workflows/ci.yml),
// "Committed Flutter generated outputs are current"
// (.github/workflows/flutter-ci.yml) and "Tool checks (affected)"
// (.github/workflows/tools-ci.yml). It reads the first two jobs' steps from
// the workflow files, so the local run and CI cannot drift apart. The third
// takes its base and head from GitHub, so it runs a fixed local plan against
// origin/main, and the plan fails if the workflow stops calling
// `affected-tools --check`. That job plans from commits: commit first.
//
//   node tool/ci/local_pr_gates.mjs              # all nine jobs
//   node tool/ci/local_pr_gates.mjs --only preflight|semantic|generated|affected|operations|dart|kit|web|pictures
//   node tool/ci/local_pr_gates.mjs --list       # print the plan, run nothing
//
// Each job runs its `run` steps in order with bash -eo pipefail from the repo
// root; a failing step stops its job, and the other jobs still run. Steps with
// an `if` (failure-only reports) are skipped. Setup actions the checkout
// already has are skipped, the repo's generate-contracts action runs as the
// commands it wraps, and an action this tool does not know fails the plan so a
// workflow change is noticed. "dart" analyzes every Dart package as "Flutter
// analysis and gates" does, when Dart changed: main can merge cleanly and
// still not compile. It also runs that job's other blocking steps: no Catch UI
// finding, the Riverpod rules are on, and no raw AsyncValue read. It then
// checks that new widgets are in the gallery and that app words are managed
// copy, which the affected plan picks only for some Dart files. "kit" runs the
// four checks that compare a component's record with its Dart code, gallery
// page and web story, when one of those changed: a change that sends
// "affected" to the full matrix would leave them to CI. When app or package
// code changed it also checks that every widget is classified, finds code no
// app uses, such as a kit piece no screen draws yet, and fails when more
// screens use an old way than its limit allows. When the kit's code changed it
// runs the Dart and the shared web tests that read the source. "operations" runs that
// platform's own checks when it, a contract or a list generated from one
// changed: the affected plan leaves them to its CI job. "web" runs the unit
// tests and types of each web surface whose code changed. The last job,
// "pictures", compares the kit's, the design sheet's, the apps' and the
// gallery's pictures with the committed ones, and opens every gallery preview,
// when what they draw changed: CI compares pictures only after the merge. Lock
// files the pub gets rewrite are put back afterwards: CI runs those steps too
// but never checks them.
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import YAML from "yaml";
import {usePinnedToolchain} from "../env/pinned_toolchain.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

export const JOBS = {
  preflight: {workflow: ".github/workflows/ci.yml", name: "Plan affected targets", local: preflightPlan},
  semantic: {workflow: ".github/workflows/ci.yml", name: "Semantic checks"},
  generated: {
    workflow: ".github/workflows/flutter-ci.yml",
    name: "Committed Flutter generated outputs are current",
  },
  affected: {workflow: ".github/workflows/tools-ci.yml", name: "Tool checks (affected)", local: affectedPlan},
  operations: {workflow: ".github/workflows/operations-ci.yml", name: "Operations platform", local: operationsPlan},
  dart: {
    workflow: ".github/workflows/flutter-ci.yml",
    name: "Flutter analysis and gates",
    local: dartPlan,
  },
  kit: {
    workflow: ".github/workflows/react-surface-validation.yml",
    name: "Component records match the kit, the gallery and the web",
    local: kitPlan,
  },
  web: {
    workflow: ".github/workflows/react-surface-validation.yml",
    name: "Website, Admin and shared web tests",
    local: webPlan,
  },
  pictures: {
    workflow: ".github/workflows/visual-integration-ci.yml",
    name: "macOS goldens & Widgetbook determinism",
    local: picturesPlan,
  },
};

// "Tool checks (affected)" as it runs for a PR, against origin/main.
const AFFECTED_OWNERS = "build/ci/import-owners.json";
const AFFECTED_PLAN_FILE = "build/ci/affected-tools-plan.json";
const AFFECTED_FLAGS = "node tool/run.mjs affected-tools --base origin/main --head HEAD --mode pr " +
  `--import-owners ${AFFECTED_OWNERS} --defer-visual-report`;
const AFFECTED_PLAN = [
  {label: "npm ci --prefix tool/impact", command: "npm ci --prefix tool/impact", needs: "tool/impact/node_modules"},
  {label: "Import owners", command: `mkdir -p build/ci && node tool/impact/import_owners.mjs > ${AFFECTED_OWNERS}`},
  {
    // A change the planner sends to the full matrix (a tool or harness edit)
    // runs CI's six bucket jobs instead of this one, and all of it here.
    label: "Affected tool checks",
    command: [
      `${AFFECTED_FLAGS} --json > ${AFFECTED_PLAN_FILE}`,
      `if node -e 'process.exit(require("./${AFFECTED_PLAN_FILE}").mode === "full" ? 0 : 1)'; then`,
      "  echo 'GitHub runs every tool check for this change, so all of them run here: about 20 minutes.'",
      "  node tool/ci/local_tool_matrix.mjs",
      "else",
      `  ${AFFECTED_FLAGS} --check`,
      "fi",
    ].join("\n"),
  },
];

/** Fails when a CI job stopped running what its local plan stands for. */
function requireRuns(workflowText, jobName, fragments) {
  const workflow = YAML.parse(workflowText);
  const job = Object.values(workflow.jobs ?? {}).find((candidate) => candidate.name === jobName);
  if (!job) throw new Error(`No job named "${jobName}".`);
  const runs = (job.steps ?? []).map((step) => String(step.run ?? "")).join("\n");
  for (const fragment of fragments) {
    if (!runs.includes(fragment)) {
      throw new Error(`"${jobName}" no longer runs ${fragment}. Update tool/ci/local_pr_gates.mjs.`);
    }
  }
}

/** The fixed local plan for "Tool checks (affected)", once the job still runs it. */
export function affectedPlan(workflowText, jobName = JOBS.affected.name) {
  requireRuns(workflowText, jobName, ["tool/impact/import_owners.mjs", "node tool/run.mjs affected-tools", "--check"]);
  return AFFECTED_PLAN;
}

const PREFLIGHT = "node tool/harness/verify_local.mjs --preflight";

/** The preflight "Plan affected targets" runs first. Here nothing may be deferred. */
export function preflightPlan(workflowText, jobName = JOBS.preflight.name) {
  requireRuns(workflowText, jobName, [PREFLIGHT]);
  return [{label: "Preflight", command: `${PREFLIGHT} --base origin/main`}];
}

const DART_CHECKS = ["design:new-widget-inventory", "copy:mobile-ownership"];
const DART_ANALYSIS = "node tool/ci/check_flutter_workspace_analysis.mjs";
const CATCH_LINTS = "bash tool/check_catch_ui_lint_drift.sh --check";
const RIVERPOD_LINTS = "bash tool/check_riverpod_lint.sh";
const ASYNC_READS = "dart run tool/architecture/check_async_value_reads.dart --check";
// The Catch UI lint check reads the analysis that just passed, as it does in CI.
const ROOT_ANALYSIS = "build/ci/root-analysis";

/** Every Dart package's analysis, one at a time, then the job's other blocking checks and the widget and copy checks, when Dart changed. */
export function dartPlan(workflowText, jobName = JOBS.dart.name) {
  requireRuns(workflowText, jobName, [DART_ANALYSIS, CATCH_LINTS, RIVERPOD_LINTS, ASYNC_READS]);
  const whenDartChanged = (...commands) => [
    "if git diff --quiet origin/main -- '*.dart' '*.arb' '*pubspec.yaml' '*analysis_options.yaml'; then",
    "  echo 'No Dart changed.'",
    "else",
    ...commands.map((command) => `  ${command}`),
    "fi",
  ].join("\n");
  return [
    {label: "Every Dart package analyzes clean, with no Catch UI finding", independent: true, command: whenDartChanged(
      `${DART_ANALYSIS} --jobs 1 --root-diagnostics-dir ${ROOT_ANALYSIS}`,
      `CATCH_UI_ANALYZE_OUTPUT_PATH=${ROOT_ANALYSIS}/analyze.machine CATCH_UI_ANALYZE_STATUS=0 ${CATCH_LINTS}`)},
    {label: "The Riverpod rules are on", independent: true, command: whenDartChanged(RIVERPOD_LINTS)},
    {label: "No raw AsyncValue read while composing a screen", independent: true, command: whenDartChanged(ASYNC_READS)},
    {label: "New widgets are in the gallery and app words are managed copy", independent: true,
      command: whenDartChanged(`node tool/run.mjs check ${DART_CHECKS.join(" ")}`)},
  ];
}

const KIT_PATHS = [
  "design/components", "packages/catch_ui/lib", "packages/web-ui/src", "widgetbook/lib",
];
const KIT_CHECKS = [
  "design:component-contracts", "design:component-lexicon", "design:widgetbook-contract-refs", "web:shared-ui-adoption",
];
// A kit piece goes unused when the kit adds it or when an app stops drawing it.
const APP_CODE_PATHS = ["':(glob)apps/*/lib/**/*.dart'", "':(glob)packages/*/lib/**/*.dart'"];
const UNUSED_CHECK = "audit:unused-dart";
const CLASSIFICATION_CHECK = "design:widget-classification-check";
const OLD_WAYS_CHECK = "ui-capture:old-ways";
const OLD_WAYS_LIMITS = "tool/ui_capture/audit/old_ways.json";
// Tests that read the kit's Dart source: the shared web ones that compare each
// piece with its twin, and those at the repository root, such as the names a
// kit component may use. CI runs them; no component check does.
const PARITY_TESTS = "npx vitest run arity";
const SOURCE_TEST_FOLDERS = ["test/architecture", "test/tool", "test/tooling"];

/** The component-record checks, when a record or what it describes changed, then the classification, unused-code and old-ways checks, the source tests and the web parity tests. */
export function kitPlan(workflowText) {
  if (!workflowText.includes("npm run web:shared-ui-adoption:check")) {
    throw new Error("React surface validation no longer runs web:shared-ui-adoption. Update tool/ci/local_pr_gates.mjs.");
  }
  return [{
    label: "Every component record matches its Dart code, gallery page and web story",
    independent: true,
    command: [
      `if git diff --quiet origin/main -- ${KIT_PATHS.join(" ")}; then`,
      "  echo 'No component changed.'",
      "else",
      `  node tool/run.mjs check ${KIT_CHECKS.join(" ")}`,
      "fi",
    ].join("\n"),
  }, {
    label: "Every widget is classified",
    independent: true,
    command: [
      `if git diff --quiet origin/main -- ${APP_CODE_PATHS.join(" ")} design/components widgetbook/lib; then`,
      "  echo 'No widget or component record changed.'",
      "else",
      `  node tool/run.mjs check ${CLASSIFICATION_CHECK}`,
      "fi",
    ].join("\n"),
  }, {
    label: "No old way is used more than its limit",
    independent: true,
    command: [
      `if git diff --quiet origin/main -- ${APP_CODE_PATHS.join(" ")} ${OLD_WAYS_LIMITS}; then`,
      "  echo 'No app or package code changed.'",
      "else",
      `  node tool/run.mjs check ${OLD_WAYS_CHECK}`,
      "fi",
    ].join("\n"),
  }, {
    label: "Every piece of Dart code is used by an app",
    independent: true,
    command: [
      `if git diff --quiet origin/main -- ${APP_CODE_PATHS.join(" ")}; then`,
      "  echo 'No app or package code changed.'",
      "else",
      `  node tool/run.mjs check ${UNUSED_CHECK}`,
      "fi",
    ].join("\n"),
  }, {
    label: "The source tests accept the kit",
    independent: true,
    command: [
      `if git diff --quiet origin/main -- packages/catch_ui/lib ${SOURCE_TEST_FOLDERS.join(" ")}; then`,
      "  echo 'No kit code or source test changed.'",
      "else",
      `  flutter test --concurrency=4 --exclude-tags=golden ${SOURCE_TEST_FOLDERS.join(" ")}`,
      "fi",
    ].join("\n"),
  }, {
    label: "The shared web pieces still match the kit",
    independent: true,
    command: [
      "if git diff --quiet origin/main -- packages/catch_ui/lib packages/web-ui/src; then",
      "  echo 'No kit or shared web code changed.'",
      "else",
      `  (cd packages/web-ui && ${PARITY_TESTS})`,
      "fi",
    ].join("\n"),
  }];
}

const OPERATIONS_PATHS = ["operations", "contracts", "packages/command-client", "functions/src/platform/generated"];
const OPERATIONS_CHECK = "npm --prefix operations run check";

/** The operations platform's checks, when it or a contract its tool lists come from changed. */
export function operationsPlan(workflowText, jobName = JOBS.operations.name) {
  requireRuns(workflowText, jobName, [OPERATIONS_CHECK]);
  return [{
    label: "The operations platform and the assistant tool lists match the contracts",
    command: [
      `if git diff --quiet origin/main -- ${OPERATIONS_PATHS.join(" ")}; then`,
      "  echo 'No operations code or contract changed.'",
      "else",
      `  ${OPERATIONS_CHECK}`,
      "fi",
    ].join("\n"),
  }];
}

const WEB_SUITES = [
  {name: "Shared web", paths: ["packages/web-ui", "packages/web-data", "packages/brand"],
    ci: "npm run web:ui:test && npm run web:ui:typecheck && npm run web:data:test && npm run web:data:typecheck"},
  {name: "Admin", paths: ["admin", "packages/web-ui", "packages/web-data", "packages/brand", "contracts"],
    ci: "npm --workspace catch-admin run test:coverage", then: "npm run web:admin:typecheck"},
  {name: "Website", paths: ["website", "packages/web-ui", "packages/web-data", "packages/brand", "contracts"],
    ci: "npm --workspace catch-marketing run test:unit:coverage", then: "npm run web:marketing:typecheck"},
];

/** Each web surface's tests and types when its code changed. One failing does not hide the next. */
export function webPlan(workflowText) {
  return WEB_SUITES.map(({name, paths, ci, then}) => {
    if (!workflowText.includes(ci)) throw new Error(`React surface validation no longer runs ${ci}. Update tool/ci/local_pr_gates.mjs.`);
    return {label: `${name} tests and types`, independent: true, command: [
      `if git diff --quiet origin/main -- ${paths.join(" ")}; then`,
      `  echo '${name}: nothing changed.'`,
      "else",
      `  ${then ? `${ci} && ${then}` : ci}`,
      "fi",
    ].join("\n")};
  });
}

// Every picture suite of the macOS goldens job, with what its pictures draw.
// The merge queue does not run that job, so a change it would catch otherwise
// turns main red after the merge.
const KIT_LIB = ["packages/catch_tokens/lib", "packages/catch_ui/lib"];
const APP_LIB = ["packages/*/lib/*.dart", "apps/*/lib/*.dart"];
export const PICTURE_SUITES = [
  {name: "kit", paths: [...KIT_LIB, "packages/catch_ui/test"], folder: "packages/catch_ui",
    test: "flutter test --concurrency=1 --tags=golden"},
  {name: "design sheet", paths: [...APP_LIB, "test/goldens"], folder: ".", test: "flutter test --concurrency=1 test/goldens"},
  {name: "app", paths: [...APP_LIB, "apps/*/test/goldens"], folder: "apps/*/", test: "flutter test --concurrency=1 test/goldens"},
  // Its other tests open the apps' previews, whose data are files, not Dart.
  {name: "gallery", paths: ["packages/*/lib/*", "apps/*/lib/*", "widgetbook/*"], folder: "widgetbook",
    before: "dart run build_runner build", test: "flutter test --concurrency=1 test"},
];

/** Each picture comparison, as the macOS goldens job runs it, once that job still does. */
export function picturesPlan(workflowText, jobName = JOBS.pictures.name) {
  requireRuns(workflowText, jobName, PICTURE_SUITES.flatMap(({before, test}) => [before, test].filter(Boolean)));
  return PICTURE_SUITES.map(({name, paths, folder, before, test}) => ({
    label: `The ${name} pictures match (look at each change, then refresh with --update-goldens)`,
    command: [
      `if git diff --quiet origin/main -- ${paths.map((entry) => `'${entry}'`).join(" ")}; then`,
      `  echo 'Nothing the ${name} pictures draw changed.'`,
      "elif [ \"$(uname)\" != Darwin ]; then",
      "  echo 'The pictures are drawn on macOS, so they cannot be compared here.'",
      "else",
      "  status=0",
      `  for folder in ${folder}; do`,
      `    [ -d "$folder/${test.endsWith("test/goldens") ? "test/goldens" : "test"}" ] || continue`,
      `    (cd "$folder" && ${before ? `${before} && ` : ""}${test.replace("--concurrency=1", "--concurrency=4")}) || status=$?`,
      "  done",
      "  exit $status",
      "fi",
    ].join("\n"),
  }));
}

// Every step of Flutter CI that can turn a pull request red, by job, with what
// stands for it on a laptop: the gate that runs its command, or why none does.
// A test compares this with the workflow, so a new blocking step has to be
// given a gate, or a reason, before it can be merged.
const SETUP = {none: "gets the runner ready"};
const SUITES = {none: "a test suite; run the package's own tests (TESTS.md)"};
const SELECTION = {none: "picks the tests CI runs; after a change in tool/harness/lib, run its *_test.dart files with dart test"};
const WIDGETBOOK = {none: "needs a Widgetbook build; \"pictures\" opens the gallery on macOS"};
const VERDICT = {none: "adds up the other jobs' results"};
export const FLUTTER_CI_STEPS = {
  "test-plan": {
    "flutter pub get": SETUP,
    "Install the contract generator's dependencies": SETUP,
    "Retain generated English localization for reviewed source": SETUP,
    "Verify test selection safety": SELECTION,
    "Select tests from committed dependency closures": SELECTION,
  },
  "analysis-gates": {
    "Analyze every Dart and Flutter package": {gate: "dart", runs: DART_ANALYSIS},
    "npm ci": SETUP,
    "Riverpod lint plugin smoke check": {gate: "dart", runs: RIVERPOD_LINTS},
    "Reuse the verified root analyzer diagnostics": {none: "hands the analysis to the next step"},
    "Catch UI zero-diagnostic gate": {gate: "dart", runs: CATCH_LINTS},
    "No raw AsyncValue reads while composing a screen": {gate: "dart", runs: ASYNC_READS},
    "Export Catch UI lint drift artifact": {none: "writes a report and never fails on a finding"},
  },
  "ui-lint-smoke": {
    "flutter pub get": SETUP,
    "Catch UI lint plugin smoke check": {none: "tests the lint plugin; \"affected\" picks it when the plugin changes"},
  },
  "flutter-test-shards": {
    "flutter pub get": SETUP,
    "Unit & widget tests": SUITES,
  },
  "app-package-tests": {
    "Decide which package suites this change reaches": SETUP,
    "Resolve repository Flutter dependencies": SETUP,
    "Kernel package tests": SUITES,
    "Catch UI package tests": SUITES,
    "Resolve Widgetbook dependencies": SETUP,
    "Generate Widgetbook directories": WIDGETBOOK,
    "Widgetbook annotations match the generated directories": WIDGETBOOK,
    "Widgetbook package tests": WIDGETBOOK,
    "Check the Widgetbook golden inventory": WIDGETBOOK,
    "Build Widgetbook web app": WIDGETBOOK,
  },
  "analyze-and-test": {
    "Check Flutter CI results": VERDICT,
    "Check the Catch UI lint smoke result": VERDICT,
  },
  "pr-headless-journeys": {
    "flutter pub get": SETUP,
    "Deterministic app-shell integration suites": {none: "walks through both apps; run bash tool/test_app_shell_integration.sh"},
  },
  "app-screens": {
    "npm --prefix functions ci": SETUP,
    "npm --prefix functions run build": SETUP,
    "flutter pub get": SETUP,
    "Install the Firebase CLI": SETUP,
    "Open and use every screen": {none: "needs the Firestore emulator (docs/testing/screen_sweep.md)"},
  },
  // "generated" reads this job's steps from the workflow.
  "generated-outputs": "generated",
};

/** The steps of a workflow that can fail a pull request: {job: {step: command}}. */
export function blockingSteps(workflowText) {
  const jobs = {};
  for (const [id, job] of Object.entries(YAML.parse(workflowText).jobs ?? {})) {
    if (job["continue-on-error"] === true || /event_name != 'pull_request'/u.test(job.if ?? "")) continue;
    const steps = (job.steps ?? []).filter((step) => step.run && step["continue-on-error"] !== true &&
      !/always\(\)|failure\(\)/u.test(step.if ?? ""));
    jobs[id] = Object.fromEntries(steps.map((step) => [step.name ?? step.run.trim().split("\n")[0], step.run.trim()]));
  }
  return jobs;
}

/** What is wrong with a table of stand-ins for a workflow's blocking steps; empty when each step has one. */
export function uncoveredSteps(workflowText, table, plans) {
  const jobs = blockingSteps(workflowText);
  const problems = [];
  for (const [job, steps] of Object.entries(jobs)) {
    const known = table[job];
    if (typeof known === "string") continue;
    for (const [step, command] of Object.entries(steps)) {
      const stand = known?.[step];
      if (!stand) problems.push(`${job}: "${step}" blocks a pull request and no local gate stands for it.`);
      else if (stand.gate) {
        if (command.split("\n").length !== 1 || !command.startsWith(stand.runs)) {
          problems.push(`${job}: "${step}" no longer runs only ${stand.runs}.`);
        }
        if (!plans[stand.gate].some((local) => local.command.includes(stand.runs))) {
          problems.push(`${job}: "${step}" is not in the local ${stand.gate} gate.`);
        }
      }
    }
  }
  for (const [job, steps] of Object.entries(table)) {
    if (!jobs[job]) problems.push(`${job} is listed but blocks nothing in the workflow.`);
    else if (typeof steps !== "string") {
      for (const step of Object.keys(steps)) {
        if (!Object.hasOwn(jobs[job], step)) problems.push(`${job}: "${step}" is listed but blocks nothing in the workflow.`);
      }
    }
  }
  return problems;
}

// Actions the local checkout already covers, or that only report in CI.
const SKIPPED_ACTIONS = [
  "actions/checkout", "actions/setup-node", "actions/upload-artifact",
  "./.github/actions/load-toolchain", "./.github/actions/install-ripgrep",
  "./.github/actions/setup-flutter",
];
// The repo's own composite actions, as the commands they run (functions
// node_modules is already an install step of the jobs that need it).
const MAPPED_ACTIONS = {
  "./.github/actions/generate-contracts":
    "node tool/contracts/generate_schema_contracts.mjs && node tool/design/generate_catch_ui_barrel.mjs",
};
// Installs a worktree already has; run only when the folder is missing.
const INSTALLS = {
  "npm ci": "node_modules",
  "npm --prefix functions ci --ignore-scripts": "functions/node_modules",
};
// Lock files the jobs' pub gets may rewrite.
const RESTORED_LOCKS = ["pubspec.lock", "widgetbook/pubspec.lock"];

/** The local plan for one job: [{label, command, needs?}] in workflow order. */
export function jobPlan(workflowText, jobName) {
  const workflow = YAML.parse(workflowText);
  const job = Object.values(workflow.jobs ?? {}).find((candidate) => candidate.name === jobName);
  if (!job) throw new Error(`No job named "${jobName}".`);
  const plan = [];
  for (const [index, step] of (job.steps ?? []).entries()) {
    const label = step.name ?? step.uses ?? `step ${index + 1}`;
    if (step.uses) {
      const action = step.uses.split("@")[0];
      if (Object.hasOwn(MAPPED_ACTIONS, action)) plan.push({label, command: MAPPED_ACTIONS[action]});
      else if (!SKIPPED_ACTIONS.includes(action)) {
        throw new Error(`"${jobName}" uses ${action}, which this tool does not know. ` +
          "Map it in tool/ci/local_pr_gates.mjs.");
      }
      continue;
    }
    if (step.if) continue;
    const command = String(step.run ?? "").trim();
    if (!command) continue;
    if (/\$\{\{/u.test(command)) {
      throw new Error(`"${jobName}" step "${label}" uses a GitHub expression; run it by hand.`);
    }
    plan.push(Object.hasOwn(INSTALLS, command) ?
      {label: label === `step ${index + 1}` ? command : label, command, needs: INSTALLS[command]} :
      {label: label === `step ${index + 1}` ? command.split("\n")[0] : label, command});
  }
  return plan;
}

export function parseArgs(argv) {
  const args = {only: null, list: false};
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === "--list") args.list = true;
    else if (argv[i] === "--only") args.only = argv[++i];
    else throw new Error(`Unknown argument: ${argv[i]}`);
  }
  if (args.only !== null && !Object.hasOwn(JOBS, args.only)) {
    throw new Error(`--only takes ${Object.keys(JOBS).join(", ")}.`);
  }
  return args;
}

/** Runs one job's plan; stops at the first failing step, unless that step is independent of the next. */
export function runPlan(plan, {exec, exists}) {
  const failed = [];
  for (const step of plan) {
    if (step.needs && exists(step.needs)) continue;
    const status = exec(step.command);
    if (status === 0) continue;
    failed.push({label: step.label, status});
    if (!step.independent) break;
  }
  return failed.length === 0 ? {ok: true} :
    {ok: false, failed: failed.map(({label}) => label).join(", "), status: failed[0].status};
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  const ids = args.only ? [args.only] : Object.keys(JOBS);
  const plans = ids.map((id) => {
    const text = fs.readFileSync(path.join(repoRoot, JOBS[id].workflow), "utf8");
    return [id, (JOBS[id].local ?? jobPlan)(text, JOBS[id].name)];
  });
  if (args.list) {
    for (const [id, plan] of plans) {
      console.log(`${JOBS[id].name} (${id})`);
      for (const step of plan) console.log(`  - ${step.label}${step.needs ? ` (if ${step.needs} is missing)` : ""}`);
    }
    return 0;
  }
  const problem = usePinnedToolchain();
  if (problem) {
    console.error(problem);
    return 1;
  }
  if (ids.includes("affected")) {
    const dirty = spawnSync("git", ["status", "--porcelain", "--untracked-files=no"], {cwd: repoRoot, encoding: "utf8"});
    if (dirty.stdout?.trim()) {
      console.log("Note: affected tool checks plan from commits; uncommitted changes are not in them.");
    }
  }
  const cleanLocks = RESTORED_LOCKS.filter((lock) =>
    spawnSync("git", ["diff", "--quiet", "--", lock], {cwd: repoRoot}).status === 0);
  const failed = [];
  for (const [id, plan] of plans) {
    console.log(`==> ${JOBS[id].name}`);
    const outcome = runPlan(plan, {
      exists: (relative) => fs.existsSync(path.join(repoRoot, relative)),
      exec: (command) => {
        console.log(`$ ${command.split("\n")[0]}${command.includes("\n") ? " …" : ""}`);
        return spawnSync("bash", ["-eo", "pipefail", "-c", command], {cwd: repoRoot, stdio: "inherit"}).status ?? 1;
      },
    });
    if (outcome.ok) console.log(`${JOBS[id].name}: passed`);
    else {
      failed.push(`${JOBS[id].name}: FAILED at "${outcome.failed}" (exit ${outcome.status}); rerun with --only ${id}`);
      console.log(failed.at(-1));
    }
  }
  for (const lock of cleanLocks) {
    if (spawnSync("git", ["diff", "--quiet", "--", lock], {cwd: repoRoot}).status !== 0) {
      spawnSync("git", ["checkout", "--", lock], {cwd: repoRoot});
      console.log(`Put back ${lock}, which a pub get rewrote.`);
    }
  }
  // Last, so that a reader who sees only the end still learns which failed.
  console.log(failed.length === 0 ? "Local PR gates passed." : `${failed.length} local PR gate job(s) failed:\n${failed.join("\n")}`);
  return failed.length === 0 ? 0 : 1;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    process.exitCode = main();
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
