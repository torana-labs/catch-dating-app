import assert from "node:assert/strict";
import path from "node:path";
import fs from "node:fs";
import os from "node:os";
import {spawnSync} from "node:child_process";
import {createRequire} from "node:module";
import {createHash} from "node:crypto";
import test from "node:test";
import vm from "node:vm";
// Keep the actual Required CI policy exercised by the registered Harness suite.
import "../ci/required_ci_policy.test.mjs";
import {planAffectedToolChecks, toolsOwnUiLintSmoke, uniqueToolChecks} from "../lib/tool_impact.mjs";
import {deferQueueOnlyTargets, planAffected} from "./lib/component_graph.mjs";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";
import {extractSteps} from "./lib/workflow_steps.mjs";
import {contextPackagesOf, readContextMap} from "../lib/catch_source_roots.mjs";
import {parse as parseYaml} from "yaml";
import {isToolsManifestPath, loadToolsManifestFromSnapshot} from "../lib/tools_manifest.mjs";

const repositorySnapshot = createRepositorySnapshot();
const graph = repositorySnapshot.readJson(
  "tool/harness/component_graph.json",
  {required: true},
);
const toolsManifest = loadToolsManifestFromSnapshot(repositorySnapshot);
const workflow = (name) => repositorySnapshot.readText(
  `.github/workflows/${name}`,
  {required: true},
);
const retiredPlanner = ["plan", "ci.mjs"].join("_");

const captureSourcesPath = "tool/ci/synthetic_capture_sources.json";

function captureLabelFixture(t, {table} = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "capture-label-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const step = extractSteps(workflow("flutter-ci.yml")).find(
    (entry) => entry.name === "Label synthetic RSVP widget captures",
  );
  assert.ok(step?.run);
  // Relocate only the existing absolute fixture roots in the source table;
  // execute the real shell and Python labeler, including its relative nested
  // roots and manifest.
  const sources = path.join(root, "capture_sources.json");
  fs.writeFileSync(sources, table == null
    ? repositorySnapshot.readText(captureSourcesPath, {required: true})
      .replaceAll("/tmp/catch-", `${root}/legacy/catch-`)
    : JSON.stringify(table));
  const command = step.run;
  const output = path.join(root, "output");
  const write = (relative, bytes = "synthetic pixels") => {
    const file = path.join(root, relative);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, bytes);
    return file;
  };
  const run = () => spawnSync("bash", ["-e", "-c", command], {
    cwd: root,
    encoding: "utf8",
    env: {...process.env, CAPTURE_OUTPUT_DIR: output, CAPTURE_SHARD_INDEX: "2", CAPTURE_SOURCES: sources,
      GITHUB_SHA: "a".repeat(40), GITHUB_RUN_ID: "123", GITHUB_RUN_ATTEMPT: "4"},
  });
  return {root, output, write, run};
}

test("synthetic capture retention preserves nested themes and existing flat source labels", (t) => {
  const fixture = captureLabelFixture(t);
  fixture.write("artifacts/response-detail-review/after/response/light.png", "response light");
  fixture.write("artifacts/response-detail-review/after/response/dark.png", "response dark");
  fixture.write("artifacts/response-detail-review/after/response/readme.txt");
  fixture.write("legacy/catch-event-chat-review/directory-loaded.png", "flat directory");
  fixture.write("legacy/catch-event-chat-review/nested/ignored.png");
  fixture.write("legacy/catch-form-profile-review/account-forms-light-1.0.png", "account forms");
  const result = fixture.run();
  assert.equal(result.status, 0, result.stderr);
  const manifest = JSON.parse(fs.readFileSync(path.join(fixture.output, "manifest.json"), "utf8"));
  assert.equal(manifest.sourceSha, "a".repeat(40));
  assert.equal(manifest.runId, "123");
  assert.equal(manifest.runAttempt, "4");
  assert.equal(manifest.shardIndex, "2");
  assert.match(manifest.label, /synthetic.*not live or visually reviewed/u);
  assert.deepEqual(manifest.captures.map((entry) => entry.path).sort(), [
    "audience-response-catalog/response/dark.png",
    "audience-response-catalog/response/light.png",
    "event-chat/directory-loaded.png",
    "form-profile-question/account-forms-light-1.0.png",
  ]);
  // The labels come from the table, which screen moves rewrite; this test
  // names groups and file prefixes, never test paths.
  const table = JSON.parse(repositorySnapshot.readText(captureSourcesPath, {required: true}));
  const group = (id) => table.groups.find((candidate) => candidate.group === id);
  const prefixed = (id, prefix) => group(id).prefixSources
    .find((rule) => rule.prefixes.includes(prefix)).sourceTest;
  const expected = {
    "audience-response-catalog": group("audience-response-catalog").sourceTest,
    "event-chat": prefixed("event-chat", "directory-"),
    "form-profile-question": prefixed("form-profile-question", "account-"),
  };
  for (const entry of manifest.captures) {
    assert.equal(entry.sourceTest, expected[entry.path.split("/")[0]]);
    assert.equal(entry.sha256, createHash("sha256")
      .update(fs.readFileSync(path.join(fixture.output, entry.path))).digest("hex"));
  }
});

test("the capture labeler reads its source table from the repository file", () => {
  const steps = Object.values(parseYaml(workflow("flutter-ci.yml")).jobs)
    .flatMap((job) => job.steps ?? [])
    .filter((entry) => entry.name === "Label synthetic RSVP widget captures");
  assert.equal(steps.length, 1);
  assert.equal(steps[0].env.CAPTURE_SOURCES, undefined);
  assert.ok(steps[0].run.includes(`os.environ.get('CAPTURE_SOURCES', '${captureSourcesPath}')`));
  const table = JSON.parse(repositorySnapshot.readText(captureSourcesPath, {required: true}));
  for (const entry of table.groups) {
    assert.ok(repositorySnapshot.readText(entry.sourceTest), `${entry.group}: ${entry.sourceTest} is not tracked`);
    for (const rule of entry.prefixSources ?? []) {
      assert.ok(repositorySnapshot.readText(rule.sourceTest), `${entry.group}: ${rule.sourceTest} is not tracked`);
    }
  }
});

test("a relative capture root stays a repository path after its test moves into an app", (t) => {
  const fixture = captureLabelFixture(t, {table: {groups: [{
    group: "moved", directory: "artifacts/moved-review", nested: true,
    sourceTest: "apps/host/test/moved_preview_test.dart",
  }]}});
  fixture.write("artifacts/moved-review/screen/light.png", "moved light");
  fixture.write("apps/host/artifacts/moved-review/screen/stale.png", "package copy is ignored");
  const result = fixture.run();
  assert.equal(result.status, 0, result.stderr);
  const manifest = JSON.parse(fs.readFileSync(path.join(fixture.output, "manifest.json"), "utf8"));
  assert.deepEqual(manifest.captures.map((entry) => [entry.path, entry.sourceTest]), [
    ["moved/screen/light.png", "apps/host/test/moved_preview_test.dart"],
  ]);
});

test("synthetic capture retention permits absent unselected groups", (t) => {
  const fixture = captureLabelFixture(t);
  const result = fixture.run();
  assert.equal(result.status, 0, result.stderr);
  assert.equal(fs.existsSync(fixture.output), false);
});

for (const position of ["root", "ancestor", "directory", "file"]) {
  test(`synthetic capture retention refuses a nested ${position} symlink`, (t) => {
    const fixture = captureLabelFixture(t);
    const external = fixture.write("outside/light.png", "must not be retained");
    const relative = {
      root: "artifacts/response-detail-review/after",
      ancestor: "artifacts/response-detail-review",
      directory: "artifacts/response-detail-review/after/response",
      file: "artifacts/response-detail-review/after/response/light.png",
    }[position];
    const link = path.join(fixture.root, relative);
    fs.mkdirSync(path.dirname(link), {recursive: true});
    fs.symlinkSync(position === "file" ? external : path.dirname(external), link);
    const result = fixture.run();
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /Refusing symlink capture (?:root|entry)/u);
    assert.equal(fs.existsSync(path.join(fixture.output, "manifest.json")), false);
  });
}

test("no workflow materializes the route or widget catalog inventory into the checkout", () => {
  // Their checks derive both from live source; a materialized copy would let a
  // check read something other than the source it judges.
  const files = repositorySnapshot.listFiles({prefix: ".github/workflows/"}).filter(file => /\.ya?ml$/u.test(file));
  assert.ok(files.length > 0);
  for (const file of files) {
    assert.doesNotMatch(repositorySnapshot.readText(file, {required: true}),
      /generated_inventories|generated-inventories-materialized|INVENTORY_MATERIALIZED/u, file);
  }
});
const retiredUiWrapperNames = [
  "check_sizing.sh",
  "check_ui_allow_debt.sh",
  "check_ui_local_constant_wrappers.sh",
  "check_ui_system_raw_values.sh",
];
const retiredDerivedAuditPaths = [
  "docs/audit_registry/definition_catalog.json",
  "docs/audit_registry/consolidation_candidates.json",
  "docs/audit_registry/l10n_key_usage.json",
  "tool/audit/definition_catalog.py",
  "docs/audit_registry/widget_antipattern_scan.json",
  "tool/scan_widget_antipatterns.py",
  "tool/migrate_widget_functions.py",
];
const retiredProviderGraphPaths = [
  "docs/generated/provider_graph/README.md",
  "docs/generated/provider_graph/provider_graph.html",
  "docs/generated/provider_graph/provider_graph.json",
  "docs/generated/provider_graph/provider_graph.mmd",
];
const retiredReactDependencyGraphPaths = [
  "docs/generated/react_dependency_graph/README.md",
  "docs/generated/react_dependency_graph/react_dependency_graph.json",
  "docs/generated/react_dependency_graph/react_dependency_graph.mmd",
];
const livePolicyAuthorityPaths = [
  "AGENTS.md",
  "docs/README.md",
  "docs/agent_operating_model.md",
  "docs/app_architecture.md",
  "tool/README.md",
  // The tools manifest's text, wherever tool/lib/tools_manifest.mjs keeps it.
  ...repositorySnapshot.listFiles({prefix: "tool/"}).filter(isToolsManifestPath),
];
const liveReactDependencyGraphAuthorityPaths = [
  ...livePolicyAuthorityPaths,
  "docs/web_surface_architecture.md",
  ".github/workflows/admin-website.yml",
  ".github/workflows/marketing-website.yml",
  ".github/workflows/react-surface-validation.yml",
];
const toolPreflightCheckoutClosure = [
  "/tool/",
  "/.github/actions/load-toolchain/action.yml",
  "/functions/package.json",
  "/pubspec.yaml",
  "/.github/workflows/_mac-release-checks.yml",
  "/.github/workflows/app-build-matrix.yml",
  "/.github/workflows/mobile-beta.yml",
  "/.github/workflows/mobile-production.yml",
];
const affectedIndexCheckoutClosure = [
  "/tool/",
  "/.github/actions/load-toolchain/action.yml",
];
const fastGateCheckoutClosure = [
  "/.github/actions/load-toolchain/action.yml",
  "/tool/ci/toolchain.env",
  "/tool/architecture/context_map.json",
  "/tool/lib/",
  "/tool/test/check_flutter_test_size.mjs",
  "/tool/test/flutter_test_size_baseline.json",
  "/test/",
  "/integration_test/",
  "/apps/*/test/",
  "/apps/*/integration_test/",
  "/packages/*/test/",
];

/** One top-level job of a workflow, up to the next job. */
function jobBlock(source, id) {
  const start = source.indexOf(`\n  ${id}:\n`);
  assert.notEqual(start, -1, `Missing job ${id}`);
  const next = source.slice(start + 1).search(/\n  [a-z][\w-]*:\n/u);
  return next === -1 ? source.slice(start + 1) : source.slice(start + 1, start + 1 + next + 1);
}

function namedStep(source, name) {
  const marker = `      - name: ${name}`;
  const start = source.indexOf(marker);
  assert.notEqual(start, -1, `missing workflow step ${name}`);
  const end = source.indexOf("\n      - ", start + marker.length);
  return source.slice(start, end === -1 ? source.length : end);
}

function literalSparsePaths(step) {
  const match = /sparse-checkout: \|\n((?: {12}\S.*(?:\n|$))+)/u.exec(step);
  assert.ok(match, "missing literal sparse-checkout block");
  return match[1]
    .trimEnd()
    .split("\n")
    .map((line) => line.trim());
}

