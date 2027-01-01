import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {FLUTTER_CI_STEPS, JOBS, affectedPlan, dartPlan, jobPlan, kitPlan, operationsPlan, parseArgs, PICTURE_SUITES, picturesPlan, preflightPlan, runPlan, uncoveredSteps, webPlan} from "./local_pr_gates.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const realPlan = (id) => jobPlan(fs.readFileSync(path.join(repoRoot, JOBS[id].workflow), "utf8"), JOBS[id].name);

test("the real Semantic checks job plans the semantic gates after the contracts and admin modules", () => {
  const commands = realPlan("semantic").map((step) => step.command);
  const gates = commands.findIndex((command) => command.startsWith("node tool/ci/semantic_gates.mjs run"));
  assert.ok(gates >= 0, "runs the semantic gates");
  assert.ok(commands.findIndex((command) => command.includes("generate_schema_contracts")) < gates, "generates contracts first");
  assert.ok(commands.findIndex((command) => command.includes("generate_admin_action_catalog")) < gates);
});

test("the real generated-outputs job regenerates every app, then diffs and refuses untracked outputs", () => {
  const commands = realPlan("generated").map((step) => step.command).join("\n");
  for (const fragment of [
    "dart run build_runner build --delete-conflicting-outputs",
    "cd apps/host && dart run build_runner build",
    "cd apps/consumer && dart run build_runner build",
    "cd widgetbook && dart run build_runner build",
    "git diff --exit-code -- '*.g.dart' '*.freezed.dart'",
  ]) assert.ok(commands.includes(fragment), fragment);
  assert.ok(!commands.includes("GITHUB_STEP_SUMMARY"), "skips the failure-only report");
});

const workflow = (steps) => `jobs:\n  one:\n    name: Gate\n    steps:\n${steps}`;

test("setup actions are skipped, generate-contracts is mapped, installs run only when missing", () => {
  const plan = jobPlan(workflow([
    "      - uses: actions/checkout@abc",
    "      - uses: ./.github/actions/generate-contracts",
    "      - run: npm ci",
    "      - name: Check",
    "        run: node check.mjs",
    "      - if: failure()",
    "        run: echo report",
  ].join("\n") + "\n"), "Gate");
  assert.deepEqual(plan, [
    {label: "./.github/actions/generate-contracts", command:
      "node tool/contracts/generate_schema_contracts.mjs && node tool/design/generate_catch_ui_barrel.mjs"},
    {label: "npm ci", command: "npm ci", needs: "node_modules"},
    {label: "Check", command: "node check.mjs"},
  ]);
});

test("an unknown action or a GitHub expression fails the plan instead of being dropped", () => {
  assert.throws(() => jobPlan(workflow("      - uses: some/new-action@v1\n"), "Gate"), /does not know/u);
  assert.throws(() => jobPlan(workflow("      - run: echo ${{ inputs.x }}\n"), "Gate"), /GitHub expression/u);
  assert.throws(() => jobPlan(workflow("      - run: true\n"), "Missing"), /No job named/u);
});

test("runPlan stops at the first failure and skips installs that are present", () => {
  const ran = [];
  const plan = [
    {label: "install", command: "npm ci", needs: "node_modules"},
    {label: "a", command: "a"}, {label: "b", command: "b"}, {label: "c", command: "c"},
  ];
  const outcome = runPlan(plan, {exists: () => true, exec: (command) => {
    ran.push(command);
    return command === "b" ? 3 : 0;
  }});
  assert.deepEqual(ran, ["a", "b"]);
  assert.deepEqual(outcome, {ok: false, failed: "b", status: 3});
});

test("an independent step's failure does not hide the next one", () => {
  const ran = [];
  const step = (label) => ({label, command: label, independent: true});
  const outcome = runPlan([step("a"), step("b"), step("c")], {exists: () => false, exec: (command) => {
    ran.push(command);
    return command === "b" ? 0 : 2;
  }});
  assert.deepEqual(ran, ["a", "b", "c"]);
  assert.deepEqual(outcome, {ok: false, failed: "a, c", status: 2});
});

test("a changed contract runs the operations job, whose tool lists come from it", () => {
  const workflow = fs.readFileSync(path.join(repoRoot, JOBS.operations.workflow), "utf8");
  const [step, ...rest] = operationsPlan(workflow);
  assert.deepEqual(rest, []);
  assert.match(step.command, /git diff --quiet origin\/main -- .*\bcontracts\b/u);
  assert.match(step.command, /npm --prefix operations run check/u);
  assert.throws(() => operationsPlan("jobs: {operations: {name: Operations platform, steps: []}}\n"));
});

