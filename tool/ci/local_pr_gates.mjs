#!/usr/bin/env node
// The one command to run before a push: what the merge queue would run for the
// committed change, as far as this machine can. A pull request runs only quick
// checks, so a failure this misses costs a trip through the queue. It runs
// `verify_local --preflight`, "Semantic checks" (.github/workflows/ci.yml),
// "Committed Flutter generated outputs are current"
// (.github/workflows/flutter-ci.yml) and "Tool checks (affected)"
// (.github/workflows/tools-ci.yml). It reads the first two jobs' steps from
// the workflow files, so the local run and CI cannot drift apart. The third
// takes its base and head from GitHub, so it runs a fixed local plan against
// origin/main, and the plan fails if the workflow stops calling
// `affected-tools --check`. That job plans from commits: commit first.
//
//   node tool/ci/local_pr_gates.mjs              # every job
//   node tool/ci/local_pr_gates.mjs --only preflight|semantic|generated|affected|operations|dart|kit|web|pictures|lanes
//   node tool/ci/local_pr_gates.mjs --list       # print the plan, run nothing
//
// Each job runs its `run` steps in order with bash -eo pipefail from the repo
// root; a failing step stops its job, and the other jobs still run. Steps with
// an `if` (failure-only reports) are skipped. Setup actions the checkout
// already has are skipped, the repo's generate-contracts action runs as the
// commands it wraps, and an action this tool does not know fails the plan so a
// workflow change is noticed. "dart" analyzes every Dart package as "Flutter
// analysis and gates" does, when Dart changed: main can merge cleanly and
// still not compile. It then checks that new widgets are in the gallery and
// that app words are managed copy, which the affected plan picks only for some
// Dart files. "kit" runs the four checks that compare a component's record
// with its Dart code, gallery page and web story, when one of those changed: a
// change that sends "affected" to the full matrix would leave them to CI. When
// app or package code changed it also finds code no app uses, such as a kit
// piece no screen draws yet, and when the kit's code changed it runs the Dart
// and the shared web tests that read the source. "operations" runs that
// platform's own checks when it, a contract or a list generated from one
// changed: the affected plan leaves them to its CI job. "web" runs the unit
// tests and types of each web surface whose code changed. "lanes" runs the
// gates and test suites of every lane the queue would select
// (tool/ci/local_lane_tests.mjs), the Dart analysis among them, so "dart" runs
// only when asked for, and it ends with what this machine could not run.
// "pictures" compares the kit's, the design sheet's, the apps' and the
// gallery's pictures with the committed ones, and opens every gallery preview,
// when what they draw changed: CI compares pictures only with a test build.
// Lock files the pub gets rewrite are put back afterwards: CI runs those steps
// too but never checks them.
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
    workflow: ".github/workflows/_mac-release-checks.yml",
    name: "macOS goldens & Widgetbook determinism",
    local: picturesPlan,
  },
  lanes: {workflow: ".github/workflows/flutter-ci.yml", name: "The merge queue's lanes and their tests", local: lanesPlan},
};

// Jobs another job already runs, so only `--only` starts them.
const ON_REQUEST = ["dart"];

// "Tool checks (affected)" as the merge queue runs it, against origin/main.
const AFFECTED_OWNERS = "build/ci/import-owners.json";
const AFFECTED_PLAN_FILE = "build/ci/affected-tools-plan.json";
const AFFECTED_FLAGS = "node tool/run.mjs affected-tools --base origin/main --head HEAD --mode merge_group " +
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

const whenDartChanged = (command) => [
  "if git diff --quiet origin/main -- '*.dart' '*.arb' '*pubspec.yaml' '*analysis_options.yaml'; then",
  "  echo 'No Dart changed.'",
  "else",
  `  ${command}`,
  "fi",
].join("\n");

const dartChecksStep = () => ({
  label: "New widgets are in the gallery and app words are managed copy",
  independent: true,
  command: whenDartChanged(`node tool/run.mjs check ${DART_CHECKS.join(" ")}`),
});

/** Every Dart package's analysis, one at a time, then the widget and copy checks, when Dart changed. */
export function dartPlan(workflowText, jobName = JOBS.dart.name) {
  requireRuns(workflowText, jobName, [DART_ANALYSIS]);
  return [
    {label: "Every Dart package analyzes clean", independent: true, command: whenDartChanged(`${DART_ANALYSIS} --jobs 1`)},
    dartChecksStep(),
  ];
}

/**
 * The widget and copy checks, then the gates and suites of every lane the
 * queue selects; their own file plans and pins those. The lanes include the
 * Dart analysis, so the "dart" job runs only when asked for.
 */
export function lanesPlan(workflowText) {
  requireRuns(workflowText, JOBS.dart.name, [DART_ANALYSIS]);
  return [
    dartChecksStep(),
    {label: "Every lane the merge queue would select, and its test suites", command: "node tool/ci/local_lane_tests.mjs"},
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
// Tests that read the kit's Dart source: the shared web ones that compare each
// piece with its twin, and those at the repository root, such as the names a
// kit component may use. CI runs them; no component check does.
const PARITY_TESTS = "npx vitest run arity";
const SOURCE_TEST_FOLDERS = ["test/architecture", "test/tool", "test/tooling"];

/** The component-record checks, when a record or what it describes changed, then the unused-code check, the source tests and the web parity tests. */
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
// No merge runs that job, so a change it would catch otherwise waits until a
// mobile release.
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
  const ids = args.only ? [args.only] : Object.keys(JOBS).filter((id) => !ON_REQUEST.includes(id));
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