function localModuleImports(source) {
  return [...source.matchAll(/(?:\bfrom\s+|\bimport\s*\(\s*)["'](\.[^"']+)["']/gu)]
    .map((match) => match[1]);
}

test("Flutter UI lint wiring uses one analyzer census and no legacy wrappers", () => {
  const flutter = workflow("flutter-ci.yml");
  assert.equal(
    [...flutter.matchAll(/dart analyze --format machine/gu)].length,
    0,
  );
  assert.match(flutter, /check_flutter_workspace_analysis\.mjs --root-diagnostics-dir/u);
  assert.match(flutter, /CATCH_UI_ANALYZE_OUTPUT_PATH=\/tmp\/catch-ui-root-analysis\/analyze.machine/u);
  assert.match(flutter, /check_catch_ui_lint_drift\.sh --check/u);
  assert.match(namedStep(flutter, "Catch UI lint plugin smoke check"),
    /if: \$\{\{ needs.test-plan.outputs.ui_lint_smoke == 'true' && !inputs.ui_lint_smoke_in_tools \}\}/u);
  for (const retired of retiredUiWrapperNames) {
    assert.doesNotMatch(flutter, new RegExp(retired.replace(".", "\\."), "u"));
  }
});

test("Flutter package suites and Widgetbook run only for changes their closure reaches", () => {
  const flutter = workflow("flutter-ci.yml");
  const scope = namedStep(flutter, "Decide which package suites this change reaches");
  assert.match(scope, /node tool\/ci\/flutter_package_scope\.mjs/u);
  assert.match(scope, /--event "\$EVENT_NAME"/u);
  assert.match(scope, /EVENT_NAME: \$\{\{ github\.event_name \}\}/u);
  assert.match(scope, /--summary "\$GITHUB_STEP_SUMMARY"/u);
  for (const name of ["packages/kernel", "packages/catch_ui", "widgetbook"]) {
    assert.match(scope, new RegExp(`--package ${name}\\b`, "u"));
  }
  // The app packages' tests run in the test shards.
  assert.doesNotMatch(scope, /--package apps\//u);
  // Each suite keeps its own scope output, and runs after an independent
  // suite fails once its own setup step succeeded.
  for (const [step, setup, output] of [
    ["Kernel package tests", "pub", "kernel"],
    ["Catch UI package tests", "pub", "catch_ui"],
    ["Resolve Widgetbook dependencies", "pub", "widgetbook"],
    ["Generate Widgetbook directories", "widgetbook_pub", "widgetbook"],
    // Widgetbook compiles from build_runner output that isn't committed.
    ["Check the Widgetbook golden inventory", "widgetbook_codegen", "widgetbook"],
    ["Build Widgetbook web app", "widgetbook_codegen", "widgetbook"],
  ]) {
    assert.match(namedStep(flutter, step), new RegExp(
      `if: \\$\\{\\{ !cancelled\\(\\) && steps\\.${setup}\\.outcome == 'success' && steps\\.scope\\.outputs\\.${output} == 'true' \\}\\}`,
      "u"), step);
  }
  // The Node checks read the annotations; this proves they name every use case
  // exactly as build_runner's output does.
  const parity = namedStep(flutter, "Widgetbook annotations match the generated directories");
  assert.match(parity, /steps\.widgetbook_codegen\.outcome == 'success'/u);
  assert.match(parity, /node tool\/design\/lib\/widgetbook_use_cases\.mjs --verify-generated/u);
  assert.match(namedStep(flutter, "Generate Widgetbook directories"), /id: widgetbook_codegen[\s\S]*dart run build_runner build/u);
});

test("Flutter selection keeps full validation and bounds matrix outputs", () => {
  const ci = workflow("ci.yml");
  const flutter = workflow("flutter-ci.yml");
  assert.match(ci, /uses: \.\/\.github\/workflows\/flutter-ci.yml[\s\S]*?full: \$\{\{ needs.plan.outputs.full == 'true' \}\}/u);
  assert.match(flutter, /matrix: \$\{\{ fromJSON\(needs.test-plan.outputs.matrix\) \}\}/u);
  assert.match(namedStep(flutter, "Verify test selection safety"), /dart test tool\/harness\/lib\/flutter_test_selection_test.dart/u);
  assert.match(namedStep(flutter, "Select tests from committed dependency closures"), /--base "\$BASE_SHA" --head "\$SOURCE_SHA" --full "\$FULL"/u);
  // Without the generator's dependencies every contract change runs the suite.
  assert.match(namedStep(flutter, "Install the contract generator's dependencies"), /npm --prefix functions ci --ignore-scripts/u);
  assert.ok(flutter.indexOf("Install the contract generator's dependencies") <
    flutter.indexOf("Select tests from committed dependency closures"));
  assert.match(flutter, /TEST_PLAN_RESULT: \$\{\{ needs\['test-plan'\].result \}\}/u);
  assert.match(flutter, /"\$\{TEST_PLAN_RESULT\}" != "success"/u);
  assert.match(namedStep(flutter, "Unit & widget tests"), /\.sourceSha == \$sha/u);
});

test("a test shard runs each package group from its directory and combines its coverage", (t) => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "flutter-shard-step-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const bin = path.join(root, "bin");
  fs.mkdirSync(bin);
  fs.mkdirSync(path.join(root, "apps/host"), {recursive: true});
  fs.mkdirSync(path.join(root, "build/ci"), {recursive: true});
  fs.writeFileSync(path.join(root, "build/ci/flutter-test-plan.json"), JSON.stringify({
    sourceSha: "abc",
    shards: [{groups: [
      {package: "apps/host", files: ["test/host_test.dart"]},
      {package: ".", files: ["test/a_test.dart", "test/b_test.dart"]},
    ]}],
  }));
  const trace = path.join(root, "trace.jsonl");
  for (const tool of ["flutter", "node"]) {
    fs.writeFileSync(path.join(bin, tool), `#!/bin/sh
printf '{"tool":"%s","cwd":"%s","args":"%s"}\\n' "${tool}" "$PWD" "$*" >> "$TRACE"
[ "${tool}" = flutter ] && [ "$PWD" = "$FAIL_IN" ] && exit 3
exit 0
`, {mode: 0o755});
  }
  const step = extractSteps(workflow("flutter-ci.yml")).find((entry) => entry.name === "Unit & widget tests");
  const run = (failIn) => {
    fs.rmSync(trace, {force: true});
    const result = spawnSync("bash", ["-e", "-c", step.run], {cwd: root, encoding: "utf8", env: {
      ...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`, TRACE: trace,
      FAIL_IN: failIn, GITHUB_SHA: "abc", SHARD_INDEX: "0", SHARD_TOTAL: "1",
    }});
    return {status: result.status, calls: fs.readFileSync(trace, "utf8").trim().split("\n").map((line) => JSON.parse(line))};
  };
  const passed = run("");
  assert.equal(passed.status, 0);
  const real = fs.realpathSync(root);
  assert.deepEqual(passed.calls.map(({tool, cwd}) => [tool, cwd]),
    [["flutter", path.join(real, "apps/host")], ["flutter", real], ["node", real]]);
  assert.match(passed.calls[0].args, /--exclude-tags=golden --coverage .* test\/host_test\.dart$/u);
  assert.match(passed.calls[1].args, / test\/a_test\.dart test\/b_test\.dart$/u);
  assert.equal(passed.calls[2].args,
    "tool/test/flutter_coverage_report.mjs --package-lcov apps/host --package-lcov . --output coverage/lcov.info");
  // A failed group still lets the next one run, then fails the step.
  const failed = run(path.join(real, "apps/host"));
  assert.notEqual(failed.status, 0);
  assert.deepEqual(failed.calls.map(({tool}) => tool), ["flutter", "flutter", "node"]);
});

test("Flutter analysis covers every pubspec and empty test selections fail closed", () => {
  const flutter = workflow("flutter-ci.yml");
  const aggregate = namedStep(flutter, "Analyze every Dart and Flutter package");
  assert.match(
    aggregate,
    /node tool\/ci\/check_flutter_workspace_analysis\.mjs/u,
  );
  assert.doesNotMatch(flutter, /flutter analyze/u);

  const shard = namedStep(flutter, "Unit & widget tests");
  assert.match(shard, /if \[\[ "\$\{count\}" == "0" \]\]; then/u);
  assert.match(shard, /No test files were selected for shard/u);
  assert.doesNotMatch(
    shard,
    /if \[\[ "\$\{count\}" == "0" \]\]; then\s+exit 0/u,
  );

  assert.match(shard, /flutter test[^\n]*--coverage/u);
  // Without this the report measures nothing under packages/platform or the
  // app packages and still passes.
  // Promoted context packages (tool/architecture/context_map.json) join the measured packages.
  // The shared pages left the root package for catch_pages (#3094).
  const measured = ["catch_dating_app", "catch_pages", "catch_platform", "catch_host_app", "catch_consumer_app",
    ...contextPackagesOf(readContextMap(repositoryRoot)).map((entry) => entry.package)];
  const measuredCoverage = /--coverage-package '\^\(([^)]*)\)\$'/u.exec(shard);
  assert.ok(measuredCoverage, "flutter-ci.yml must pass --coverage-package");
  assert.deepEqual(measuredCoverage[1].split("|").sort(), [...measured].sort(),
    `flutter-ci.yml must measure ${measured.join(", ")}`);
  const coverage = namedStep(flutter, "Merge coverage without rerunning tests");
  assert.match(coverage, /--merge-shards coverage\/shards/u);
  assert.match(coverage, /--expected-shards "\$SHARD_TOTAL"/u);
  const coverageJob = flutter.slice(
    flutter.indexOf("  flutter-coverage:"), flutter.indexOf("  app-package-tests:"),
  );
  assert.match(coverageJob, /needs: \[test-plan, flutter-test-shards\]/u);
  // Visibility-only: pull requests and queue groups don't spend a runner turn on it.
  assert.match(coverageJob, /if: \$\{\{ github.event_name != 'pull_request' && github.event_name != 'merge_group' \}\}/u);
  // The aggregate accepts a skipped coverage job only where coverage is meant to skip.
  const coverageAggregate = jobBlock(flutter, "analyze-and-test");
  assert.match(coverageAggregate, /\[\[ "\$\{COVERAGE_RESULT\}" == "skipped" && \( "\$\{EVENT_NAME\}" == "pull_request" \|\| "\$\{EVENT_NAME\}" == "merge_group" \) \]\]/u);
  assert.match(coverageAggregate, /"\$\{coverage_ok\}" != "true"/u);
  assert.doesNotMatch(coverageJob, /flutter test|setup-flutter/u);
  assert.match(flutter, /name: flutter-coverage-shard-\$\{\{ github.run_id \}\}-\$\{\{ github.sha \}\}-\$\{\{ matrix.shard_index \}\}/u);
  assert.match(coverageJob, /pattern: flutter-coverage-shard-\$\{\{ github.run_id \}\}-\$\{\{ github.sha \}\}-\*/u);
});

test("Flutter CI runs every package suite and Widgetbook in one job without masking failures", () => {
  const flutter = workflow("flutter-ci.yml");
  // Widgetbook folded into the package job. The app packages' tests run in
  // the test shards instead.
  assert.doesNotMatch(flutter, /^  widgetbook:\n/mu);
  assert.doesNotMatch(flutter, /Widgetbook analyze & build/u);
  const job = flutter.slice(
    flutter.indexOf("  app-package-tests:"), flutter.indexOf("  analyze-and-test:"),
  );
  assert.match(job, /^  app-package-tests:\n(?:    #.*\n)*    name: Kernel, Catch UI & Widgetbook package tests\n/mu);
  assert.doesNotMatch(job, /apps\/(?:host|consumer)/u);
  assert.match(job, /timeout-minutes: 35\n/u);
  assert.doesNotMatch(job, /continue-on-error:|\n    if:|strategy:/u);
  const steps = extractSteps(`jobs:\n${job}`);
  const order = [];
  for (const [name, directory, run] of [
    ["Kernel package tests", "packages/kernel", "dart test --concurrency=1"],
    ["Catch UI package tests", "packages/catch_ui", "flutter test --concurrency=1 --exclude-tags=golden"],
    ["Resolve Widgetbook dependencies", "widgetbook", "flutter pub get"],
    ["Check the Widgetbook golden inventory", "widgetbook",
      'flutter test test/primitive_goldens_test.dart --plain-name "generator visits every registered case and every designation once"'],
    ["Build Widgetbook web app", "widgetbook", "flutter build web --release"],
  ]) {
    const matches = steps.filter((step) => step.name === name);
    assert.equal(matches.length, 1, `${name} must run exactly once`);
    const [step] = matches;
    // No filenames or name filters: Flutter discovers the whole package,
    // including nested and newly added test files. The library's macOS PNG
    // goldens run in _mac-release-checks.yml, so its job excludes the tag.
    assert.equal(step.workingDirectory, directory);
    assert.equal(step.run, run);
    // CI narrows to the change scope; locally every suite still runs.
    assert.equal(step.runnable, true, name);
    // No implicit success(): a failed suite never hides an independent one.
    assert.match(step.if, /^\$\{\{ !cancelled\(\) && /u, name);
    order.push(steps.indexOf(step));
  }
  // Cheapest first, the long Widgetbook web build last.
  assert.deepEqual(order, [...order].sort((left, right) => left - right));
  // Shared setup runs once, before every suite.
  assert.equal(steps.filter((step) => step.run === "flutter pub get" && step.workingDirectory === ".").length, 1);
  assert.equal((job.match(/uses: \.\/\.github\/actions\/setup-flutter/gu) ?? []).length, 1);
  assert.equal((job.match(/node tool\/ci\/flutter_package_scope\.mjs/gu) ?? []).length, 1);
  // The summary names every suite's outcome, even after a failure.
  const summary = namedStep(job, "Summarize package suite outcomes");
  assert.match(summary, /if: always\(\)/u);
  for (const id of ["kernel", "catch_ui", "widgetbook_pub", "widgetbook_inventory", "widgetbook_build"]) {
    assert.match(summary, new RegExp(`\\$\\{\\{ steps\\.${id}\\.outcome \\}\\}`, "u"), id);
  }
  const summaryRun = steps.find((step) => step.name === "Summarize package suite outcomes");
  const out = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "package-summary-")), "summary.md");
  const run = spawnSync("bash", ["-e", "-c", summaryRun.run], {
    env: {
      ...process.env, GITHUB_STEP_SUMMARY: out,
      SCOPE_KERNEL: "false", KERNEL: "skipped", SCOPE_CATCH_UI: "true", CATCH_UI: "failure",
      SCOPE_WIDGETBOOK: "true", WIDGETBOOK_PUB: "failure", WIDGETBOOK_INVENTORY: "skipped", WIDGETBOOK_BUILD: "skipped",
    },
    encoding: "utf8",
  });
  assert.equal(run.status, 0, run.stderr);
  const table = fs.readFileSync(out, "utf8");
  assert.match(table, /\| Catch UI package tests \| failure \|/u);
  assert.match(table, /\| Kernel package tests \| not affected \|/u);
  assert.match(table, /\| Build Widgetbook web app \| not run: its setup or an earlier step failed \|/u);

  assert.match(flutter, /needs:\n(?:      - .*\n)*      - app-package-tests/u);
  const aggregateJob = jobBlock(flutter, "analyze-and-test");
  assert.doesNotMatch(aggregateJob, /widgetbook|WIDGETBOOK/u);
  const aggregate = extractSteps(flutter)
    .find((step) => step.name === "Check Flutter CI results");
  assert.match(namedStep(flutter, "Check Flutter CI results"),
    /APP_PACKAGES_RESULT: \$\{\{ needs\['app-package-tests'\]\.result \}\}/u);
  const environment = {
    ...process.env, TEST_PLAN_RESULT: "success", GATES_RESULT: "success",
    APP_PACKAGES_RESULT: "success", COVERAGE_RESULT: "success", TESTS_RESULT: "success",
    SCREENS_RESULT: "success", AUDIT_RESULT: "success", EVENT_NAME: "merge_group", FULL: "false",
  };
  for (const variable of ["TEST_PLAN_RESULT", "GATES_RESULT", "APP_PACKAGES_RESULT", "TESTS_RESULT"]) {
    for (const [result, expected] of [["success", 0], ["failure", 1], ["skipped", 1], ["cancelled", 1]]) {
      const check = spawnSync("bash", ["-e", "-c", aggregate.run], {
        env: {...environment, [variable]: result}, encoding: "utf8",
      });
      assert.equal(check.status, expected, `${variable}=${result}: ${check.stderr}`);
    }
  }
  // Every app screen opens, and every app picture is scored, wherever this lane
  // runs. Only a run started by hand for one change may leave them out.
  for (const [job, variable] of [["app-screens", "SCREENS_RESULT"], ["screen-audit", "AUDIT_RESULT"]]) {
    assert.ok(namedStep(flutter, "Check Flutter CI results").includes(`${variable}: \${{ needs['${job}'].result }}`));
    assert.match(jobBlock(flutter, job),
      /\n    if: \$\{\{ github\.event_name != 'workflow_dispatch' \|\| inputs\.full \}\}\n/u);
    for (const [event, full, result, expected] of [
      ["merge_group", "false", "success", 0], ["merge_group", "false", "skipped", 1], ["merge_group", "false", "failure", 1],
      ["merge_group", "false", "cancelled", 1], ["push", "false", "skipped", 1], ["pull_request", "false", "skipped", 1],
      ["workflow_dispatch", "true", "skipped", 1], ["workflow_dispatch", "false", "skipped", 0],
      ["workflow_dispatch", "false", "failure", 1],
    ]) {
      const check = spawnSync("bash", ["-e", "-c", aggregate.run], {
        env: {...environment, EVENT_NAME: event, FULL: full, COVERAGE_RESULT: "success", [variable]: result}, encoding: "utf8",
      });
      assert.equal(check.status, expected, `${event} full=${full} ${job}=${result}: ${check.stderr}`);
    }
  }
});

test("the app-shell journeys run once, in the merge queue's visual lane", () => {
  assert.doesNotMatch(workflow("flutter-ci.yml"), /test_app_shell_integration/u);
  const job = jobBlock(workflow("visual-integration-ci.yml"), "headless-journeys");
  assert.match(job, /runs-on: ubuntu-latest/u);
  assert.match(job, /run: bash tool\/test_app_shell_integration\.sh/u);
  assert.doesNotMatch(job, /\n    if:|continue-on-error/u);
});

test("Catch UI package source and test changes select the owning Flutter lane", () => {
  for (const changedPath of [
    "packages/catch_ui/lib/src/foundations/catch_theme.dart",
    "packages/catch_ui/test/foundations/foundations_test.dart",
    "packages/catch_ui/test/components/field_section_contract_test.dart",
    "packages/catch_ui/test/forms/new_contract_test.dart",
  ]) {
    for (const mode of ["pr", "merge_group", "nightly"]) {
      const plan = planAffected({graph, changedPaths: [changedPath], mode});
      assert.equal(plan.complete, true, `${mode}: ${changedPath}`);
      assert.ok(plan.operations.ciTargets.includes("flutter"), `${mode}: ${changedPath}`);
    }
  }
});

test("Flutter new-widget gate consumes the planner's exact reachable base", () => {
  const ci = workflow("ci.yml");
  const flutter = workflow("flutter-ci.yml");
  assert.match(
    flutter,
    /workflow_call:\s*\n\s+inputs:\s*\n\s+base_sha:\s*\n\s+required: true\s*\n\s+type: string/u,
  );
  assert.match(
    ci,
    /flutter:\s*\n[\s\S]*?uses: \.\/\.github\/workflows\/flutter-ci\.yml\s*\n\s+with:\s*\n\s+base_sha: \$\{\{ needs\.plan\.outputs\.base_sha \}\}/u,
  );

  const gate = namedStep(flutter, "New widget inventory gate");
  assert.match(gate, /BASE_SHA: \$\{\{ inputs\.base_sha \}\}/u);
  assert.match(gate, /git cat-file -e "\$\{BASE_SHA\}\^\{commit\}"/u);
  assert.match(
    gate,
    /git merge-base --is-ancestor "\$BASE_SHA" "\$GITHUB_SHA"/u,
  );
  assert.match(
    gate,
    /check_new_widget_inventory\.mjs[\s\S]*--base "\$BASE_SHA"[\s\S]*--check[\s\S]*--no-write/u,
  );

  const checkout = flutter.slice(0, flutter.indexOf("      - id: toolchain"));
  assert.match(checkout, /actions\/checkout@[0-9a-f]{40} # v6[.0-9]*\s*\n\s+with:\s*\n\s+fetch-depth: 0/u);
});

test("composed AsyncValue reads gate blocks in Flutter CI and owns its sources", () => {
  const flutter = workflow("flutter-ci.yml");
  const gate = namedStep(flutter, "No raw AsyncValue reads while composing a screen");
  assert.match(
    gate,
    /dart run tool\/architecture\/check_async_value_reads\.dart --check/u,
  );
  assert.doesNotMatch(gate, /continue-on-error/u);

  const tool = toolsManifest.tools.find(({id}) => id === "audit:async-value-reads");
  assert.ok(tool, "missing audit:async-value-reads manifest entry");
  for (const authority of [
    "test/tool/async_value_reads_test.dart",
    "apps/host/lib/**",
    "apps/consumer/lib/**",
    "packages/*/lib/**",
  ]) {
    assert.ok(tool.impactPaths.includes(authority), `async reads gate does not own ${authority}`);
  }
});

test("resolved composition gate owns its authorities and both split suites", () => {
  const flutter = workflow("flutter-ci.yml");
  const gate = namedStep(flutter, "Catch UI resolved composition contracts");
  assert.match(
    gate,
    /dart run tool\/architecture\/check_ui_composition_contracts\.dart --check/u,
  );

  const tool = toolsManifest.tools.find(
    ({id}) => id === "architecture:ui-composition-contracts",
  );
  assert.ok(tool, "missing architecture:ui-composition-contracts manifest entry");
  for (const authority of [
    "test/tool/ui_composition_contracts_test.dart",
    "test/tool/ui_composition_ownership_test.dart",
    "design/screens/catch.screens.json",
    "design/screens/registry/**",
    "design/screens/catch.screens.schema.json",
    "design/screens/screen_coverage.json",
    "tool/ui_capture/check_route_inventory.mjs",
    "tool/design/screen_top_bar_contracts.json",
    "tool/design/screen_top_bar_contracts/**",
    "tool/design/lib/screen_registries.mjs",
    "apps/consumer/lib/routing/consumer_router.dart",
    "apps/host/lib/routing/host_router.dart",
    "packages/catch_pages/lib/**",
    "packages/catch_*/lib/parts/**",
    "apps/host/lib/**",
    "apps/consumer/lib/**",
  ]) {
    assert.ok(
      tool.impactPaths.includes(authority),
      `composition gate does not own ${authority}`,
    );
  }

  const suites = [
    "test/tool/ui_composition_contracts_test.dart",
    "test/tool/ui_composition_ownership_test.dart",
  ];
  const formatCheck = tool.checks.find((check) =>
    check.startsWith("dart format"),
  );
  assert.ok(formatCheck, "composition gate is missing its format check");
  for (const suite of suites) {
    assert.ok(formatCheck.includes(suite), `format check omits ${suite}`);
    assert.ok(
      tool.checks.includes(`dart test ${suite}`),
      `test check omits ${suite}`,
    );
  }
});

test("Flutter l10n gate derives JSON live and uploads ephemeral evidence", () => {
  const flutter = workflow("flutter-ci.yml");
  const scan = namedStep(
    flutter,
    "Localization catalog and getter usage",
  );
  assert.equal(
    [...flutter.matchAll(/check_l10n_key_usage\.mjs/gu)].length,
    1,
  );
  assert.match(scan, /mkdir -p build\/ci/u);
  assert.match(
    scan,
    /node tool\/copy\/check_l10n_key_usage\.mjs --check --json > build\/ci\/l10n-key-usage\.json/u,
  );
  assert.match(
    scan,
    /jq '\{summary: \.inventory\.summary\}' build\/ci\/l10n-key-usage\.json/u,
  );
  assert.doesNotMatch(
    flutter,
    /--check-inventory|--write-inventory|docs\/audit_registry\/l10n_key_usage\.json/u,
  );

  const upload = namedStep(
    flutter,
    "Upload localization key-usage evidence",
  );
  assert.match(upload, /if: always\(\)/u);
  assert.match(upload, /uses: actions\/upload-artifact@[0-9a-f]{40} # v7/u);
  assert.match(
    upload,
    /name: l10n-key-usage-\$\{\{ github\.sha \}\}/u,
  );
  assert.match(upload, /path: build\/ci\/l10n-key-usage\.json/u);
  assert.match(upload, /if-no-files-found: error/u);
  assert.match(upload, /retention-days: 14/u);
});

test("retired UI wrapper names have no live guidance consumers", () => {
  const guidancePaths = repositorySnapshot.listFiles().filter((relativePath) =>
    relativePath === "AGENTS.md" ||
    relativePath === "tool/README.md" ||
    (relativePath.startsWith("docs/") && relativePath.endsWith(".md"))
  );
  const sources = repositorySnapshot.readTexts(guidancePaths, {required: true});
  const offenders = [];
  for (const relativePath of guidancePaths) {
    const source = sources.get(relativePath);
    for (const retired of retiredUiWrapperNames) {
      if (source.includes(retired)) offenders.push(`${relativePath}: ${retired}`);
    }
  }
  assert.deepEqual(offenders, []);
});

test("retired derived audit artifacts stay out of live authorities", () => {
  for (const relativePath of retiredDerivedAuditPaths) {
    assert.equal(repositorySnapshot.exists(relativePath), false, relativePath);
  }
  const sources = repositorySnapshot.readTexts(livePolicyAuthorityPaths, {
    required: true,
  });
  const offenders = [];
  for (const relativePath of livePolicyAuthorityPaths) {
    const source = sources.get(relativePath);
    for (const retiredPath of retiredDerivedAuditPaths) {
      const retiredName = retiredPath.split("/").at(-1);
      if (source.includes(retiredName)) {
        offenders.push(`${relativePath}: ${retiredName}`);
      }
    }
  }
  assert.deepEqual(offenders, []);
});

test("retired provider graph snapshots stay absent from live authorities", () => {
  for (const relativePath of retiredProviderGraphPaths) {
    assert.equal(repositorySnapshot.exists(relativePath), false, relativePath);
  }
  const sources = repositorySnapshot.readTexts(livePolicyAuthorityPaths, {
    required: true,
  });
  const offenders = [];
  for (const relativePath of livePolicyAuthorityPaths) {
    const source = sources.get(relativePath);
    if (source.includes("docs/generated/provider_graph")) {
      offenders.push(relativePath);
    }
  }
  assert.deepEqual(offenders, []);
});

test("retired React graph snapshots stay absent while the live CI gate remains", () => {
  for (const relativePath of retiredReactDependencyGraphPaths) {
    assert.equal(repositorySnapshot.exists(relativePath), false, relativePath);
  }
  const sources = repositorySnapshot.readTexts(
    liveReactDependencyGraphAuthorityPaths,
    {required: true},
  );
  const offenders = [];
  for (const relativePath of liveReactDependencyGraphAuthorityPaths) {
    const source = sources.get(relativePath);
    if (source.includes("docs/generated/react_dependency_graph")) {
      offenders.push(relativePath);
    }
  }
  assert.deepEqual(offenders, []);
  assert.match(
    workflow("react-surface-validation.yml"),
    /node tool\/web\/react_dependency_graph\.mjs --check/u,
  );
});

test("required CI consumes every bounded Harness v2 target", () => {
  const ci = workflow("ci.yml");
  assert.match(ci, /^    name: Required CI$/m);
  assert.match(ci, /node tool\/harness\.mjs plan/);
  assert.doesNotMatch(ci, new RegExp(`${retiredPlanner}|harness\\.mjs shadow`));
  for (const target of graph.targets) {
    assert.match(ci, new RegExp(`steps\\.plan\\.outputs\\.${target}`));
  }
  assert.match(ci, /docs-policy:/);
  assert.match(ci.slice(ci.indexOf("\n  required:\n")), /^      - docs-policy$/mu);
  assert.match(ci, /docs_checkout: \$\{\{ steps\.plan\.outputs\.docs_checkout \}\}/);
  assert.match(ci, /base_sha: \$\{\{ needs\.plan\.outputs\.base_sha \}\}/);
  assert.match(ci, /mode: \$\{\{ needs\.plan\.outputs\.mode \}\}/);
  assert.match(ci, /full: \$\{\{ needs\.plan\.outputs\.full == 'true' \}\}/);
});

test("planner and ordinary docs consume the graph-owned checkout closure", () => {
  const ci = workflow("ci.yml");
  const planner = namedStep(ci, "Checkout planner closure");
  assert.deepEqual(literalSparsePaths(planner), graph.ciCheckout.planner.paths);
  assert.match(
    planner,
    new RegExp(`timeout-minutes: ${graph.ciCheckout.planner.timeoutMinutes}`),
  );
  assert.match(
    planner,
    new RegExp(`fetch-depth: ${graph.ciCheckout.planner.fetchDepth}`),
  );
  assert.match(
    planner,
    new RegExp(`sparse-checkout-cone-mode: ${graph.ciCheckout.planner.coneMode}`),
  );

  const decode = namedStep(ci, "Decode graph-projected docs checkout");
  assert.match(decode, /DOCS_CHECKOUT: \$\{\{ needs\.plan\.outputs\.docs_checkout \}\}/);
  assert.match(decode, /fromJSON\(needs\.plan\.outputs\.docs_checkout\)\.mode == 'sparse'/);

  const ordinaryDocs = namedStep(ci, "Checkout ordinary-doc closure");
  assert.match(ordinaryDocs, /steps\.docs-checkout\.outcome == 'success'/);
  assert.match(ordinaryDocs, /steps\.docs-checkout\.outputs\.fetch_depth/);
  assert.match(ordinaryDocs, /timeout-minutes: 10/u);
  assert.doesNotMatch(ordinaryDocs, /^\s+(?:sparse-checkout(?:-cone-mode)?|filter):/mu);
  assert.equal(graph.ciCheckout.targetOverrides.docs.fetchDepth, 0);
  const prepare = namedStep(ci, "Apply ordinary-doc working-tree closure");
  assert.match(prepare, /steps\.docs-checkout\.outcome == 'success'/u);
  assert.match(prepare, /DOCS_CHECKOUT_PATHS: \$\{\{ steps\.docs-checkout\.outputs\.paths \}\}/u);
  assert.match(prepare, /DOCS_CHECKOUT_CONE_MODE: \$\{\{ steps\.docs-checkout\.outputs\.cone_mode \}\}/u);
  assert.match(prepare, /git sparse-checkout set "\$cone_flag" --stdin/u);
  const order = [ordinaryDocs, prepare,
    namedStep(ci, "Check source-owned document metadata")].map((step) => ci.indexOf(step));
  assert.deepEqual(order, [...order].sort((a, b) => a - b));

  const fullPolicy = namedStep(ci, "Checkout full policy closure");
  assert.match(fullPolicy, /needs\.plan\.outputs\.policy_docs == 'true'/);
  assert.match(fullPolicy, /fromJSON\(needs\.plan\.outputs\.docs_checkout\)\.mode == 'full'/);
  assert.match(fullPolicy, /timeout-minutes: 10/u);
  assert.doesNotMatch(fullPolicy, /sparse-checkout/);
  assert.match(
    fullPolicy,
    new RegExp(`fetch-depth: ${graph.ciCheckout.default.fetchDepth}`),
  );
});

for (const filtered of [true, false]) {
  test(`ordinary-doc ${filtered ? "partial" : "complete"} objects keep metadata reads offline`, (t) => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-doc-checkout-"));
    t.after(() => fs.rmSync(root, {recursive: true, force: true}));
    const source = path.join(root, "source");
    const checkout = path.join(root, "checkout");
    const receipt = path.join(root, "remote-invoked");
    const env = {...process.env, GIT_CONFIG_GLOBAL: os.devNull,
      GIT_CONFIG_NOSYSTEM: "1", GIT_TERMINAL_PROMPT: "0",
      GIT_AUTHOR_NAME: "Fixture", GIT_AUTHOR_EMAIL: "fixture@example.invalid",
      GIT_COMMITTER_NAME: "Fixture", GIT_COMMITTER_EMAIL: "fixture@example.invalid",
      PATH: `${root}${path.delimiter}${process.env.PATH}`, CATCH_DOC_TEST_RECEIPT: receipt};
    const git = (cwd, args) => {
      const result = spawnSync("git", args, {cwd, env, encoding: "utf8", timeout: 10000});
      assert.equal(result.status, 0, result.stderr);
      return result.stdout.trim();
    };
    const write = (relative, content) => {
      const file = path.join(source, relative);
      fs.mkdirSync(path.dirname(file), {recursive: true});
      fs.writeFileSync(file, content);
    };
    // The base predates the removal of hand-kept version and updated fields.
    const legacy = "version: 1.0.0\nupdated: 2026-10-17\n";
    const doc = (id, extra = "", body = id) =>
      `---\ndoc_id: ${id}\n${extra}owner: fixture\nstatus: active\n---\n\n# ${body}\n`;
    fs.mkdirSync(source);
    git(source, ["init", "-q"]);
    git(source, ["config", "core.hooksPath", os.devNull]);
    git(source, ["config", "commit.gpgSign", "false"]);
    git(source, ["config", "uploadpack.allowFilter", "true"]);
    write("tool/docs/check_doc_metadata.mjs", repositorySnapshot.readText(
      "tool/docs/check_doc_metadata.mjs", {required: true}));
    write("AGENTS.md", doc("agents_fixture"));
    write("docs/current.md", doc("current_fixture", legacy));
    write("docs/old-name.md", doc("renamed_fixture", legacy));
    write("docs/base-only.md", doc("deleted_fixture", legacy));
    git(source, ["add", "."]);
    git(source, ["commit", "-qm", "base"]);
    const base = git(source, ["rev-parse", "HEAD"]);
    write("docs/current.md", doc("current_fixture"));
    fs.renameSync(path.join(source, "docs/old-name.md"), path.join(source, "docs/new-name.md"));
    write("docs/new-name.md", doc("renamed_fixture"));
    fs.unlinkSync(path.join(source, "docs/base-only.md"));
    git(source, ["add", "-A"]);
    git(source, ["commit", "-qm", "current"]);
    const head = git(source, ["rev-parse", "HEAD"]);
    write("docs/current.md", doc("swapped_fixture", "", "current_fixture"));
    git(source, ["add", "docs/current.md"]);
    git(source, ["commit", "-qm", "invalid identity swap"]);
    const invalid = git(source, ["rev-parse", "HEAD"]);
    const blobs = ["HEAD:AGENTS.md", `${head}:docs/current.md`,
      `${base}:docs/current.md`, `${base}:docs/base-only.md`, `${base}:docs/old-name.md`]
      .map((ref) => git(source, ["rev-parse", ref]));
    const clone = ["clone", "--no-checkout", ...(filtered ? ["--filter=blob:none"] : []),
      new URL(`file://${source}`).href, checkout];
    git(root, clone);
    const prepare = extractSteps(workflow("ci.yml")).find(
      (step) => step.name === "Apply ordinary-doc working-tree closure");
    assert.ok(prepare?.run);
    // Old checkout sparsified before materialization. The corrected ordinary
    // checkout fetches complete objects and only then narrows its working tree.
    if (!filtered) git(checkout, ["checkout", "--detach", head]);
    const prepared = spawnSync("bash", ["-e", "-c", prepare.run], {
      cwd: checkout, encoding: "utf8", env: {...env,
        DOCS_CHECKOUT_PATHS: graph.ciCheckout.targetOverrides.docs.paths.join("\n"),
        DOCS_CHECKOUT_CONE_MODE: String(graph.ciCheckout.targetOverrides.docs.coneMode)},
    });
    assert.equal(prepared.status, 0, prepared.stderr);
    if (filtered) git(checkout, ["checkout", "--detach", head]);
    fs.writeFileSync(path.join(root, "git-remote-denydocs"),
      '#!/bin/sh\nprintf invoked > "$CATCH_DOC_TEST_RECEIPT"\nexit 1\n', {mode: 0o755});
    git(checkout, ["remote", "set-url", "origin", "denydocs::fixture"]);
    for (const blob of blobs) {
      const exists = spawnSync("git", ["cat-file", "-e", blob], {
        cwd: checkout, env: {...env, GIT_NO_LAZY_FETCH: "1"}, encoding: "utf8"});
      assert.equal(exists.status === 0, !filtered, blob);
    }
    const preserved = [".git/index", ".git/config", ".git/HEAD", "tool/docs/check_doc_metadata.mjs"];
    const before = preserved.map((relative) => fs.readFileSync(path.join(checkout, relative)));
    const run = (...extra) => spawnSync(process.execPath,
      ["tool/docs/check_doc_metadata.mjs", "--base", base, "--json", ...extra],
      {cwd: checkout, env, encoding: "utf8", timeout: 10000});
    const result = run();
    assert.equal(result.status, filtered ? 1 : 0, result.stderr);
    if (filtered) {
      // Both outcomes mean "object unavailable offline". Some Git builds
      // report the absent blob directly; others (Git 2.43, as shipped by
      // Ubuntu 24.04 and cloud agent sessions) die in the promisor path
      // after refusing the lazy fetch. The refusal only counts when Git
      // also says lazy fetching was disabled, and the receipt assertion
      // below still proves the remote was never invoked.
      const missingObject = /bad object|unable to read|missing|invalid object/u;
      const refusedLazyFetch =
        /lazy fetching disabled[\s\S]*could not fetch [0-9a-f]{40,64} from promisor remote/u;
      assert.ok(missingObject.test(result.stderr) || refusedLazyFetch.test(result.stderr),
        `expected an offline missing-object failure, got:\n${result.stderr}`);
    } else {
      const report = JSON.parse(result.stdout);
      assert.equal(report.pass, true);
      assert.ok(report.deletions.some((row) => row.id === "deleted_fixture"));
      const bad = run("--ref", invalid);
      assert.equal(bad.status, 1, bad.stderr);
      assert.ok(JSON.parse(bad.stdout).findings.some((row) => row.kind === "doc-id-changed"));
    }
    assert.equal(fs.existsSync(receipt), false, "scanner must never invoke the remote");
    for (const [index, relative] of preserved.entries()) {
      assert.deepEqual(fs.readFileSync(path.join(checkout, relative)), before[index], relative);
    }
    assert.equal(fs.existsSync(path.join(checkout, "AGENTS.md")), false);
    assert.equal(fs.existsSync(path.join(checkout, "docs")), false);
  });
}

test("policy-only CI wiring has one Harness owner with its required dependencies", () => {
  const ci = workflow("ci.yml");
  const policy = ci.slice(ci.indexOf("  docs-policy:"), ci.indexOf("  app-builds:"));
  const condition = "if: ${{ needs.plan.outputs.policy_docs == 'true' && needs.plan.outputs.tools != 'true' }}";
  const names = ["Load Harness toolchain", "Set up Harness Node.js",
    "Install Harness test dependencies", "Validate CI wiring in the policy lane"];
  const steps = names.map((name) => namedStep(policy, name));
  for (const step of steps) assert.ok(step.includes(condition), step);
  assert.match(steps[0], /id: policy-toolchain/u);
  assert.match(steps[0], /uses: \.\/\.github\/actions\/load-toolchain/u);
  assert.match(steps[1], /uses: actions\/setup-node@[0-9a-f]{40} # v6/u);
  assert.ok(steps[1].includes("node-version: ${{ steps.policy-toolchain.outputs.node-version }}"));
  assert.match(steps[2], /run: npm ci --ignore-scripts --workspaces=false/u);
  assert.match(steps[3], /run: node tool\/run\.mjs check agent:harness-v2/u);
  const order = ["Checkout full policy closure", ...names].map((name) => policy.indexOf(namedStep(policy, name)));
  assert.deepEqual(order, [...order].sort((a, b) => a - b));

  for (const file of ["firestore-rules-ci.yml", "contracts-ci.yml", "functions-ci.yml",
    "operations-ci.yml", "flutter-ci.yml", "visual-integration-ci.yml"]) {
    const changedPaths = [`.github/workflows/${file}`];
    const standalone = planAffected({changedPaths, graph, mode: "pr"});
    assert.ok(standalone.operations.ciTargets.includes("policy_docs"), file);
    assert.equal(standalone.operations.ciTargets.includes("tools"), false, file);
    assert.ok(standalone.operations.checkIds.includes("agent:harness-v2"), file);
    changedPaths.push("tool/design/check_platform_token_coverage.mjs");
    const mixed = planAffected({changedPaths, graph, mode: "pr"});
    assert.ok(mixed.operations.ciTargets.includes("tools"), file);
    const tools = planAffectedToolChecks({changedPaths, manifest: toolsManifest,
      componentGraph: graph, mode: "pr"});
    assert.equal(tools.mode, "affected", file);
    assert.ok(tools.toolIds.includes("agent:harness-v2"), file);
    assert.ok(tools.setupRequirements.includes("root-npm"), file);
  }
  const docs = planAffected({changedPaths: ["docs/example.md"], graph, mode: "pr"});
  assert.deepEqual(docs.operations.ciTargets, ["docs"]);
});

test("planner reports Audience documentation impact before target fanout", () => {
  const ci = workflow("ci.yml");
  const report = namedStep(ci, "Report Audience documentation impact");
  assert.match(report, /BASE_SHA: \$\{\{ steps\.plan\.outputs\.base_sha \}\}/u);
  assert.match(report, /node tool\/design\/build_host_feature_responsibilities\.mjs\s*\\\n\s*--affected audience --base "\$BASE_SHA" --json/u);
  assert.match(report, /> build\/ci\/audience-doc-impact\.json/u);
  assert.match(report, /\$GITHUB_STEP_SUMMARY/u);
  // Source-only changes must receive advice even when the docs target is off.
  assert.doesNotMatch(report, /^\s+if:/mu);
  assert.ok(ci.indexOf(report) < ci.indexOf("\n  tools:"));
  const evidence = namedStep(ci, "Upload planner evidence");
  // Backend and mobile consumers require a one-file delivery plan archive.
  assert.match(evidence, /^\s+path: build\/ci\/impact-plan\.json$/mu);
  assert.doesNotMatch(evidence, /audience-doc-impact/u);
  assert.match(evidence, /retention-days: [1-9][0-9]*/u);
  const advice = namedStep(ci, "Upload Audience documentation advice");
  assert.match(advice, /name: audience-doc-impact-/u);
  assert.match(advice, /^\s+path: build\/ci\/audience-doc-impact\.json$/mu);
  assert.match(advice, /retention-days: 7/u);
  assert.doesNotMatch(advice, /harness-plan-/u);
});

test("planner sparse checkout contains its recursive local module closure", () => {
  const declared = new Set(
    graph.ciCheckout.planner.paths.map((entry) => entry.replace(/^\//u, "")),
  );
  const pending = [
    "tool/harness.mjs",
    "tool/harness/verify_local.mjs",
    "tool/run.mjs",
    "tool/design/build_host_feature_responsibilities.mjs",
  ];
  const visited = new Set();
  while (pending.length > 0) {
    const modulePath = pending.pop();
    if (visited.has(modulePath)) continue;
    visited.add(modulePath);
    const source = repositorySnapshot.readText(modulePath, {required: true});
    for (const specifier of localModuleImports(source)) {
      let importedPath = path.posix.normalize(
        path.posix.join(path.posix.dirname(modulePath), specifier),
      );
      if (path.posix.extname(importedPath) === "") importedPath += ".mjs";
      assert.ok(
        declared.has(importedPath),
        `${modulePath} imports ${importedPath}, which is absent from ciCheckout.planner.paths`,
      );
      if (importedPath.endsWith(".mjs")) pending.push(importedPath);
    }
  }
});

test("tools fanout selects exactly one affected or full execution path", () => {
  const tools = workflow("tools-ci.yml");
  assert.match(tools, /base_sha:\s*\n\s+required: true\s*\n\s+type: string/);
  assert.match(tools, /mode:\s*\n\s+required: true\s*\n\s+type: string/);
  assert.match(tools, /full:\s*\n\s+required: true\s*\n\s+type: boolean/);
  assert.match(tools, /node tool\/run\.mjs affected-tools/);
  assert.match(tools, /--mode "\$MODE"/);
  assert.match(
    tools,
    /needs\.preflight\.outputs\.tool_mode == 'affected'/,
  );
  assert.match(
    tools,
    /needs\.preflight\.outputs\.tool_mode == 'full'/,
  );
  assert.match(
    tools,
    /- affected-tools\s*\n\s+- fast-gates\s*\n\s+- tool-buckets/,
  );
  assert.match(
    tools,
    /Exactly one affected or full tool execution path must succeed/,
  );
  assert.match(
    tools,
    /strategy:\s*\n\s+fail-fast:\s+false\s*\n\s+matrix:/,
  );
  // The full matrix runs computed, time-balanced buckets (tool/ci/tool_buckets.mjs).
  for (let bucket = 1; bucket <= 6; bucket += 1) {
    assert.match(tools, new RegExp(`- \\{name: bucket-${bucket}, bucket: ${bucket}\\}`));
  }
  assert.match(tools, /node tool\/ci\/tool_buckets\.mjs ids --bucket "\$BUCKET"/u);
  assert.match(tools, /node tool\/run\.mjs check "\$\{tool_ids\[@\]\}" "\$\{shared_flags\[@\]\}"/u);
  assert.doesNotMatch(tools, /--category "\$category"/u);
});

test("full tool buckets install only the setup their computed tools need", () => {
  const tools = workflow("tools-ci.yml");
  const buckets = tools.match(/  tool-buckets:\n(?<body>[\s\S]*?)\n  tools:/u)?.groups?.body;
  assert.ok(buckets, "tool-buckets job must remain present");
  const resolve = buckets.indexOf("name: Resolve this bucket's tools");
  assert.ok(resolve > buckets.indexOf("uses: actions/setup-node@"), "the pinned Node resolves the bucket");
  for (const [marker, requirement] of [
    ["uses: ./.github/actions/setup-flutter", "flutter"],
    ["name: Install scanner dependencies", "ripgrep"],
    ["name: Resolve Flutter and standalone Dart tool dependencies", "flutter-pub"],
    ["- run: npm ci", "root-npm"],
    ["- run: npm --prefix functions ci", "functions-npm"],
    ["name: Install marketing design browser", "playwright"],
  ]) {
    const at = buckets.indexOf(marker);
    assert.ok(at > resolve, `${marker} follows the bucket resolution`);
    const step = buckets.slice(at, buckets.indexOf("\n\n", at));
    assert.ok(step.includes(`if: \${{ contains(fromJSON(steps.bucket.outputs.setup), '${requirement}') }}`), marker);
  }
  assert.match(buckets, /- uses: \.\/\.github\/actions\/generate-contracts-cached\n/u);
});

test("fast structural ratchets block dependency-heavy full tool buckets", () => {
  const tools = workflow("tools-ci.yml");
  const fastJob = tools.match(
    /  fast-gates:\n(?<body>[\s\S]*?)\n  tool-buckets:/u,
  )?.groups?.body;
  assert.ok(fastJob, "fast-gates job must remain present");
  assert.match(fastJob, /needs: preflight/u);
  assert.match(
    fastJob,
    /if: \$\{\{ needs\.preflight\.outputs\.producer_attempt == format\('\{0\}', github\.run_attempt\) && needs\.preflight\.outputs\.tool_mode == 'full' \}\}/u,
  );
  assert.match(fastJob, /timeout-minutes: 8/u);

  const checkout = namedStep(
    fastJob,
    "Checkout fast deterministic gate closure",
  );
  assert.deepEqual(literalSparsePaths(checkout), fastGateCheckoutClosure);
  assert.match(checkout, /timeout-minutes: 5/u);
  assert.match(checkout, /fetch-depth: 1/u);
  assert.match(checkout, /sparse-checkout-cone-mode: false/u);
  assert.match(fastJob, /uses: actions\/setup-node@[0-9a-f]{40} # v6/u);

  const ratchet = namedStep(
    fastJob,
    "Enforce Flutter test spec maintainability ratchet",
  );
  assert.match(
    ratchet,
    /node tool\/test\/check_flutter_test_size\.mjs --check/u,
  );
  assert.doesNotMatch(
    fastJob,
    /setup-flutter|flutter pub get|npm ci|playwright|apt-get/u,
  );

  const fullBuckets = tools.match(
    /  tool-buckets:\n(?<body>[\s\S]*?)\n  tools:/u,
  )?.groups?.body;
  assert.ok(fullBuckets, "tool-buckets job must remain present");
  assert.match(fullBuckets, /- preflight\s*\n\s+- fast-gates/u);
  assert.match(fullBuckets, /needs\.fast-gates\.result == 'success'/u);
  assert.match(fullBuckets, /timeout-minutes: 45/u);
  assert.match(fullBuckets,
    /if: \$\{\{ contains\(fromJSON\(steps\.bucket\.outputs\.setup\), 'playwright'\) \}\}\n\s+run: npx playwright install chromium/u);
  assert.doesNotMatch(fullBuckets, /playwright install --with-deps/u);
  assert.match(fullBuckets, /uses: \.\/\.github\/actions\/install-ripgrep/u);
  assert.doesNotMatch(fullBuckets, /apt-get/u);

  const resultJob = tools.match(/  tools:\n(?<body>[\s\S]*)$/u)?.groups?.body;
  assert.ok(resultJob, "tools result job must remain present");
  assert.match(resultJob, /FAST_GATES_RESULT/u);
  assert.match(
    resultJob,
    /AFFECTED_RESULT.*success.*FAST_GATES_RESULT.*skipped.*BUCKETS_RESULT.*skipped/u,
  );
  assert.match(
    resultJob,
    /AFFECTED_RESULT.*skipped.*FAST_GATES_RESULT.*success.*BUCKETS_RESULT.*success/u,
  );
});

test("Tools reuses only marketing builds and browser checks owned by the required same-run React lane", () => {
  const ci = workflow("ci.yml");
  const tools = workflow("tools-ci.yml");
  const react = workflow("react-surface-validation.yml");
  const toolJob = ci.match(/\n  tools:\n([\s\S]*?)\n  contracts:/u)?.[1];
  assert.ok(toolJob);
  assert.match(toolJob, /marketing_checks_in_react: \$\{\{ needs\.plan\.outputs\.marketing == 'true' \}\}/u);
  const marketingJob = ci.match(/\n  marketing:\n([\s\S]*?)\n  operations:/u)?.[1];
  assert.match(marketingJob, /if: \$\{\{ needs\.plan\.outputs\.producer_attempt == format\('\{0\}', github\.run_attempt\) && needs\.plan\.outputs\.marketing == 'true' && !needs\.plan\.outputs\.queue_verified_run \}\}/u);
  // Tools reads Marketing's same-run results, so both skip under the same queue proof.
  assert.match(toolJob, /!needs\.plan\.outputs\.queue_verified_run/u);
  assert.match(marketingJob, /uses: \.\/\.github\/workflows\/react-surface-validation.yml/u);
  assert.match(marketingJob, /surface: marketing/u);
  assert.doesNotMatch(marketingJob, /skip_deployable_build:/u);
  assert.match(react, /skip_deployable_build:[\s\S]*?default: false/u);
  const aggregate = ci.slice(ci.indexOf("\n  required:"));
  assert.match(aggregate, /- tools\n/u);
  assert.match(aggregate, /- marketing\n/u);
  assert.match(aggregate, /select\(\.value\.result != "success" and \.value\.result != "skipped" and/u);
  assert.doesNotMatch(marketingJob, /continue-on-error/u);
  assert.match(tools, /marketing_checks_in_react:\n\s+description:[^\n]+\n\s+required: false\n\s+type: boolean\n\s+default: false/u);
  assert.equal(tools.match(/MARKETING_CHECKS_IN_REACT: \$\{\{ inputs.marketing_checks_in_react \}\}/gu)?.length, 3);
  assert.match(namedStep(tools, "Check affected tools"), /--check "\$\{shared_flags\[@\]\}"/u);
  const bucket = namedStep(tools, "Check tool categories");
  assert.match(bucket, /mapfile -t tool_ids < "\$RUNNER_TEMP\/bucket-tools\.txt"/u);
  assert.match(bucket, /node tool\/run\.mjs check "\$\{tool_ids\[@\]\}" "\$\{shared_flags\[@\]\}"/u);
  assert.equal(bucket.match(/node tool\/run\.mjs check/gu)?.length, 1);
  for (const [name, command] of [
    ["Build marketing website", "npm run web:marketing:build"],
    ["Build marketing Storybook", "npm --workspace catch-marketing run build:storybook"],
    ["Run marketing Storybook accessibility gate", "npm --workspace catch-marketing run test:storybook:a11y"],
  ]) {
    const step = namedStep(react, name);
    assert.ok(step.includes(`run: ${command}`), name);
    assert.doesNotMatch(step, /continue-on-error/u);
  }
  assert.match(react, /update_visual_baselines:[\s\S]*?default: false/u);
  assert.match(namedStep(react, "Build marketing website"),
    /if: \$\{\{ inputs.surface == 'marketing' \}\}/u);
  assert.match(namedStep(react, "Build marketing Storybook"),
    /if: \$\{\{ inputs.surface == 'marketing' && \(github\.event_name != 'pull_request' \|\| inputs\.update_visual_baselines\) \}\}/u);
  // The admin visual report runs only in the CI nightly and reports pixel
  // changes without failing (owner decision, 23 Nov 2026). Render errors still
  // fail the step.
  const adminVisuals = namedStep(react, "Report admin visual changes");
  assert.ok(adminVisuals.includes("run: node tool/web/check_storybook_visuals.mjs --surface admin --report"));
  assert.match(adminVisuals, /id: admin-visual-check\n/u);
  assert.match(adminVisuals, /!inputs\.update_visual_baselines && inputs\.visual_report \}\}/u);
  assert.doesNotMatch(adminVisuals, /continue-on-error|--check/u);
  // Never in the merge queue or on a main push.
  assert.doesNotMatch(adminVisuals, /merge_group|!=/u);
  // The marketing and shared web UI visuals are a gate: a parallel job checks
  // each surface strictly in the merge queue (`browser_gates`) and on the
  // nightly, and its failure fails the marketing lane. A manual
  // baseline capture runs in the same job, over the same committed app
  // captures the check reads (validate imports freshly rendered ones).
  const visualsJob = react.slice(react.indexOf("\n  visuals:\n"));
  assert.notEqual(react.indexOf("\n  visuals:\n"), -1, "missing visuals job");
  const visualsCondition = "inputs.surface == 'marketing' && " +
    "(inputs.browser_gates || inputs.visual_report || inputs.update_visual_baselines)";
  assert.ok(visualsJob.includes(`    if: \${{ ${visualsCondition} }}\n`));
  assert.match(visualsJob, /    runs-on: ubuntu-24\.04\n/u);
  assert.match(visualsJob, /      fail-fast: false\n      matrix:\n        surface: \[website, webui\]\n/u);
  assert.doesNotMatch(visualsJob, /continue-on-error|--report|merge_group|import_hosted_captures/u);
  const visualCheck = namedStep(visualsJob, "Check ${{ matrix.surface }} visuals against the Linux baselines");
  assert.match(visualCheck, /id: visual-check\n\s+if: \$\{\{ !inputs\.update_visual_baselines \}\}\n/u);
  assert.match(visualCheck, /run: node tool\/web\/check_storybook_visuals\.mjs --surface "\$SURFACE"$/mu);
  const visualUpdate = namedStep(visualsJob, "Capture ${{ matrix.surface }} Linux baselines");
  assert.match(visualUpdate, /id: visual-update\n\s+if: \$\{\{ inputs\.update_visual_baselines \}\}\n/u);
  assert.match(visualUpdate, /run: node tool\/web\/check_storybook_visuals\.mjs --surface "\$SURFACE" --update$/mu);
  const baselineUpload = namedStep(visualsJob, "Upload ${{ matrix.surface }} Linux baselines");
  assert.ok(baselineUpload.includes("if: ${{ steps.visual-update.outcome == 'success' }}"));
  assert.ok(baselineUpload.includes("path: design/visual_baselines/${{ matrix.surface }}/linux"));
  assert.doesNotMatch(react, /--surface (?:website|webui) --update|marketing-visual-update/u);
  assert.ok(namedStep(visualsJob, "Build marketing Storybook").includes("run: npm --workspace catch-marketing run build:storybook"));
  assert.ok(namedStep(visualsJob, "Upload ${{ matrix.surface }} visual diagnostics")
    .includes("if: ${{ failure() && steps.visual-check.outcome == 'failure' }}"));
  assert.doesNotMatch(react, /--surface (?:website|webui) --report/u);
  const runsVisuals = (event, inputs) => vm.runInNewContext(
    visualsCondition.replaceAll("==", "===").replaceAll("github.event_name", "event"), {event, inputs});
  assert.equal(runsVisuals("merge_group", {surface: "marketing", browser_gates: true}), true);
  assert.equal(runsVisuals("workflow_dispatch", {surface: "marketing", visual_report: true}), true);
  assert.equal(Boolean(runsVisuals("workflow_dispatch", {surface: "marketing"})), false);
  // ci.yml asks for both surfaces' browser gates wherever main depends on them.
  assert.equal(ci.match(/^      browser_gates: \$\{\{ github\.event_name == 'merge_group' \|\| github\.event_name == 'push' \}\}$/gmu)?.length, 2);
  assert.equal(runsVisuals("merge_group", {surface: "admin", browser_gates: true}), false);
  assert.equal(runsVisuals("workflow_dispatch", {surface: "marketing", update_visual_baselines: true}), true);
  assert.equal(Boolean(runsVisuals("workflow_dispatch", {surface: "admin", update_visual_baselines: true})), false);
  assert.match(react, /visual_report:\n\s+description:[^\n]+\n\s+required: false\n\s+type: boolean\n\s+default: false/u);
  // CI asks for the reports on its nightly, which ci-nightly.yml dispatches
  // with `nightly` (26 Nov 2026), and on a full dispatch, as the Scheduled run
  // watchdog's backfill of a missed night. The website deploy workflows never pass it.
  const nightly = "github.event_name == 'workflow_dispatch' && (inputs.nightly || inputs.full)";
  for (const surface of ["admin", "marketing", "tools"]) {
    const call = ci.slice(ci.indexOf(`\n  ${surface}:\n`) + 1).split(/\n  [a-z-]+:\n/u)[0];
    assert.ok(call.includes(`      visual_report: \${{ ${nightly} }}\n`), surface);
  }
  for (const file of ["marketing-website.yml", "admin-website.yml"]) {
    assert.doesNotMatch(workflow(file), /visual_report/u, file);
  }
  const runsReport = (event, inputs) => vm.runInNewContext(nightly.replaceAll("==", "===")
    .replaceAll("github.event_name", "event").replaceAll("inputs.", "inputs?."), {event, inputs});
  assert.equal(runsReport("workflow_dispatch", {nightly: true}), true);
  assert.equal(runsReport("workflow_dispatch", {full: true}), true);
  assert.equal(Boolean(runsReport("workflow_dispatch", {base_sha: "a".repeat(40)})), false);
  for (const event of ["push", "merge_group", "pull_request"]) assert.equal(runsReport(event, {}), false, event);
  assert.equal(Boolean(runsReport("workflow_dispatch", {nightly: false, full: false})), false, "a plain dispatch");
  // Tools defers the same report outside the nightly (#2426): every check shell
  // passes --defer-visual-report unless the caller set visual_report. On the
  // nightly the report then runs exactly once: in the React lane when the plan
  // selects marketing (Tools hands it over), otherwise in Tools itself.
  const toolsWorkflow = workflow("tools-ci.yml");
  assert.match(toolsWorkflow, /      visual_report:\n\s+description:[^\n]+\n\s+required: false\n\s+type: boolean\n\s+default: false/u);
  for (const name of ["Check affected tools", "Check tool categories"]) {
    const step = namedStep(toolsWorkflow, name);
    assert.match(step, /VISUAL_REPORT: \$\{\{ inputs\.visual_report \}\}/u, name);
    assert.match(step, /if \[\[ "\$\{VISUAL_REPORT:-\}" != "true" \]\]; then\n\s+shared_flags\+=\(--defer-visual-report\)/u, name);
  }
  const reportRuns = ({event, inputs, marketing}) => {
    const visualReport = Boolean(runsReport(event, inputs));
    return {react: visualReport && marketing, tools: visualReport && !marketing};
  };
  for (const [event, inputs] of [["workflow_dispatch", {nightly: true}], ["workflow_dispatch", {full: true}],
    ["merge_group", {}], ["pull_request", {}], ["push", {}]]) {
    for (const marketing of [true, false]) {
      const runs = reportRuns({event, inputs, marketing});
      const count = Number(runs.react) + Number(runs.tools);
      assert.equal(count, runsReport(event, inputs) ? 1 : 0, `${event} ${JSON.stringify(inputs)}, marketing ${marketing}`);
    }
  }
  assert.deepEqual(reportRuns({event: "workflow_dispatch", inputs: {full: false}, marketing: false}), {react: false, tools: false});
  // The accessibility gates render every story, so they keep a broken story out
  // of the queue: they run for their surface on every event, merge_group included.
  for (const [name, surface] of [["Run marketing Storybook accessibility gate", "marketing"],
    ["Run admin Storybook accessibility gate", "admin"]]) {
    assert.match(namedStep(react, name), new RegExp(`if: \\$\\{\\{ inputs\\.surface == '${surface}' \\}\\}\\n`, "u"), name);
  }
  assert.ok(namedStep(react, "Upload admin visual diagnostics").includes(
    "if: ${{ always() && (steps.admin-visual-check.outcome == 'failure' || " +
    "steps.admin-visual-check.outputs.has_changes == 'true') }}"));
  assert.match(namedStep(react, "Build admin Storybook"),
    /if: \$\{\{ inputs.surface == 'admin' && \(github\.event_name != 'pull_request' \|\| inputs\.update_visual_baselines\) \}\}/u);
  const rootScripts = repositorySnapshot.readJson("package.json", {required: true}).scripts;
  assert.equal(rootScripts["web:marketing:build"], "npm --workspace catch-marketing run build");
  const scripts = repositorySnapshot.readJson("website/package.json", {required: true}).scripts;
  assert.equal(scripts.build, "npm run typecheck && npm run build:next");
  assert.equal(scripts["build:next"], "next build --webpack");
  assert.ok(scripts.pretypecheck.includes("npm run test:next-policy"));
  assert.match(scripts.pretypecheck, /npm run check:organizer-listings && npm run check:routes && npm run check:components/u);
  assert.equal(scripts["test:visual"], "node ../tool/web/check_storybook_visuals.mjs --surface website --check && node ../tool/web/check_storybook_visuals.mjs --surface webui --check");
  assert.equal(scripts["test:storybook:a11y"], "STORYBOOK_DISABLE_TELEMETRY=1 vitest run --project=storybook");
  const registered = toolsManifest.tools.find((tool) => tool.id === "web:storybook-visuals");
  assert.ok(registered.checks.includes("npm --workspace catch-marketing run build:storybook && node tool/web/check_storybook_visuals.mjs --surface website --report"));
  const siteBuild = toolsManifest.tools.find((tool) => tool.id === "marketing:website-build");
  assert.deepEqual(siteBuild.checks, ["npm --prefix website run build"]);
  const storybookBuild = toolsManifest.tools.find((tool) => tool.id === "marketing:website-storybook");
  assert.deepEqual(storybookBuild.checks, [
    "npm --workspace catch-marketing run check:storybook-config",
    "npm --workspace catch-marketing run build:storybook",
  ]);
});

test("tools materialize only the closure required by each repository view", () => {
  const tools = workflow("tools-ci.yml");
  assert.doesNotMatch(tools, /\n\s+filter:/u);
  assert.doesNotMatch(tools, /^\s+- name: Validate tool manifest\s*$/mu);

  const preflight = namedStep(tools, "Checkout tool preflight closure");
  assert.deepEqual(literalSparsePaths(preflight), toolPreflightCheckoutClosure);
  assert.match(preflight, /timeout-minutes: 3/u);
  assert.match(preflight, /fetch-depth: 0/u);
  assert.match(preflight, /sparse-checkout-cone-mode: false/u);

  const affectedJob = tools.match(
    /  affected-tools:\n(?<body>[\s\S]*?)\n  tool-buckets:/u,
  )?.groups?.body;
  assert.ok(affectedJob, "affected-tools job must remain present");

  const indexCheckout = namedStep(
    affectedJob,
    "Checkout affected index closure",
  );
  assert.match(
    indexCheckout,
    /if: \$\{\{ needs\.preflight\.outputs\.repository_view == 'index' \}\}/u,
  );
  assert.deepEqual(
    literalSparsePaths(indexCheckout),
    affectedIndexCheckoutClosure,
  );
  assert.match(indexCheckout, /timeout-minutes: 3/u);
  assert.match(indexCheckout, /fetch-depth: 0/u);
  assert.match(indexCheckout, /sparse-checkout-cone-mode: false/u);

  const fullCheckout = namedStep(
    affectedJob,
    "Checkout full affected repository",
  );
  assert.match(
    fullCheckout,
    /if: \$\{\{ needs\.preflight\.outputs\.repository_view != 'index' \}\}/u,
  );
  assert.match(fullCheckout, /timeout-minutes: 15/u);
  assert.match(fullCheckout, /fetch-depth: 0/u);
  assert.doesNotMatch(fullCheckout, /sparse-checkout/u);

  const fullBuckets = tools.match(
    /  tool-buckets:\n(?<body>[\s\S]*?)\n  tools:/u,
  )?.groups?.body;
  assert.ok(fullBuckets, "tool-buckets job must remain present");
  assert.match(
    fullBuckets,
    /- uses: actions\/checkout@[0-9a-f]{40} # v6[.0-9]*\s+with:\s+fetch-depth: 0/u,
  );
  assert.doesNotMatch(fullBuckets, /sparse-checkout/u);
});

test("affected tools install only planner-declared setup requirements", () => {
  const tools = workflow("tools-ci.yml");
  assert.match(
    tools,
    /repository_view: \$\{\{ steps\.impact\.outputs\.repository_view \}\}/,
  );
  assert.match(
    tools,
    /setup_requirements: \$\{\{ steps\.impact\.outputs\.setup_requirements \}\}/,
  );
  const affectedJob = tools.match(
    /  affected-tools:\n(?<body>[\s\S]*?)\n  tool-buckets:/u,
  )?.groups?.body;
  assert.ok(affectedJob, "affected-tools job must remain present");
  assert.match(affectedJob, /- uses: actions\/setup-node@[0-9a-f]{40} # v6/u);
  assert.match(
    affectedJob,
    /cache: \$\{\{ \(contains\(fromJSON\(needs\.preflight\.outputs\.setup_requirements\), 'root-npm'\) \|\| contains\(fromJSON\(needs\.preflight\.outputs\.setup_requirements\), 'functions-npm'\)\) && 'npm' \|\| '' \}\}/u,
  );
  for (const [stepMarker, requirement] of [
    ["uses: ./.github/actions/setup-flutter", "flutter"],
    ["name: Install scanner dependencies", "ripgrep"],
    ["name: Resolve Flutter and standalone Dart tool dependencies", "flutter-pub"],
    ["run: npm ci", "root-npm"],
    ["run: npm --prefix functions ci", "functions-npm"],
    ["name: Install marketing design browser", "playwright"],
  ]) {
    const step = affectedJob.match(
      new RegExp(
        `      - ${escapeRegex(stepMarker)}(?<body>[\\s\\S]*?)(?=\\n      - |$)`,
        "u",
      ),
    )?.groups?.body;
    assert.ok(step != null, `${stepMarker} step must remain present`);
    assert.match(
      step,
      new RegExp(
        `if: \\$\\{\\{ contains\\(fromJSON\\(needs\\.preflight\\.outputs\\.setup_requirements\\), '${requirement}'\\) \\}\\}`,
        "u",
      ),
    );
  }
  assert.doesNotMatch(affectedJob, /playwright install --with-deps/u);
  assert.match(affectedJob, /uses: \.\/\.github\/actions\/install-ripgrep/u);
  assert.doesNotMatch(affectedJob, /apt-get/u);
  const pubSetup = affectedJob.match(
    /      - name: Resolve Flutter and standalone Dart tool dependencies(?<body>[\s\S]*?)(?=\n      - |$)/u,
  )?.groups?.body;
  assert.ok(pubSetup, "standalone Dart tool dependency setup must remain present");
  assert.match(pubSetup, /flutter pub get/u);
  assert.match(pubSetup, /dart pub get -C tool\/widget_dedupe/u);
});

function escapeRegex(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&");
}

test("every job that scans with ripgrep installs the one pinned release first", () => {
  const action = repositorySnapshot.readText(
    ".github/actions/install-ripgrep/action.yml",
    {required: true},
  );
  assert.match(action, /if command -v rg >\/dev\/null 2>&1/u);
  assert.match(action, /4cf9f2741e6c465ffdb7c26f38056a59e2a2544b51f7cc128ef28337eeae4d8e/u);
  assert.doesNotMatch(action, /apt-get/u);

  const install = "uses: ./.github/actions/install-ripgrep";
  for (const [source, scan] of [
    [workflow("app-build-matrix.yml"), "Fail-fast app structural gates"],
    [workflow("flutter-ci.yml"), "Widget cleanup remaining scanner ratchet"],
  ]) {
    const installAt = source.indexOf(install);
    assert.ok(installAt >= 0 && installAt < source.indexOf(`name: ${scan}`), scan);
  }
});

test("web smoke compiles dev roles without compiling production web", () => {
  const builds = workflow("app-build-matrix.yml");
  assert.match(builds, /inputs\.build_web \|\| inputs\.web_smoke/);
  assert.match(
    builds,
    /inputs\.build_web && contains\(fromJSON\(inputs\.app_roles\), 'consumer'\)/,
  );
  assert.match(
    builds,
    /inputs\.build_web && contains\(fromJSON\(inputs\.app_roles\), 'host'\)/,
  );
});

test("app builds fail fast on structure and fan iOS roles out in parallel", () => {
  const builds = workflow("app-build-matrix.yml");
  const roleValidation = namedStep(builds, "Validate requested app roles");
  assert.match(roleValidation, /length > 0/u);
  assert.match(roleValidation, /\. == "consumer" or \. == "host"/u);

  const structural = namedStep(builds, "Fail-fast app structural gates");
  for (const checkId of [
    "audit:context-map",
    "audit:imperative-pages-modal",
    "audit:mutation-error-surfaces",
    "audit:route-string-literals",
    "audit:route-view-switch",
    "audit:widget-cleanup",
  ]) {
    assert.match(structural, new RegExp(checkId, "u"));
  }
  assert.ok(
    builds.indexOf("Fail-fast app structural gates") <
      builds.indexOf("  ios:"),
  );

  const ios = builds.slice(builds.indexOf("\n  ios:\n"));
  assert.match(ios, /name: iOS \$\{\{ matrix\.role \}\} simulator build/u);
  assert.match(ios, /role: \$\{\{ fromJSON\(inputs\.app_roles\) \}\}/u);
  assert.match(ios, /if: \$\{\{ matrix\.role == 'consumer' \}\}/u);
  assert.match(ios, /if: \$\{\{ matrix\.role == 'host' \}\}/u);
  assert.doesNotMatch(ios, /contains\(fromJSON\(inputs\.app_roles\)/u);
});

test("Host iOS builds keep retired shell references out of strict wiring", () => {
  const builds = workflow("app-build-matrix.yml");
  const references = namedStep(
    builds,
    "Validate Host design reference manifest",
  );

  assert.match(references, /DP-HOST-HOME-004/u);
  assert.match(references, /Host Messaging/u);
  assert.match(references, /check_reference_screens\.mjs --check --summary/u);
  assert.doesNotMatch(references, /run_captures\.mjs/u);
  assert.doesNotMatch(references, /--compare|--strict/u);
  assert.doesNotMatch(references, /host_home_dashboard/u);
  assert.doesNotMatch(references, /host_home_events_list/u);
  assert.doesNotMatch(references, /host_inbox_queries/u);
  assert.doesNotMatch(references, /host_clubs_management/u);
});

test("mobile releases build and upload in one fastlane job without CI delivery authority", () => {
  for (const retired of ["mobile-internal-release.yml", "mobile-internal-promote.yml",
    "_mobile-platform-authority.yml"]) {
    assert.equal(fs.existsSync(new URL(`../../.github/workflows/${retired}`, import.meta.url)), false, retired);
  }
  const beta = workflow("mobile-beta.yml");
  assert.doesNotMatch(beta, /workflow_run:|ci-delivery-authority|harness-plan-|operations\.releaseTargets/u);
  assert.doesNotMatch(beta, new RegExp(`node tool/harness\\.mjs plan|${retiredPlanner}`));
  assert.match(beta, /bundle exec fastlane ios beta/u);
  assert.match(beta, /bundle exec fastlane android beta/u);
  assert.doesNotMatch(workflow("ci.yml"), /finalize-plan|package-firebase|harness-success/u);
});

test("reusable fanout workflows cannot cancel sibling lanes", () => {
  for (const name of [
    "app-build-matrix.yml",
    "flutter-ci.yml",
    "operations-ci.yml",
    "tools-ci.yml",
    "visual-integration-ci.yml",
  ]) {
    const source = workflow(name);
    assert.doesNotMatch(
      source,
      /^concurrency:\s*\n\s+group:.*github\.workflow/m,
      `${name} must inherit concurrency from the CI orchestrator`,
    );
  }
});


test("shared UI lint engine runs once only when the same Tools plan owns it", () => {
  const owned = (changedPaths, full = false) => toolsOwnUiLintSmoke({
    plan: planAffected({changedPaths, graph, full, mode: full ? "nightly" : "pr"}), manifest: toolsManifest, componentGraph: graph,
  });
  assert.equal(owned([".github/workflows/ci.yml"]), true);
  assert.equal(owned([], true), true);
  assert.equal(owned(["tool/check_catch_ui_lints.sh"]), true);
  assert.equal(owned(["lib/main.dart"]), false);
  assert.equal(owned(["tool/docs/check_doc_metadata.mjs"]), false);
  assert.throws(() => toolsOwnUiLintSmoke({plan: {complete: false}}), /incomplete/);
  const changedManifest = structuredClone(toolsManifest);
  changedManifest.tools.find((tool) => tool.id === "lint:catch-ui-plugin-smoke").checks = ["true"];
  assert.throws(() => toolsOwnUiLintSmoke({
    plan: planAffected({changedPaths: [], graph, full: true, mode: "nightly"}), manifest: changedManifest, componentGraph: graph,
  }), /no longer provides/);
  const ci = workflow("ci.yml");
  assert.match(ci, /toolsOwnUiLintSmoke\(\{/u);
  assert.match(ci, /ui_lint_smoke_in_tools: \$\{\{ needs.plan.outputs.tools_owns_ui_lint_smoke == 'true' \}\}/u);
  const flutter = workflow("flutter-ci.yml");
  assert.match(flutter, /ui_lint_smoke_in_tools:[\s\S]*?default: false/u);
});

test("identical registered checks execute once while preserving first-owner order", () => {
  assert.deepEqual(uniqueToolChecks([
    {id: "first", checks: ["node shared.mjs", "node one.mjs"]},
    {id: "second", checks: ["node shared.mjs", "node two.mjs", "node one.mjs"]},
  ]), [
    {toolId: "first", command: "node shared.mjs"},
    {toolId: "first", command: "node one.mjs"},
    {toolId: "second", command: "node two.mjs"},
  ]);
  assert.match(repositorySnapshot.readText("tool/run.mjs", {required: true}), /uniqueToolChecks\(compatible\)/u);
});

test("scheduled and manual CI resolve revision expressions before binding lane inputs", () => {
  const ci = workflow("ci.yml");
  const start = ci.indexOf('          if [[ -z "$base_sha"');
  const end = ci.indexOf("          mkdir -p build/ci", start);
  assert.ok(start >= 0 && end > start);
  const resolve = ci.slice(start, end).replace(/^          /gmu, "");
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-ci-base-"));
  const run = (command, args, env = {}) => spawnSync(command, args, {
    cwd: root, encoding: "utf8", env: {...process.env, ...env},
  });
  try {
    assert.equal(run("git", ["init", "--quiet"]).status, 0);
    for (let index = 0; index < 2; index++) {
      assert.equal(run("git", ["-c", "user.name=CI test", "-c", "user.email=ci@example.invalid", "commit", "--quiet", "--allow-empty", "-m", `fixture ${index}`]).status, 0);
    }
    const head = run("git", ["rev-parse", "HEAD"]).stdout.trim();
    const parent = run("git", ["rev-parse", "HEAD^"]).stdout.trim();
    for (const event of ["schedule", "workflow_dispatch"]) {
      const result = run("bash", ["-eu", "-c", resolve + '\nprintf "%s\\n" "$base_sha"'], {
        base_sha: `${head}^`, HEAD_SHA: head, event_mode: "nightly", EVENT_NAME: event,
      });
      assert.equal(result.status, 0, result.stderr);
      assert.equal(result.stdout.trim(), parent);
    }
    for (const invalid of ["", "0".repeat(40), "missing-commit", "--help"]) {
      assert.notEqual(run("bash", ["-eu", "-c", resolve], {
        base_sha: invalid, HEAD_SHA: head, event_mode: "nightly", EVENT_NAME: "schedule",
      }).status, 0);
    }
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});


test("every selective main consumer reads the exact committed validation window", () => {
  const ci = workflow("ci.yml");
  for (const job of ["tools", "flutter"]) {
    const start = ci.indexOf(`\n  ${job}:\n`);
    const end = ci.slice(start + 1).search(/\n  [a-z][a-z-]*:\n/u) + start + 1;
    const caller = ci.slice(start, end);
    assert.match(caller, /commit_window: \$\{\{ needs\.plan\.outputs\.commit_window == 'true' \}\}/u);
  }
  const tools = workflow("tools-ci.yml");
  for (const name of ["Resolve affected tool checks", "Check affected tools"]) {
    const step = tools.slice(tools.indexOf(`        name: ${name}`) >= 0 ?
      tools.indexOf(`        name: ${name}`) : tools.indexOf(`      - name: ${name}`));
    const body = step.slice(0, step.indexOf("\n      - "));
    assert.match(body, /SOURCE_SHA: \$\{\{ github\.sha \}\}/u);
    assert.match(body, /COMMIT_WINDOW: \$\{\{ inputs\.commit_window \|\| false \}\}/u);
    assert.match(body, /window_flag=\(--commit-window\)/u);
    assert.match(body, /--head "\$SOURCE_SHA"/u);
    assert.match(body, /"\$\{window_flag\[@\]\}"/u);
  }
  assert.match(namedStep(workflow("flutter-ci.yml"), "Select tests from committed dependency closures"),
    /--commit-window "\$COMMIT_WINDOW"/u);
});

test("every ready PR validates in parallel and main runs are never cancelled once started", () => {
  const ci = workflow("ci.yml");
  assert.match(ci, /^  merge_group:$/mu);
  assert.match(ci, /github\.event_name == 'pull_request' && github\.event\.pull_request\.number/u);
  assert.match(ci, /github\.event_name == 'push' && github\.ref/u);
  // A newer merge never cancels a main run that has started; it replaces only
  // the pending one, whose commits the replacing run plans from.
  assert.match(ci, /^  cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \}\}$/mu);
  assert.match(ci, /^            \/tool\/ci\/main_push_base\.mjs$/mu);
  assert.match(ci, /main_base="\$\(node tool\/ci\/main_push_base\.mjs --head "\$HEAD_SHA" \\\n\s+--before "\$BEFORE_SHA" --run-id "\$GITHUB_RUN_ID"\)"/u);
  assert.doesNotMatch(ci, /base_sha="\$BEFORE_SHA"/u);
  assert.doesNotMatch(ci, /admission|admitted|queue: max|Ignored PR metadata/iu);
  assert.match(ci, /plan:\n    # .*\n    if: \$\{\{ !cancelled\(\) && \(github\.event_name != 'pull_request' \|\| !github\.event\.pull_request\.draft\) \}\}\n    name: Plan affected targets/u);
  assert.match(ci, /required:\n    name: Required CI\n/u);
  assert.doesNotMatch(ci, /backend-review|Backend source review|BACKEND_REVIEW_REQUIRED/u);
  // Full CI's first job gives the same early planner feedback the retired
  // pr-feedback workflow provided while full validation was rationed.
  assert.equal(fs.existsSync(new URL("../../.github/workflows/pr-feedback.yml", import.meta.url)), false);
  assert.match(ci, /node tool\/harness\/verify_local\.mjs --preflight --allow-deferred \\\n\s+--base "\$base_sha" --head "\$HEAD_SHA" --mode "\$event_mode"/u);
  assert.match(ci, /uses: \.\/\.github\/actions\/load-toolchain/u);
  assert.match(ci, /node-version: \$\{\{ steps\.toolchain\.outputs\.node-version \}\}/u);
});

test("CI run names preserve main delivery identity and name every PR run", () => {
  const expression = workflow("ci.yml").match(/^run-name: >-\n  \$\{\{ ([\s\S]+?) \}\}$/mu)?.[1].replaceAll("\n  ", " ");
  assert.ok(expression, "missing run-name expression");
  // GitHub exposes an explicit run-name as REST run.name as well as
  // display_title. Main delivery consumers require the stable name CI.
  const runName = (eventName, action = "", label = "", inputs = {}) => vm.runInNewContext(expression, {
    github: {event_name: eventName, event: {action, label: {name: label}, pull_request: {number: 42}}}, inputs,
    fromJSON: JSON.parse,
    contains: (values, item) => values.includes(item),
    format: (template, value) => template.replace("{0}", String(value)),
  });
  for (const event of ["push", "merge_group", "workflow_dispatch"]) {
    assert.equal(runName(event), "CI", event);
  }
  // Only the nightly (ci-nightly.yml's dispatch) is titled otherwise; main
  // delivery consumers accept that one name for it (tool/ci/ci_nightly.mjs).
  assert.equal(runName("workflow_dispatch", "", "", {nightly: true}), "CI nightly");
  assert.equal(runName("workflow_dispatch", "", "", {full: true}), "CI");
  for (const action of ["opened", "synchronize", "reopened", "ready_for_review", "converted_to_draft"]) {
    assert.equal(runName("pull_request", action), "CI PR #42", action);
  }
  const types = workflow("ci.yml").match(/^    types: \[(.*)\]$/mu)?.[1].split(", ");
  assert.deepEqual(types, ["opened", "synchronize", "reopened", "ready_for_review", "converted_to_draft"],
    "label metadata must never start or replace PR validation");
});

test("Widgetbook first pass selects every package suite and preserves golden obligations", () => {
  const source = workflow("_mac-release-checks.yml");
  const steps = extractSteps(`jobs:\n  goldens:\n${source.split("  goldens:\n")[1].split("  native-smoke:\n")[0]}`);
  const first = steps.findIndex((step) => step.name === "Widgetbook package suites (pass 1)");
  const second = steps.findIndex((step) => step.name === "Widgetbook corpus goldens (pass 2, determinism)");
  assert.ok(first >= 0 && second > first, "whole package precedes primitive determinism pass");
  assert.equal(steps[first].run, "(cd widgetbook && flutter test --concurrency=1 test)");
  assert.equal(steps[second].run, "(cd widgetbook && flutter test --concurrency=1 test/primitive_goldens_test.dart)");
  assert.equal(steps.filter((step) => step.run === steps[first].run).length, 1);
  const library = "Catch UI package goldens (report pixel changes)";
  const apps = "App package goldens (report pixel changes)";
  for (const name of [steps[first].name, "Flutter goldens (report pixel changes)", library, apps]) {
    assert.doesNotMatch(namedStep(source, name), /(?:if:|continue-on-error:|--update-goldens)/u);
  }
  // Golden pixel changes are reported through the shared comparator, never failed,
  // one report per suite so the Main CI alert can dispatch that suite's baselines.
  for (const [name, suite] of [[steps[first].name, "widgetbook"], [steps[second].name, "widgetbook"],
    ["Flutter goldens (report pixel changes)", "app"], [library, "package"], [apps, "app"]]) {
    assert.ok(namedStep(source, name).includes(
      `CATCH_GOLDEN_REPORT: \${{ runner.temp }}/catch-golden-report-${suite}.tsv`), name);
  }
  const report = namedStep(source, "Report golden pixel changes");
  assert.ok(report.includes("if: ${{ always() && steps.flutter-goldens.outcome != 'skipped' }}"));
  assert.match(report, />> "\$GITHUB_STEP_SUMMARY"/u);
  assert.ok(report.includes('cat "$REPORT_DIR"/catch-golden-report-{app,package,widgetbook}.tsv 2>/dev/null > "$REPORT" || true'));
  const drift = namedStep(source, "Retain golden drift reports");
  assert.ok(drift.includes("if: ${{ always() && steps.golden-report.outputs.has_changes == 'true' }}"));
  assert.match(drift, /name: golden-drift-\$\{\{ github\.run_id \}\}-\$\{\{ github\.run_attempt \}\}-\$\{\{ github\.sha \}\}\n/u);
  for (const suite of ["app", "package", "widgetbook"]) {
    assert.ok(drift.includes(`\${{ runner.temp }}/catch-golden-report-${suite}.tsv`), suite);
  }
  // The repeat render is a corpus property, checked every time.
  assert.doesNotMatch(namedStep(source, steps[second].name), /(?:if:|continue-on-error:|--update-goldens)/u);
  assert.equal(steps.find((step) => step.name === "Flutter goldens (report pixel changes)").run,
    "flutter test --concurrency=1 test/goldens");
  // The library's goldens follow the app's, before the report reads both.
  const app = steps.findIndex((step) => step.name === "Flutter goldens (report pixel changes)");
  const libraryIndex = steps.findIndex((step) => step.name === library);
  assert.ok(libraryIndex === app + 1, "library goldens follow the app goldens");
  assert.equal(steps[libraryIndex].run, "(cd packages/catch_ui && flutter test --concurrency=1 --tags=golden)");
  // App packages' goldens follow, each from its own package directory.
  assert.equal(steps.findIndex((step) => step.name === apps), libraryIndex + 1);
  const upload = namedStep(source, "Retain golden failure diffs");
  assert.ok(upload.includes("if: ${{ failure() || steps.golden-report.outputs.has_changes == 'true' }}"));
  assert.match(upload, /uses: actions\/upload-artifact@/u);
  assert.match(upload,
    /path: \|\n\s+test\/goldens\/failures\/\n\s+packages\/catch_ui\/test\/goldens\/failures\/\n\s+apps\/\*\/test\/goldens\/failures\//u);
});

for (const exitCode of [0, 37]) {
  test(`Widgetbook workflow shell preserves working directory, arguments and exit ${exitCode}`, (t) => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "widgetbook-workflow-"));
    t.after(() => fs.rmSync(root, {recursive: true, force: true}));
    const packageRoot = path.join(root, "widgetbook");
    const libraryRoot = path.join(root, "packages/catch_ui");
    const hostRoot = path.join(root, "apps/host");
    const bin = path.join(root, "bin");
    fs.mkdirSync(packageRoot);
    fs.mkdirSync(libraryRoot, {recursive: true});
    // Only an app package with test/goldens runs them.
    fs.mkdirSync(path.join(hostRoot, "test/goldens"), {recursive: true});
    fs.mkdirSync(path.join(root, "apps/consumer/test"), {recursive: true});
    fs.mkdirSync(bin);
    const trace = path.join(root, "invocation.json");
    // This executes the actual workflow shell, not Flutter discovery or rendering.
    fs.writeFileSync(path.join(bin, "flutter"), `#!/usr/bin/env node
require("node:fs").writeFileSync(process.env.TRACE, JSON.stringify({cwd: process.cwd(), args: process.argv.slice(2)}));
process.exit(Number(process.env.FAKE_FLUTTER_EXIT));
`, {mode: 0o755});
    const steps = extractSteps(workflow("_mac-release-checks.yml"));
    for (const [name, target, cwd] of [
      ["Widgetbook package suites (pass 1)", "test", packageRoot],
      ["Widgetbook corpus goldens (pass 2, determinism)", "test/primitive_goldens_test.dart", packageRoot],
      ["Flutter goldens (report pixel changes)", "test/goldens", root],
      ["Catch UI package goldens (report pixel changes)", "--tags=golden", libraryRoot],
      ["App package goldens (report pixel changes)", "test/goldens", hostRoot],
    ]) {
      const step = steps.find((entry) => entry.name === name);
      assert.ok(step?.run, name);
      fs.rmSync(trace, {force: true});
      const result = spawnSync("bash", ["-e", "-c", step.run], {cwd: root, encoding: "utf8",
        env: {...process.env, PATH: `${bin}${path.delimiter}${process.env.PATH}`,
          TRACE: trace, FAKE_FLUTTER_EXIT: String(exitCode)},
      });
      assert.equal(result.status, exitCode, `${name}: ${result.stderr}`);
      assert.deepEqual(JSON.parse(fs.readFileSync(trace, "utf8")), {
        cwd: fs.realpathSync(cwd), args: ["test", "--concurrency=1", target],
      });
    }
  });
}

test("the Mac release checks run whole, at the commit their run was started on", () => {
  const source = workflow("_mac-release-checks.yml");
  const parsed = parseYaml(source);
  assert.deepEqual(Object.keys(parsed.on), ["workflow_call"], "only a test build and the by-hand workflow start it");
  const {goldens, "native-smoke": native} = parsed.jobs;
  for (const [name, job] of Object.entries({goldens, "native-smoke": native})) {
    assert.equal(job["runs-on"], "macos-26", name);
    assert.equal(job.if, undefined, `${name} always runs`);
    assert.equal(job.needs, undefined, `${name} waits for nothing`);
    assert.equal(job.steps.find((step) => step.uses?.startsWith("actions/checkout@")).with.ref, undefined, name);
  }
  assert.doesNotMatch(source, /continue-on-error/u);
  const goldenSource = jobBlock(source, "goldens");
  assert.match(goldenSource, /flutter test --concurrency=1 test\/goldens/u);
  assert.match(goldenSource, /git diff --exit-code/u);
  assert.doesNotMatch(goldenSource, /macos smoke/u);
  const nativeSource = jobBlock(source, "native-smoke");
  // The runner script cds into each app project; the job itself stays at the root.
  assert.match(nativeSource, /run: bash tool\/test_app_shell_integration.sh macos smoke/u);
  assert.doesNotMatch(nativeSource, /working-directory:|flutter test.*goldens/u);
  assert.match(nativeSource, /lockfiles: apps\/\*\/macos\/Podfile\.lock/u);
  // The release gate reads these two jobs' own results, so there is no record to forge.
  assert.deepEqual(Object.keys(parsed.jobs), ["goldens", "native-smoke"]);
});

test("the nightly renders every golden suite on Linux, without judging its pixels", () => {
  const visual = parseYaml(workflow("visual-integration-ci.yml"));
  const job = visual.jobs["golden-render"];
  assert.equal(job.if, "${{ github.event_name == 'workflow_dispatch' }}");
  assert.equal(job["runs-on"], "ubuntu-latest");
  assert.ok(job.env.CATCH_GOLDEN_REPORT, "report mode: pixel changes do not fail");
  const commands = job.steps.map((step) => step.run ?? "").join("\n");
  for (const command of ["flutter test --concurrency=1 test/goldens", "flutter test --concurrency=1 --tags=golden",
    "flutter test --concurrency=1 test"]) assert.ok(commands.includes(command), command);
  assert.doesNotMatch(commands, /--update-goldens/u);
  // The nightly's full plan selects the lane, and reaches it as a dispatch of ci.yml.
  assert.ok(planAffected({changedPaths: [], graph, full: true, mode: "nightly"}).operations.ciTargets
    .includes("visual_integration"));
  assert.doesNotMatch(workflow("ci.yml"), /^  schedule:\n/mu);
  assert.match(workflow("ci.yml"), /^  workflow_dispatch:\n    inputs:\n      nightly:\n/mu);
});

test("backend integration runs strict execution inside both emulators with a bounded job", () => {
  const source = workflow("firestore-rules-ci.yml");
  assert.match(source, /timeout-minutes: 35/u);
  assert.match(source, /firebase emulators:exec[^\n]+--only firestore,storage[^\n]+npm --prefix functions run test:rules/u);
  const pkg = JSON.parse(fs.readFileSync(new URL("../../functions/package.json", import.meta.url), "utf8"));
  assert.equal(pkg.scripts["test:rules"], "npm run build && node scripts/run-tests.cjs --require-emulators");
  const listed = createRequire(import.meta.url)("../../functions/scripts/run-tests.cjs").listedStrictTests();
  assert.ok(listed.includes("test/rules/organizers.rules.test.cjs"));
  // Rules specs are one file per collection so shards balance and selection can narrow.
  assert.equal(listed.includes("test/firestore.rules.test.cjs"), false);
  assert.ok(listed.includes("lib/domain/messaging/chats/eventChatAccess.emulator.test.js"));
});

test("only pull requests narrow the strict emulator list", () => {
  const source = workflow("firestore-rules-ci.yml");
  const select = namedStep(source, "Select the emulator tests this pull request can affect");
  assert.match(select, /NARROW: \$\{\{ inputs\.mode == 'pr' && inputs\.base_sha != '' \}\}/u);
  assert.match(select, /git diff --name-only --no-renames "\$BASE_SHA" HEAD > build\/ci\/changed-paths\.txt/u);
  assert.match(select, /node tool\/impact\/emulator_test_selection\.mjs --paths-file build\/ci\/changed-paths\.txt \\\n\s+--output build\/ci\/emulator-selection\.json --github-output "\$GITHUB_OUTPUT"/u);
  assert.match(select, /node tool\/impact\/emulator_test_selection\.mjs --full \\\n\s+--output build\/ci\/emulator-selection\.json --github-output "\$GITHUB_OUTPUT"/u);
  const execute = namedStep(source, "Execute backend Rules and integration assertions");
  assert.match(execute, /CATCH_TEST_SELECTION: \$\{\{ github\.workspace \}\}\/build\/ci\/emulator-selection\.json/u);
  assert.match(execute, /CATCH_TEST_SHARD: \$\{\{ matrix\.shard \}\}\/\$\{\{ needs\.select\.outputs\.shard_total \}\}/u);
  const ci = workflow("ci.yml");
  const job = ci.slice(ci.indexOf("\n  firestore-rules:")).split(/\n  [a-z-]+:/u)[1];
  assert.match(job, /base_sha: \$\{\{ needs\.plan\.outputs\.base_sha \}\}/u);
  assert.match(job, /mode: \$\{\{ needs\.plan\.outputs\.mode \}\}/u);
});

test("the emulator lane sizes its matrix from one selection and starts nothing for zero tests", () => {
  const source = workflow("firestore-rules-ci.yml");
  const jobs = source.slice(source.indexOf("\njobs:\n"));
  const select = jobs.slice(jobs.indexOf("\n  select:"), jobs.indexOf("\n  test:"));
  const testJob = jobs.slice(jobs.indexOf("\n  test:"));
  // Selection and the cheap contract checks run once, before any emulator.
  for (const name of ["Require the originating CI plan", "Verify Firestore contracts against rules",
    "Verify Storage path contracts against rules", "Select the emulator tests this pull request can affect"]) {
    assert.ok(select.includes(`      - name: ${name}`), name);
  }
  assert.doesNotMatch(select, /setup-java|firebase-tools|emulators:exec/u);
  assert.match(select, /shards: \$\{\{ steps\.selection\.outputs\.shards \}\}/u);
  assert.match(testJob, /needs: select\n    if: \$\{\{ needs\.select\.outputs\.shard_total != '0' \}\}/u);
  assert.match(testJob, /shard: \$\{\{ fromJSON\(needs\.select\.outputs\.shards\) \}\}/u);
  assert.ok(testJob.includes("      - name: Require the originating CI plan"));
  assert.doesNotMatch(testJob, /Verify (?:Firestore|Storage)/u);
  // Dependencies, the Firebase CLI and its emulator jars come from caches.
  assert.equal((source.match(/cache: npm/gu) ?? []).length, 2);
  const restore = namedStep(source, "Restore the Firebase CLI and emulators");
  assert.match(restore, /uses: actions\/cache@[0-9a-f]{40} # v5/u);
  assert.match(restore, /~\/\.cache\/firebase-tools\n\s+~\/\.cache\/firebase\/emulators/u);
  assert.match(restore, /key: firebase-tools-\$\{\{ runner\.os \}\}-\$\{\{ steps\.toolchain\.outputs\.firebase-tools-version \}\}/u);
  assert.doesNotMatch(source, /npm install -g firebase-tools/u);
  assert.ok(source.indexOf(restore) < source.indexOf(namedStep(source, "Install the Firebase CLI")));
});

// A job whose `if` has no status function gets an implicit success(), which a
// skipped job anywhere upstream fails. The capture plan follows a native probe
// that only the nightly runs, so every job after it must state its own status.
test("capture jobs after the optional native probe do not inherit its skip", () => {
  const jobs = parseYaml(workflow("marketing-captures.yml")).jobs;
  const needs = (id) => [jobs[id].needs ?? []].flat();
  const after = (id, root) => needs(id).some((need) => need === root || after(need, root));
  const downstream = Object.keys(jobs).filter((id) => after(id, "native_probe"));
  assert.deepEqual(downstream.sort(), ["export", "plan", "reuse", "storybook"]);
  const unguarded = downstream.filter((id) => !/!cancelled\(\)|always\(\)/u.test(String(jobs[id].if ?? "")));
  assert.deepEqual(unguarded, [], "a job after native_probe needs !cancelled() or always() in its if");
  // !cancelled() alone would let a job run after a failed plan, so every job that
  // needs the plan also requires it to have succeeded.
  const unchecked = downstream.filter((id) => needs(id).includes("plan") && !String(jobs[id].if).includes("needs.plan.result == 'success'"));
  assert.deepEqual(unchecked, [], "a job after plan must require needs.plan.result == 'success'");
  // Render may proceed without the Storybook only when no web capture needs it.
  assert.match(String(jobs.export.if), /needs\.storybook\.result == 'skipped' && needs\.plan\.outputs\.web_render != 'true'/u);
});

test("canonical native captures reach consumers before dependency setup and builds", () => {
  const ci = workflow("ci.yml");
  const capture = workflow("capture-freshness-ci.yml");
  const react = workflow("react-surface-validation.yml");
  assert.match(capture, /uses: \.\/\.github\/workflows\/marketing-captures.yml/u);
  assert.match(capture, /automatic_source_sha: \$\{\{ github.sha \}\}/u);
  assert.match(capture, /value: \$\{\{ jobs.freshness.outputs.capture_binding \}\}/u);
  assert.match(ci, /needs: \[plan, capture-freshness\]/u);
  assert.match(ci, /capture_binding: \$\{\{ needs.capture-freshness.outputs.capture_binding \}\}/u);
  assert.doesNotMatch(react, /capture_freshness_in_ci/u);
  for (const id of ["required"]) {
    const job = ci.slice(ci.indexOf(`\n  ${id}:`)).split(/\n  [a-z-]+:/u)[1];
    assert.match(job, /- capture-freshness\n/u, id);
  }
  // Tools checks no image provenance; the release path below keeps it blocking.
  assert.doesNotMatch(workflow("tools-ci.yml"), /import_hosted_captures|marketing-captures\.yml|CAPTURE_BINDING/u);
  for (const file of ["react-surface-validation.yml"]) {
    const source = workflow(file);
    const marker = "      - name: Import verified exact-source marketing captures";
    const parts = source.split(marker).slice(1);
    assert.equal(parts.length, 1, file);
    for (const part of parts) {
      assert.ok(part.indexOf("--import") < part.indexOf("npm ci"), file);
      assert.match(part.split(/\n      - /u)[0], /CAPTURE_BINDING:/u);
      assert.doesNotMatch(part.split(/\n      - /u)[0], /continue-on-error|\|\| true/u);
    }
  }
});

function captureJobCondition(file, id, context) {
  const block = workflow(file).split(`\n  ${id}:\n`)[1].split(/\n  [a-z-]+:\n/u)[0];
  const raw = block.match(/^    if: (?:>-\n)?([\s\S]*?)(?=\n    (?:uses|runs-on):)/mu)?.[1].trim();
  assert.ok(raw, `${file}/${id} condition`);
  const expression = raw.replace(/^\$\{\{\s*|\s*\}\}$/gu, "").replace(/needs\.([\w-]+)/gu, 'needs["$1"]');
  return vm.runInNewContext(expression, {cancelled: () => false, format: (_, value) => String(value), ...context});
}

test("capture production follows the plan's website lane and Tools never waits on it", () => {
  const context = {github: {run_attempt: 2}, needs: {
    plan: {result: "success", outputs: {producer_attempt: "2", capture_freshness: "true", marketing: "true", tools: "true"}},
    "capture-freshness": {result: "success"},
  }};
  assert.equal(captureJobCondition("ci.yml", "capture-freshness", context), true);
  assert.equal(captureJobCondition("ci.yml", "tools", context), true);
  context.needs["capture-freshness"].result = "failure";
  assert.equal(captureJobCondition("ci.yml", "tools", context), true, "Tools does not wait on images");
  context.needs.plan.outputs.producer_attempt = "1";
  assert.equal(captureJobCondition("ci.yml", "capture-freshness", context), false);
  context.needs.plan.outputs.producer_attempt = "2";
  context.needs.plan.outputs.capture_freshness = "false";
  assert.equal(captureJobCondition("ci.yml", "capture-freshness", context), true, "marketing still needs fresh bytes");
  context.needs.plan.outputs.marketing = "false";
  assert.equal(captureJobCondition("ci.yml", "capture-freshness", context), false);
});

test("cancelling a validation run makes every aggregate job terminal", () => {
  const ci = workflow("ci.yml");
  // Exercise the real expressions, including the historical always() fault.
  const guardFor = id => {
    const block = ci.slice(ci.indexOf(`\n  ${id}:\n`) + 1).split(/\n  [a-z-]+:\n/u)[0];
    const inline = block.match(/^    if: \$\{\{ (.+) \}\}$/mu)?.[1];
    if (inline) return inline;
    const folded = block.match(/^    if: >-\n((?:      .+\n)+)/mu)?.[1];
    assert.ok(folded, `missing ${id} cancellation guard`);
    return folded.trim().replace(/\n\s*/gu, " ");
  };
  const context = (wasCancelled, result = "success", draft = false) => ({
    cancelled: () => wasCancelled, always: () => true,
    contains: (values, value) => values.includes(value), fromJSON: JSON.parse,
    github: {event_name: "pull_request", ref: "refs/pull/522/merge",
      event: {action: "synchronize", pull_request: {draft}}},
    needs: {plan: {result}},
    results: [result],
  });
  const evaluate = (expression, ctx) => vm.runInNewContext(expression
    .replaceAll("needs.*.result", "results"), ctx);
  for (const id of ["plan", "required"]) {
    const guard = guardFor(id);
    assert.match(guard, /!cancelled\(\)/u, id);
    for (const result of ["success", "failure", "cancelled", "skipped"]) {
      assert.equal(evaluate(guard, context(true, result)), false, `${id} ${result}`);
    }
  }
  for (const file of ["flutter-ci.yml", "tools-ci.yml"]) {
    const source = workflow(file);
    assert.doesNotMatch(source, /^    if:.*always\(/mu);
    const guard = source.match(/^    if: \$\{\{ (!cancelled\(\)) \}\}$/mu)?.[1];
    assert.ok(guard, `${file} requires an explicit cancellation-aware aggregate`);
    assert.equal(evaluate(guard, context(true)), false);
    assert.equal(evaluate(guard, context(false, "failure")), true);
  }
  const required = guardFor("required");
  assert.equal(evaluate(required.replace("!cancelled()", "always()"), context(true)), true,
    "negative control reproduces the obsolete run's cancellation-resistant aggregate");
  for (const result of ["failure", "skipped"]) {
    assert.equal(evaluate(required, context(false, result)), true,
      "ordinary failures still run the existing fail-closed shell aggregate");
  }
  assert.equal(evaluate(guardFor("plan"), context(false)), true, "ready PRs plan immediately");
  assert.equal(evaluate(guardFor("plan"), context(false, "success", true)), false, "drafts wait");
  assert.equal(evaluate(required, context(false, "skipped", true)), false,
    "a draft publishes no Required CI context until it is ready");
  assert.match(ci.slice(ci.indexOf("\n  required:\n")), /timeout-minutes: 5/u);
});

test("selector comparison runs before fanout and keeps delivery plan artifact unchanged", () => {
  for (const name of ["ci.yml"]) {
    const source = workflow(name);
    assert.match(source, /\/tool\/harness\/compare_selectors.mjs/u);
    assert.match(source, /node tool\/harness\/compare_selectors.mjs --base/u);
    assert.match(source, /name: selector-comparison-\$\{\{ github.run_id \}\}-\$\{\{ github.run_attempt \}\}/u);
  }
  assert.match(namedStep(workflow("ci.yml"), "Upload planner evidence"), /path: build\/ci\/impact-plan.json/u);
});

test("complete source preflight runs beside the lanes and Required CI demands it", () => {
  const ci = workflow("ci.yml");
  const block = ci.slice(ci.indexOf("  source-preflight:\n"), ci.indexOf("  tools:\n"));
  assert.match(block, /needs: plan/u);
  assert.match(block, /npm ci/u);
  assert.match(block, /setup-flutter/u);
  assert.match(block, /flutter pub get --enforce-lockfile/u);
  assert.match(block, /verify_local.mjs/u);
  assert.doesNotMatch(block, /--allow-deferred/u);
  // Sprint floor (owner, 8 Nov 2026): the preflight step reports and does not
  // block. When the sprint ends, assert no continue-on-error here again.
  assert.equal(block.match(/continue-on-error/gu)?.length ?? 0, 1);
  assert.match(block, /# Sprint floor: structural and freshness findings report, they do not block\.\n {8}continue-on-error: true\n/u);
  // Preflight is off the critical path: every lane starts from the plan alone,
  // and no lane reads preflight's result or outputs.
  const jobs = ci.slice(ci.indexOf("\njobs:\n")).split(/\n  (?=[a-z][a-z0-9-]*:\n)/u).slice(1);
  // The proof-reuse shadow comparison waits on the lanes it compares; it is
  // off every gate (continue-on-error, not in Required CI) and never reads preflight.
  const shadow = jobs.find(job => job.startsWith("proof-reuse-shadow:"));
  assert.ok(shadow, "proof-reuse-shadow job");
  assert.doesNotMatch(shadow, /source-preflight/u);
  const lanes = jobs.filter(job => !/^(plan|source-preflight|required|proof-reuse-shadow):/u.test(job));
  assert.ok(lanes.length >= 12, `found ${lanes.length} lanes`);
  for (const job of lanes) {
    const id = job.split(":")[0];
    const needs = job.match(/^    needs: (.+)$/mu)?.[1];
    // workflow-lint is the one job that needs nothing, not even the plan.
    if (id === "workflow-lint") assert.equal(needs, undefined);
    else assert.match(needs ?? "", /^\[plan(, capture-freshness)?\]$/u, `${id} needs only the plan`);
    assert.doesNotMatch(job, /source-preflight/u, `${id} does not wait on or read preflight`);
  }
  // Required CI still lists preflight and accepts only success, or skipped
  // where the job does not run: a pull request, the website train, and a
  // queue-verified run.
  const required = jobs.find(job => job.startsWith("required:"));
  assert.match(required, /\n      - source-preflight\n/u);
  assert.match(required, /preflight="\$\(jq -er '\.\["source-preflight"\]\.result' <<< "\$NEEDS_JSON"\)"/u);
  assert.match(required, /\[\[ "\$preflight" == success \|\| \( "\$preflight" == skipped &&\n\s+\( "\$EVENT_NAME" == pull_request \|\| "\$\{WEBSITE:-\}" == true \|\| -n "\$\{QUEUE_RUN:-\}" \) \) \]\]/u);
});

test("Tools check shells request no capture proof", context => {
  const source = workflow("tools-ci.yml");
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "capture-tool-flags-"));
  context.after(() => fs.rmSync(root, {recursive: true, force: true}));
  fs.writeFileSync(path.join(root, "node"), `#!${process.execPath}\nconsole.log(JSON.stringify({args:process.argv.slice(2),binding:process.env.CAPTURE_BINDING}));\n`, {mode: 0o755});
  fs.writeFileSync(path.join(root, "bucket-tools.txt"), "design:component-contracts\nmarketing:website-build\n");
  for (const name of ["Check affected tools", "Check tool categories"]) {
    const step = extractSteps(source).find(s => s.name === name);
    const declaration = namedStep(source, name);
    assert.doesNotMatch(declaration, /CAPTURE_|INVENTORY_/u);
    {
      const result = spawnSync("bash", ["-c", step.run], {encoding: "utf8", env: {
        ...process.env, PATH: `${root}${path.delimiter}${process.env.PATH}`,
        MARKETING_CHECKS_IN_REACT: "true", VISUAL_REPORT: "",
        BASE_SHA: "base", SOURCE_SHA: "source", MODE: "pr", COMMIT_WINDOW: "false", RUNNER_TEMP: root,
      }});
      assert.equal(result.status, 0, result.stderr);
      const actual = JSON.parse(result.stdout);
      if (name === "Check tool categories") {
        assert.deepEqual(actual.args.slice(0, 4), ["tool/run.mjs", "check", "design:component-contracts", "marketing:website-build"]);
      }
      assert.ok(actual.args.includes("--marketing-checks-in-react"));
      // Outside the nightly (VISUAL_REPORT cleared here, since the nightly job
      // running this test sets it) the visual report is deferred.
      assert.ok(actual.args.includes("--defer-visual-report"));
    }
    for (const [visualReport, deferred] of [["true", false], ["false", true]]) {
      const result = spawnSync("bash", ["-c", step.run], {encoding: "utf8", env: {
        ...process.env, PATH: `${root}${path.delimiter}${process.env.PATH}`,
        MARKETING_CHECKS_IN_REACT: "false", VISUAL_REPORT: visualReport,
        BASE_SHA: "base", SOURCE_SHA: "source", MODE: "pr", COMMIT_WINDOW: "false", RUNNER_TEMP: root,
      }});
      assert.equal(result.status, 0, result.stderr);
      assert.equal(JSON.parse(result.stdout).args.includes("--defer-visual-report"), deferred, `${name}: VISUAL_REPORT=${visualReport}`);
    }
  }
});


test("main reuses the merge-queue run whose Required CI proved the exact source for every validation lane", (t) => {
  const ci = workflow("ci.yml");
  const plan = ci.slice(ci.indexOf("\n  plan:\n"), ci.indexOf("\n  source-preflight:\n"));
  assert.match(plan, /queue_verified_run: \$\{\{ steps\.queue\.outputs\.run_id \}\}/u);
  const lookup = extractSteps(ci).find((entry) => entry.name === "Find the merge-queue validation of this exact source");
  assert.ok(lookup?.run, "missing merge-queue lookup step");
  assert.match(lookup.if, /github\.event_name == 'push'/u);
  // A queue-verified main push never installs or calls Nx (design A, main flip):
  // the lookup runs first, Install Nx skips when it found the run, and
  // select_lanes is told so.
  const install = extractSteps(ci).find((entry) => entry.name === "Install Nx");
  assert.ok(plan.indexOf("name: Find the merge-queue validation") < plan.indexOf("name: Install Nx") &&
    plan.indexOf("name: Install Nx") < plan.indexOf("name: Resolve fail-closed impact plan"),
  "the queue lookup precedes Install Nx, which precedes the plan");
  assert.match(install.if, /github\.event_name == 'push' && !steps\.queue\.outputs\.run_id/u);
  assert.doesNotMatch(install.if, /github\.event_name == 'push'(?! &&)/u, "every main push installing Nx");
  assert.match(plan, /QUEUE_RUN: \$\{\{ steps\.queue\.outputs\.run_id \}\}/u);
  assert.match(plan, /queue_flag=\(--queue-verified "\$QUEUE_RUN"\)/u);
  const job = (id) => ci.slice(ci.indexOf(`\n  ${id}:\n`) + 1).split(/\n  [a-z-]+:\n/u)[0];
  for (const id of ["source-preflight", "flutter", "visual-integration", "tools", "admin", "operations",
    "docs-policy", "functions", "firestore-rules", "contracts", "marketing", "capture-freshness", "app-builds"]) {
    assert.match(job(id), /!needs\.plan\.outputs\.queue_verified_run/u, `${id} skips when the queue proved main`);
  }
  for (const id of ["required"]) {
    assert.doesNotMatch(job(id).split("\n    steps:")[0], /queue_verified_run/u,
      `${id} checks every lane and always runs`);
  }
  // Execute the actual lookup against a fake GitHub API.
  const step = extractSteps(ci).find((entry) => entry.name === "Find the merge-queue validation of this exact source");
  const sha = "a".repeat(40);
  const runLookup = (runs, jobs, failRuns = false) => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "queue-lookup-"));
    t.after(() => fs.rmSync(root, {recursive: true, force: true}));
    const bin = path.join(root, "bin"); fs.mkdirSync(bin);
    fs.writeFileSync(path.join(bin, "gh"), `#!/usr/bin/env node
const endpoint = process.argv.at(-1);
if (endpoint.includes("/workflows/ci.yml/runs")) {
  if (${failRuns}) process.exit(1);
  console.log(JSON.stringify({workflow_runs: ${JSON.stringify(runs)}}));
} else console.log(JSON.stringify({total_count: ${jobs.length}, jobs: ${JSON.stringify(jobs)}}));
`, {mode: 0o755});
    const output = path.join(root, "out"); fs.writeFileSync(output, "");
    const result = spawnSync("bash", ["-c", step.run], {encoding: "utf8", env: {...process.env,
      PATH: `${bin}${path.delimiter}${process.env.PATH}`, GITHUB_REPOSITORY: "owner/repo", SOURCE_SHA: sha,
      GITHUB_OUTPUT: output, GITHUB_STEP_SUMMARY: path.join(root, "summary")}});
    assert.equal(result.status, 0, result.stderr);
    return fs.readFileSync(output, "utf8").trim();
  };
  assert.match(step.run, /node tool\/ci\/main_push_queue_proof\.mjs --sha "\$SOURCE_SHA"/u);
  assert.match(ci, /^            \/tool\/ci\/main_push_queue_proof\.mjs$/mu, "the plan job's sparse checkout has the script");
  const good = {id: 41, event: "merge_group", head_sha: sha, status: "completed", conclusion: "success",
    run_attempt: 1, path: ".github/workflows/ci.yml"};
  const required = [{name: "Required CI", conclusion: "success", run_attempt: 1}];
  assert.equal(runLookup([good], required), "run_id=41");
  // The queue merges on Required CI; reporting lanes may still run (22 Nov 2026).
  assert.equal(runLookup([{...good, status: "in_progress", conclusion: null}], required), "run_id=41");
  assert.equal(runLookup([{...good, head_sha: "b".repeat(40)}], required), "run_id=");
  assert.equal(runLookup([{...good, event: "pull_request"}], required), "run_id=");
  assert.equal(runLookup([good], [{name: "Required CI", conclusion: "failure", run_attempt: 1}]), "run_id=");
  assert.equal(runLookup([good], [{name: "Required CI", conclusion: null, run_attempt: 1}]), "run_id=");
  assert.equal(runLookup([{...good, run_attempt: 2}], required), "run_id=", "an earlier attempt's success");
  assert.equal(runLookup([good], required, true), "run_id=", "API failure keeps the full run");
});

// The event each stage of a change reaches CI with, and what the plan hands it.
const stages = {
  pullRequest: {event_name: "pull_request", event: {pull_request: {draft: false}}, mode: "pr"},
  mergeQueue: {event_name: "merge_group", mode: "merge_group"},
  provenPush: {event_name: "push", mode: "main", queueRun: "41"},
  unprovenPush: {event_name: "push", mode: "main"},
  nightly: {event_name: "workflow_dispatch", mode: "nightly", inputs: {nightly: true}, full: "true"},
  websiteRelease: {event_name: "workflow_dispatch", mode: "nightly", inputs: {website: true},
    lanes: ["capture_freshness", "marketing"]},
  fullByHand: {event_name: "workflow_dispatch", mode: "nightly", inputs: {full: true}, full: "true"},
  macByHand: {event_name: "workflow_dispatch", mode: "nightly", inputs: {full: true, mac: true}, full: "true", mac: true},
};

// Runs a `${{ }}` condition as GitHub would: a missing value is empty, `==`
// compares strings, and the result is a boolean.
function holds(condition, context) {
  if (condition === undefined) return true;
  const source = String(condition).replace(/^\s*\$\{\{|\}\}\s*$/gu, "").trim()
    .replace(/((?:needs|github|inputs|vars|steps)(?:\.[A-Za-z_][\w-]*|\['[^']+'\])*)/gu, (match) => {
      const keys = [...match.matchAll(/(?:^|\.)([A-Za-z_][\w-]*)|\['([^']+)'\]/gu)].map((part) => part[1] ?? part[2]);
      return `value(${JSON.stringify(keys)})`;
    })
    .replace(/!=/gu, "!==").replace(/([^!])==(?!=)/gu, "$1===");
  const value = (keys) => {
    let found = context;
    for (const key of keys) found = found?.[key];
    return found ?? "";
  };
  return Boolean(new Function("value", "format", "cancelled", "failure", "always",
    `return (${source});`)(value, (template, text) => template.replace("{0}", text), () => false, () => false, () => true));
}

// Every job a stage starts, its called workflows included, with the runner it asks for.
function jobsOf(stage, targets = graph.targets) {
  const plan = planAffected({changedPaths: ["tool/harness/component_graph.json"], graph, mode: stage.mode});
  const full = stage.full && planAffected({changedPaths: [], graph, mode: "nightly", full: true, mac: stage.mac ?? false});
  const selected = new Set(stage.lanes ?? deferQueueOnlyTargets(full || plan).operations.ciTargets.filter((lane) => targets.includes(lane)));
  const outputs = {producer_attempt: "1", source_sha: "s", queue_verified_run: stage.queueRun ?? "", mode: stage.mode,
    full: stage.full ?? "false", ...Object.fromEntries(graph.targets.map((lane) => [lane, String(selected.has(lane))]))};
  const github = {run_attempt: "1", sha: "s", ref: "refs/heads/main", ...stage};
  const needsOf = (jobs) => Object.fromEntries(Object.keys(jobs).map((id) => [id, {result: "success", outputs: {}}]));
  const found = [];
  const walk = (file, inputs, prefix) => {
    const {jobs, on} = parseYaml(workflow(file));
    const defaults = Object.fromEntries(Object.entries(on.workflow_call?.inputs ?? {}).map(([key, input]) => [key, input.default]));
    const context = {github, vars: {}, inputs: {...defaults, ...inputs},
      needs: {...needsOf(jobs), ...(file === "ci.yml" ? {plan: {result: "success", outputs}} : {})}};
    // The capture plan's own answer: stale app and web captures, the costliest case.
    if (file === "marketing-captures.yml") context.needs.plan.outputs = {render: "true", web_render: "true"};
    if (file === "flutter-ci.yml") context.needs["test-plan"].outputs = {ui_lint_smoke: "true"};
    for (const [id, job] of Object.entries(jobs)) {
      if (!holds(job.if, context)) continue;
      if (!job.uses) { found.push({job: prefix + id, runner: String(job["runs-on"])}); continue; }
      const passed = Object.fromEntries(Object.entries(job.with ?? {}).map(([key, given]) =>
        [key, /^\$\{\{.*\}\}$/u.test(String(given)) && !/fromJSON/u.test(given) ? evaluate(given, context) : given]));
      walk(path.basename(job.uses), passed, `${prefix}${id}/`);
    }
  };
  // A passed input keeps its text unless it is a condition.
  const evaluate = (given, context) => /==|&&|\|\||inputs\./u.test(given) ? holds(given, context)
    : (/needs\.plan\.outputs\.(\w+)/u.exec(given) ? outputs[/needs\.plan\.outputs\.(\w+)/u.exec(given)[1]] ?? "" : given);
  walk("ci.yml", stage.inputs ?? {}, "");
  return found;
}

test("each stage runs what it should: quick checks on a pull request, every Linux lane in the queue, a Mac only by hand", () => {
  const names = (stage) => jobsOf(stage).map(({job}) => job);
  const macs = (stage) => jobsOf(stage).filter(({runner}) => /macos/iu.test(runner)).map(({job}) => job);
  const lanes = ["admin", "app-builds", "contracts", "docs-policy", "firestore-rules", "flutter", "functions", "marketing",
    "operations", "tools", "visual-integration"];

  assert.deepEqual(names(stages.pullRequest).sort(), ["plan", "required", "semantic-checks", "workflow-lint"]);
  assert.deepEqual(names(stages.provenPush).sort(), ["plan", "required", "workflow-lint"], "the queue proved this commit");

  const queue = names(stages.mergeQueue);
  for (const lane of [...lanes, "semantic-checks", "source-preflight", "workflow-lint", "plan", "required"]) {
    assert.ok(queue.some((job) => job === lane || job.startsWith(`${lane}/`)), `the queue runs ${lane}`);
  }
  // What only pull requests used to run now blocks here.
  for (const job of ["flutter/app-screens", "admin/screens", "marketing/screens", "marketing/visuals",
    "visual-integration/headless-journeys"]) assert.ok(queue.includes(job), job);
  // A push the queue did not prove runs the same lanes.
  for (const lane of lanes) assert.ok(names(stages.unprovenPush).some((job) => job.startsWith(lane)), `unproven push: ${lane}`);

  // No Mac on the way to main, on main, or overnight.
  // The Scheduled run watchdog backfills a missed nightly with `full`.
  for (const stage of ["pullRequest", "mergeQueue", "provenPush", "unprovenPush", "nightly", "fullByHand"]) {
    assert.deepEqual(macs(stages[stage]), [], stage);
  }
  assert.ok(names(stages.nightly).includes("visual-integration/golden-render"));
  for (const lane of lanes) assert.ok(names(stages.nightly).some((job) => job.startsWith(lane)), `nightly: ${lane}`);

  // A website release renders the captures it publishes, and runs no other lane.
  assert.deepEqual(macs(stages.websiteRelease), ["capture-freshness/export"]);
  assert.deepEqual(names(stages.websiteRelease).filter((job) => lanes.some((lane) => job.startsWith(lane) && lane !== "marketing")), []);
  // Asked for by hand, it reaches both kinds of Mac check CI owns.
  assert.ok(macs(stages.macByHand).some((job) => job.startsWith("app-builds/")), macs(stages.macByHand).join());
  assert.ok(macs(stages.macByHand).includes("capture-freshness/export"));
});

test("only a website release or a run by hand renders captures, and marketing builds without them only when the run proves it was deferred", (t) => {
  // marketing-captures.yml: the renders need allow_render from a CI caller; plan and reuse are unchanged.
  const captures = parseYaml(workflow("marketing-captures.yml")).jobs;
  for (const id of ["export", "storybook"]) {
    assert.match(captures[id].if, /^\$\{\{ \(inputs\.automatic_source_sha == '' \|\| inputs\.allow_render\) && !cancelled\(\) && /u, id);
  }
  for (const id of ["plan", "reuse"]) assert.doesNotMatch(String(captures[id].if), /allow_render/u, id);
  assert.equal(captures.export.name, "Render and validate canonical iPhone captures");
  assert.equal(captures.reuse.name, "Reuse validated canonical iPhone captures");
  assert.equal(captures.plan.name, "Plan canonical iPhone captures");

  const marketing = parseYaml(workflow("ci.yml")).jobs.marketing;
  assert.deepEqual(marketing.needs, ["plan", "capture-freshness"]);
  assert.equal(marketing.with.capture_result, "${{ needs.capture-freshness.result }}");

  const react = workflow("react-surface-validation.yml");
  assert.equal(parseYaml(react).on.workflow_call.inputs.capture_result.default, "");
  const steps = extractSteps(react);
  const decide = steps.find((entry) => entry.name === "Decide whether the capture render was deferred");
  assert.ok(decide?.run, "missing the capture deferral step");
  assert.equal(decide.if, "${{ inputs.surface == 'marketing' && inputs.capture_result != '' }}");
  assert.match(steps.find((entry) => entry.name === "Import verified exact-source marketing captures").if,
    /&& steps\.captures\.outputs\.deferred != 'true' \}\}$/u);
  assert.ok(react.indexOf("name: Decide whether the capture render was deferred") <
    react.indexOf("name: Import verified exact-source marketing captures"));

  const job = (conclusion) => (name) => ({name: `capture-freshness / ${name}`, conclusion});
  const deferredJobs = [job("success")("Plan canonical iPhone captures"),
    job("skipped")("Reuse validated canonical iPhone captures"), job("skipped")("Render and validate canonical iPhone captures"),
    {name: "Plan affected targets", conclusion: "success"}];
  const decideWith = ({jobs = deferredJobs, result = "success", binding = "", failApi = false}) => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "capture-deferral-"));
    t.after(() => fs.rmSync(root, {recursive: true, force: true}));
    const bin = path.join(root, "bin"); fs.mkdirSync(bin);
    // Stands in for gh api --paginate --jq: one compact JSON object per job.
    fs.writeFileSync(path.join(bin, "gh"), `#!/usr/bin/env node
const args = process.argv.slice(2);
if (${failApi} || args[0] !== "api" || !args.includes("--paginate") ||
  args[2] !== "repos/owner/repo/actions/runs/9/attempts/2/jobs?per_page=100") process.exit(1);
for (const job of ${JSON.stringify(jobs)}) console.log(JSON.stringify(job));
`, {mode: 0o755});
    const output = path.join(root, "out"); fs.writeFileSync(output, "");
    const result_ = spawnSync("bash", ["-c", decide.run], {encoding: "utf8", env: {...process.env,
      PATH: `${bin}${path.delimiter}${process.env.PATH}`, GITHUB_REPOSITORY: "owner/repo", GITHUB_RUN_ID: "9",
      GITHUB_RUN_ATTEMPT: "2", CAPTURE_RESULT: result, CAPTURE_BINDING: binding, GITHUB_OUTPUT: output,
      GITHUB_STEP_SUMMARY: path.join(root, "summary")}});
    assert.equal(result_.status, 0, result_.stderr);
    return fs.readFileSync(output, "utf8").trim();
  };
  const swap = (name, conclusion) => deferredJobs.map((entry) =>
    entry.name === `capture-freshness / ${name}` ? {...entry, conclusion} : entry);
  assert.equal(decideWith({}), "deferred=true", "plan succeeded, reuse and render skipped");
  // Anything else is not deferred, so the import fails on the empty binding and the lane fails.
  assert.equal(decideWith({result: "failure"}), "deferred=false", "the capture pipeline failed");
  assert.equal(decideWith({jobs: swap("Plan canonical iPhone captures", "failure")}), "deferred=false", "a plan failure with an empty binding");
  assert.equal(decideWith({jobs: swap("Reuse validated canonical iPhone captures", "failure")}), "deferred=false", "a reuse failure");
  assert.equal(decideWith({jobs: swap("Render and validate canonical iPhone captures", "success")}), "deferred=false", "the render ran");
  assert.equal(decideWith({jobs: deferredJobs.slice(1)}), "deferred=false", "no plan job");
  assert.equal(decideWith({jobs: [...deferredJobs, deferredJobs[0]]}), "deferred=false", "two plan jobs");
  assert.equal(decideWith({binding: "{}"}), "deferred=false", "a binding exists: import it");
  assert.equal(decideWith({failApi: true}), "deferred=false", "the jobs API failed");
});

// Thirteen analysis steps only warned during the redesign sprint (8 Nov 2026 to
// 1 Jan 2027). A step that fails here fails the lane, and so Required CI.
test("no Flutter CI step only warns", () => {
  const {jobs} = parseYaml(workflow("flutter-ci.yml"));
  for (const [id, job] of Object.entries(jobs)) {
    assert.equal(job["continue-on-error"], undefined, id);
    for (const step of job.steps ?? []) {
      assert.equal(step["continue-on-error"], undefined, `${id}: ${step.name}`);
    }
  }
  const names = jobs["analysis-gates"].steps.map((step) => step.name);
  for (const name of ["New widget inventory gate", "Form and schema constraint alignment", "Localization catalog and getter usage",
    "Public surface behavior matrix", "Check cross-stack component lexicon", "Organizer nomenclature",
    "Icon roles and icon-family references", "Design token drift check", "Backend error boundary gate",
    "Frontend error boundary gate", "Catch UI enforcement generation and coverage", "Catch UI resolved composition contracts",
    "Widget cleanup remaining scanner ratchet"]) {
    assert.ok(names.includes(name), name);
  }
});

test("Flutter CI checks committed generated outputs on Linux, and a stale output fails the lane", () => {
  const flutter = workflow("flutter-ci.yml");
  const mac = workflow("_mac-release-checks.yml");
  const job = jobBlock(flutter, "generated-outputs");
  assert.match(job, /^  generated-outputs:\n(?:    #.*\n)*    name: Committed Flutter generated outputs are current\n/mu);
  assert.match(job, /\n    runs-on: ubuntu-latest\n/u);
  // Every event that runs the Flutter lane runs it.
  assert.doesNotMatch(job, /\n    if:/u);
  // Blocking since 29 Nov 2026, after three report-only days (owner decision,
  // 26 Nov 2026): a failure fails the lane's workflow_call result, and so Required CI.
  assert.doesNotMatch(job, /continue-on-error/u);
  assert.doesNotMatch(jobBlock(flutter, "analyze-and-test"), /generated-outputs/u);
  // The same generation and verification the macOS goldens job runs before a release.
  // The step's run script, without the comments that lead into the next step.
  const runOf = (step) => step.slice(step.indexOf("        run:")).replace(/\n\s*(?:#.*)?$/gmu, "").trimEnd();
  for (const name of ["Generate Flutter source outputs", "Resolve Widgetbook dependencies",
    "Generate Widgetbook directories", "Verify committed Flutter outputs are current"]) {
    assert.equal(runOf(namedStep(job, name)), runOf(namedStep(jobBlock(mac, "goldens"), name)), name);
  }
  // A stale output leaves a patch to apply.
  assert.match(namedStep(job, "Upload generated output drift"),
    /if: \$\{\{ failure\(\) && steps\.codegen-current\.outcome == 'failure' \}\}/u);
  assert.match(job, /name: generated-flutter-drift-linux-\$\{\{ github\.run_id \}\}-\$\{\{ github\.run_attempt \}\}/u);
});

// A sparse checkout must hold every local module the scripts it runs import:
// on 26 Nov 2026 golden_policy.mjs started importing tool/lib/github_issues.mjs,
// and the Scheduled run watchdog, which reaches it through main_red_alert.mjs
// but checked out only tool/ci, failed on every run until this test existed.
function localImportClosure(entry) {
  const seen = new Set();
  const visit = (file) => {
    if (seen.has(file)) return;
    seen.add(file);
    const source = fs.readFileSync(path.join(repositoryRoot, file), "utf8");
    // Static imports only: a lazy `await import()` loads in a mode the job
    // may never use (proof_reuse_shadow.mjs --compare skips its nx imports).
    for (const match of source.matchAll(/(?:^\s*import\s+(?:[^"';]*?\s+from\s+)?|^\s*export\s+[^"';]*?\s+from\s+)["'](\.{1,2}\/[^"']+)["']/gmu)) {
      const target = path.posix.normalize(path.posix.join(path.posix.dirname(file), match[1]));
      // Text that only looks like an import (a fixture string) names no file.
      if (fs.existsSync(path.join(repositoryRoot, target))) visit(target);
    }
  };
  visit(entry);
  return [...seen];
}

const repositoryRoot = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");

test("every sparse checkout holds the local modules its job's node scripts import", () => {
  const problems = [];
  const workflowsDir = path.join(repositoryRoot, ".github/workflows");
  for (const name of fs.readdirSync(workflowsDir).filter((file) => /\.ya?ml$/u.test(file)).sort()) {
    const parsed = parseYaml(fs.readFileSync(path.join(workflowsDir, name), "utf8"));
    for (const [jobId, job] of Object.entries(parsed?.jobs ?? {})) {
      const steps = job?.steps ?? [];
      // Only jobs whose one checkout is a sparse one into the workspace root:
      // a job with a full checkout too, or a sparse one into a sub-path, runs
      // its scripts from files this cannot see.
      const checkouts = steps.filter((step) => String(step.uses ?? "").startsWith("actions/checkout@"));
      const checkout = checkouts[0];
      if (checkouts.length !== 1 || typeof checkout.with?.["sparse-checkout"] !== "string" || checkout.with?.path) continue;
      if (steps.some((step) => /git sparse-checkout disable/u.test(String(step.run ?? "")))) continue;
      const patterns = checkout.with["sparse-checkout"].split("\n").map((line) => line.trim().replace(/^\//u, "").replace(/\/$/u, ""))
        .filter(Boolean);
      const covered = (file) => patterns.some((pattern) => file === pattern || file.startsWith(`${pattern}/`));
      for (const step of steps) {
        for (const match of String(step.run ?? "").matchAll(/\bnode\s+(tool\/[\w./-]+\.mjs)/gu)) {
          if (!fs.existsSync(path.join(repositoryRoot, match[1]))) continue;
          for (const file of localImportClosure(match[1])) {
            if (!covered(file)) problems.push(`${name} ${jobId}: ${match[1]} imports ${file}, outside its sparse checkout`);
          }
        }
      }
    }
  }
  assert.deepEqual(problems, []);
});