test("the web job runs each surface's CI tests when its code changed", () => {
  const plan = webPlan(fs.readFileSync(path.join(repoRoot, JOBS.web.workflow), "utf8"));
  assert.deepEqual(plan.map(({label}) => label), ["Shared web tests and types", "Admin tests and types", "Website tests and types"]);
  for (const step of plan) {
    assert.ok(step.independent);
    assert.match(step.command, /git diff --quiet origin\/main -- .*packages\/web-ui/u);
  }
  assert.throws(() => webPlan("jobs: {}\n"), /no longer runs/u);
});

test("parseArgs takes --only with a known job and --list", () => {
  assert.deepEqual(parseArgs(["--only", "generated", "--list"]), {only: "generated", list: true});
  assert.throws(() => parseArgs(["--only", "other"]), /--only takes/u);
  assert.throws(() => parseArgs(["--fast"]), /Unknown argument/u);
});

test("the real affected tool checks job still runs affected-tools --check, so the local plan does", () => {
  const plan = affectedPlan(fs.readFileSync(path.join(repoRoot, JOBS.affected.workflow), "utf8"));
  const commands = plan.map((step) => step.command).join("\n");
  assert.ok(commands.includes("node tool/impact/import_owners.mjs"));
  assert.match(commands, /affected-tools --base origin\/main --head HEAD --mode pr .*--check/u);
  assert.match(commands, /mode === "full"/u, "a full-matrix change is recognized");
  assert.match(commands, /node tool\/ci\/local_tool_matrix\.mjs/u, "and every tool check runs here");
  assert.equal(plan[0].needs, "tool/impact/node_modules", "installs tool/impact only when missing");
});

test("the affected plan fails when the workflow stops running affected-tools --check", () => {
  const text = [
    "jobs:", "  one:", "    name: Tool checks (affected)", "    steps:",
    "      - run: node tool/impact/import_owners.mjs > owners.json",
    "      - run: node tool/run.mjs affected-tools --base a --head b",
  ].join("\n");
  assert.throws(() => affectedPlan(text), /--check/u);
});

test("--only takes the affected job", () => {
  assert.equal(parseArgs(["--only", "affected"]).only, "affected");
  assert.throws(() => parseArgs(["--only", "nope"]), /preflight, semantic, generated, affected, operations, dart, kit, web, pictures/u);
});

test("the dart job analyzes every package the way CI does, when Dart changed", () => {
  const [step, riverpod, reads, checks, ...rest] = dartPlan(fs.readFileSync(path.join(repoRoot, JOBS.dart.workflow), "utf8"));
  assert.deepEqual(rest, []);
  assert.match(checks.command, /git diff --quiet origin\/main -- '\*\.dart'/u, "runs only for a Dart change");
  assert.match(checks.command, /run\.mjs check design:new-widget-inventory copy:mobile-ownership/u);
  for (const each of [step, riverpod, reads]) {
    assert.match(each.command, /git diff --quiet origin\/main -- '\*\.dart'/u, "runs only for a Dart change");
    assert.ok(each.independent, "one failing does not hide the next");
  }
  assert.match(riverpod.command, /bash tool\/check_riverpod_lint\.sh/u);
  assert.match(reads.command, /check_async_value_reads\.dart --check/u);
  const folder = step.command.match(/--root-diagnostics-dir (\S+)/u)[1];
  assert.ok(step.command.includes(`CATCH_UI_ANALYZE_OUTPUT_PATH=${folder}/analyze.machine`), "reads the analysis it just made");
  assert.match(step.command, /check_catch_ui_lint_drift\.sh --check/u);
  assert.match(step.command, /check_flutter_workspace_analysis\.mjs --jobs 1/u, "one package at a time on a Mac in use");
  const text = "jobs:\n  one:\n    name: Flutter analysis and gates\n    steps:\n      - run: echo nothing\n";
  assert.throws(() => dartPlan(text), /no longer runs/u);
});

test("every step of Flutter CI that can block a pull request has a local gate, or a reason it has none", () => {
  const text = fs.readFileSync(path.join(repoRoot, JOBS.dart.workflow), "utf8");
  const plans = {dart: dartPlan(text)};
  assert.deepEqual(uncoveredSteps(text, FLUTTER_CI_STEPS, plans), [],
    "give the step a gate in tool/ci/local_pr_gates.mjs, or say there why it has none");

  const before = "      - name: No raw AsyncValue reads while composing a screen\n";
  assert.ok(text.includes(before));
  const added = text.replace(before, `      - name: New gate\n        run: node new.mjs\n\n${before}`);
  assert.deepEqual(uncoveredSteps(added, FLUTTER_CI_STEPS, plans),
    ['analysis-gates: "New gate" blocks a pull request and no local gate stands for it.']);
  const advisory = added.replace("run: node new.mjs", "continue-on-error: true\n        run: node new.mjs");
  assert.deepEqual(uncoveredSteps(advisory, FLUTTER_CI_STEPS, plans), [], "an advisory step blocks nothing");
  const grown = text.replace("run: bash tool/check_riverpod_lint.sh", "run: |\n          bash tool/check_riverpod_lint.sh\n          node new.mjs");
  assert.match(uncoveredSteps(grown, FLUTTER_CI_STEPS, plans).join(), /no longer runs only/u);
  assert.match(uncoveredSteps(text, FLUTTER_CI_STEPS, {dart: []}).join(), /not in the local dart gate/u);
  const gone = text.replace(before, "      - name: Renamed\n");
  assert.match(uncoveredSteps(gone, FLUTTER_CI_STEPS, plans).join(), /"Renamed" blocks.*is listed but blocks nothing/u);
});

test("the preflight runs first and defers nothing, while CI still runs it", () => {
  assert.equal(Object.keys(JOBS)[0], "preflight");
  const [step, ...rest] = preflightPlan(fs.readFileSync(path.join(repoRoot, JOBS.preflight.workflow), "utf8"));
  assert.deepEqual(rest, []);
  assert.match(step.command, /verify_local\.mjs --preflight --base origin\/main$/u);
  assert.throws(() => preflightPlan("jobs:\n  one:\n    name: Plan affected targets\n    steps: []\n"), /no longer runs/u);
});

test("the pictures job compares every picture suite the macOS goldens job runs", () => {
  const text = fs.readFileSync(path.join(repoRoot, JOBS.pictures.workflow), "utf8");
  const steps = picturesPlan(text);
  for (const step of steps) {
    assert.match(step.command, /git diff --quiet origin\/main -- '/u, "runs only when what it draws changed");
    assert.doesNotMatch(step.command, /update-goldens/u, "never refreshes a picture by itself");
  }
  // The whole gallery suite: a preview that can't load its data draws no picture.
  assert.match(steps.at(-1).command, /build_runner build && flutter test --concurrency=4 test\)/u);
  // A golden suite added to CI has to be added here too, or main finds it first.
  // The gallery's second pass repeats part of its first.
  const inCi = [...text.matchAll(/flutter test --concurrency=1 [^\s)]+/gu)].map(([command]) => command)
    .filter((command) => !command.endsWith(" test/primitive_goldens_test.dart"));
  assert.deepEqual([...new Set(inCi)].sort(), [...new Set(PICTURE_SUITES.map(({test}) => test))].sort());
  // Every folder that keeps pictures belongs to one of them.
  const kept = fs.globSync(["test/goldens", "{apps,packages}/*/test/goldens"], {cwd: repoRoot}).sort();
  assert.deepEqual(kept, ["apps/consumer/test/goldens", "packages/catch_ui/test/goldens", "test/goldens"]);
  const gone = "jobs:\n  one:\n    name: macOS goldens & Widgetbook determinism\n    steps:\n      - run: echo nothing\n";
  assert.throws(() => picturesPlan(gone), /no longer runs/u);
});

test("a changed component runs every check of its record, while CI still runs the web one", () => {
  const [step, classified, oldWays, unused, sources, parity, ...rest] = kitPlan(fs.readFileSync(path.join(repoRoot, JOBS.kit.workflow), "utf8"));
  assert.deepEqual(rest, []);
  assert.match(step.command, /git diff --quiet origin\/main -- design\/components .*widgetbook\/lib/u);
  assert.match(step.command,
    /run\.mjs check design:component-contracts design:component-lexicon design:widgetbook-contract-refs web:shared-ui-adoption/u);
  assert.match(classified.command, /git diff --quiet origin\/main -- .*apps\/\*\/lib.*packages\/\*\/lib.*design\/components widgetbook\/lib/u);
  assert.match(classified.command, /run\.mjs check design:widget-classification-check/u);
  assert.match(oldWays.command, /git diff --quiet origin\/main -- .*apps\/\*\/lib.*packages\/\*\/lib.*old_ways\.json/u);
  assert.match(oldWays.command, /run\.mjs check ui-capture:old-ways/u);
  assert.match(unused.command, /git diff --quiet origin\/main -- .*apps\/\*\/lib.*packages\/\*\/lib/u);
  assert.match(unused.command, /run\.mjs check audit:unused-dart/u);
  assert.match(sources.command, /git diff --quiet origin\/main -- packages\/catch_ui\/lib test\/architecture /u);
  assert.match(sources.command, /flutter test .*--exclude-tags=golden test\/architecture test\/tool test\/tooling/u);
  assert.match(parity.command, /packages\/catch_ui\/lib packages\/web-ui\/src; then[\s\S]*npx vitest run arity/u);
  assert.throws(() => kitPlan("jobs: {}\n"), /no longer runs/u);
});
