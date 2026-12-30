import assert from "node:assert/strict";
import test from "node:test";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {buildWorkspaceAnalysisPlan, rootFilesNotAnalyzed, runWorkspaceAnalysis} from "./check_flutter_workspace_analysis.mjs";

function snapshot(pubspecs) {
  return {
    root: "/repo",
    listFiles: () => Object.keys(pubspecs),
    readText: (relativePath) => pubspecs[relativePath],
  };
}

const repositoryPubspecs = {
  "packages/catch_ui/pubspec.yaml": "name: catch_ui\nresolution: workspace\n",
  "packages/catch_ui/test/foundations/foundations_test.dart": "",
  "packages/catch_test_support/pubspec.yaml": "name: catch_test_support\nresolution: workspace\n",
  "packages/catch_tokens/pubspec.yaml": "name: catch_tokens\nresolution: workspace\n",
  "packages/kernel/pubspec.yaml": "name: catch_kernel\nresolution: workspace\n",
  "packages/kernel/test/labelled_test.dart": "",
  "packages/l10n/pubspec.yaml": "name: catch_l10n\nresolution: workspace\n",
  "packages/platform/pubspec.yaml": "name: catch_platform\nresolution: workspace\n",
  "widgetbook/pubspec.yaml": "name: widgetbook_workspace\n",
  "apps/host/pubspec.yaml": "name: catch_host_app\nresolution: workspace\n",
  "pubspec.yaml": "name: catch_dating_app\nworkspace:\n  - apps/host\n",
  "tool/widget_dedupe/pubspec.yaml": "name: widget_dedupe\n",
};

test("workspace plan discovers every pubspec and resolves workspace members once", () => {
  const plan = buildWorkspaceAnalysisPlan(snapshot(repositoryPubspecs));
  assert.deepEqual(
    plan.packages.map((entry) => entry.directory),
    ["", "apps/host", "packages/catch_test_support", "packages/catch_tokens", "packages/catch_ui", "packages/kernel", "packages/l10n", "packages/platform", "tool/widget_dedupe", "widgetbook"],
  );
  assert.deepEqual(
    plan.steps.filter((step) => step.phase === "resolve").map((step) => step.directory),
    ["", "tool/widget_dedupe", "widgetbook"],
  );
  assert.equal(plan.steps.filter((step) => step.phase === "analyze").length, 10);
  assert.deepEqual(plan.steps.find((step) => step.directory === "packages/catch_test_support" && step.phase === "analyze"), {
    phase: "analyze", directory: "packages/catch_test_support", command: "dart",
    args: ["analyze", "lib", "--fatal-infos"],
  });
  assert.deepEqual(plan.steps.find((step) => step.directory === "packages/catch_tokens" && step.phase === "analyze"), {
    phase: "analyze", directory: "packages/catch_tokens", command: "dart",
    args: ["analyze", "lib", "--fatal-infos"],
  });
  assert.deepEqual(plan.steps.find((step) => step.directory === "" && step.phase === "analyze"), {
    phase: "analyze",
    directory: "",
    command: "dart",
    args: ["analyze", "--format", "machine", "--fatal-infos"],
  });
});

test("Widgetbook generates its untracked directories after pub get and before analysis", () => {
  const plan = buildWorkspaceAnalysisPlan(snapshot(repositoryPubspecs));
  const index = (phase) => plan.steps.findIndex((step) => step.directory === "widgetbook" && step.phase === phase);
  assert.deepEqual(plan.steps[index("generate")], {
    phase: "generate", directory: "widgetbook", command: "dart", args: ["run", "build_runner", "build"],
  });
  assert.ok(index("resolve") < index("generate") && index("generate") < index("analyze"));
  assert.deepEqual(plan.steps.filter((step) => step.phase === "generate").map((step) => step.directory), ["widgetbook"]);
});

test("workspace plan fails closed without the root package", () => {
  assert.throws(
    () => buildWorkspaceAnalysisPlan(snapshot({"nested/pubspec.yaml": "name: nested\n"})),
    /repository-root pubspec/u,
  );
});

test("every nested package is analyzed on its own when the root analysis loads no plugins", () => {
  const plan = buildWorkspaceAnalysisPlan(snapshot(repositoryPubspecs));
  const analyzedDirectories = plan.steps
    .filter((step) => step.phase === "analyze")
    .map((step) => step.directory);
  assert.deepEqual(
    analyzedDirectories,
    ["", "apps/host", "packages/catch_test_support", "packages/catch_tokens", "packages/catch_ui", "packages/kernel", "packages/l10n", "packages/platform", "tool/widget_dedupe", "widgetbook"],
  );
});

test("workspace runner analyzes every package and reports each nonzero one", async () => {
  const calls = [];
  await assert.rejects(
    runWorkspaceAnalysis({
      snapshot: snapshot(repositoryPubspecs),
      runner(command, args, options) {
        calls.push({command, args, cwd: options.cwd});
        const failing = ["/repo/apps/host", "/repo/packages/kernel"].includes(options.cwd) && args[0] === "analyze";
        return {status: failing ? 2 : 0};
      },
    }),
    (error) => /analyze failed for apps\/host with status 2/u.test(error.message) &&
      /analyze failed for packages\/kernel with status 2/u.test(error.message),
  );
  const analyzed = calls.filter((call) => !(call.args[0] === "pub" || call.args.includes("build_runner")));
  assert.equal(analyzed.length, Object.keys(repositoryPubspecs).filter((file) => file.endsWith("pubspec.yaml")).length);
});

test("resolution and code generation finish before any analysis starts", async () => {
  const phases = [];
  await runWorkspaceAnalysis({
    snapshot: snapshot(repositoryPubspecs),
    runner(command, args) {
      phases.push(args[0] === "pub" || args.includes("build_runner") ? "prepare" : "analyze");
      return {status: 0};
    },
  });
  assert.ok(phases.lastIndexOf("prepare") < phases.indexOf("analyze"));
});

test("a failed resolution stops the run before analysis", async () => {
  const calls = [];
  await assert.rejects(runWorkspaceAnalysis({
    snapshot: snapshot(repositoryPubspecs),
    runner(command, args, options) {
      calls.push(args[0]);
      return {status: args[0] === "pub" && options.cwd === "/repo/widgetbook" ? 1 : 0};
    },
  }), /resolve failed for widgetbook with status 1/u);
  assert.ok(!calls.includes("analyze") && !calls.includes("tool/ci/complete_dart_analysis.mjs"));
});

test("analysis runs at most the requested number of packages at once, the largest first", async () => {
  const sized = {...repositoryPubspecs};
  for (let index = 0; index < 5; index += 1) sized[`apps/host/lib/f${index}.dart`] = "";
  for (let index = 0; index < 3; index += 1) sized[`packages/kernel/lib/f${index}.dart`] = "";
  let running = 0;
  let peak = 0;
  const started = [];
  await runWorkspaceAnalysis({
    snapshot: snapshot(sized),
    jobs: 2,
    async runner(command, args, options) {
      if (args[0] === "pub" || args.includes("build_runner")) return {status: 0};
      started.push(options.cwd);
      running += 1;
      peak = Math.max(peak, running);
      await new Promise((resolve) => setTimeout(resolve, 5));
      running -= 1;
      return {status: 0, stdout: "", stderr: ""};
    },
  });
  assert.equal(peak, 2);
  assert.deepEqual(started.slice(0, 2), ["/repo/apps/host", "/repo/packages/kernel"]);
});

test("root diagnostics are captured from the only root analysis invocation", async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-root-analysis-"));
  t.after(() => fs.rmSync(directory, {recursive: true, force: true}));
  let rootCalls = 0;
  await runWorkspaceAnalysis({snapshot: snapshot(repositoryPubspecs), rootDiagnosticsDir: directory,
    runner(command, args, options) {
      if (options.cwd === "/repo" && command === "dart" && args[0] === "analyze") {
        rootCalls += 1;
        assert.deepEqual(options.stdio, ["inherit", "pipe", "pipe"]);
        return {status: 0, stdout: "", stderr: ""};
      }
      return {status: 0};
    },
  });
  assert.equal(rootCalls, 1);
  assert.equal(fs.readFileSync(path.join(directory, "analyze.status"), "utf8"), "0\n");
  assert.equal(fs.readFileSync(path.join(directory, "analyze.machine"), "utf8"), "");
});

test("analyzer plugin crashes cannot be reused as successful diagnostics", async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-root-analysis-"));
  t.after(() => fs.rmSync(directory, {recursive: true, force: true}));
  await assert.rejects(runWorkspaceAnalysis({snapshot: snapshot(repositoryPubspecs), rootDiagnosticsDir: directory,
    runner(command, args, options) {
      const root = options.cwd === "/repo" && args[0] === "analyze";
      return {status: 0, stdout: root ? "An error occurred while executing an analyzer plugin" : ""};
    },
  }), /plugin failed/);
  assert.equal(fs.readFileSync(path.join(directory, "analyze.status"), "utf8"), "1\n");
});

test("UI, kernel and l10n source and tests receive explicit analyzer targets", () => {
  const plan = buildWorkspaceAnalysisPlan(snapshot(repositoryPubspecs));
  assert.deepEqual(plan.steps.find((step) => step.directory === "packages/kernel" && step.phase === "analyze"), {
    phase: "analyze", directory: "packages/kernel", command: "dart",
    args: ["analyze", "lib", "test", "--fatal-infos"],
  });
  assert.deepEqual(plan.steps.find((step) => step.directory === "packages/l10n" && step.phase === "analyze"), {
    phase: "analyze", directory: "packages/l10n", command: "dart",
    args: ["analyze", "lib", "--fatal-infos"],
  });
  assert.deepEqual(plan.steps.find((step) => step.directory === "packages/catch_ui" && step.phase === "analyze"), {
    phase: "analyze", directory: "packages/catch_ui", command: "dart",
    args: ["analyze", "lib", "test", "--fatal-infos"],
  });
});

// Catch UI is excluded from root analysis and Widgetbook sits outside the
// workspace, so each one's own options must load the semantic plugin. A
// commented-out block would let a package read clean without running a rule.
test("the shared UI package enables the Catch semantic lint plugin", () => {
  const optionsUrl = new URL("../../packages/catch_ui/analysis_options.yaml", import.meta.url);
  const options = fs.readFileSync(optionsUrl, "utf8");
  assert.match(options, /^plugins:\n  catch_ui_lints:\n    path: \.\.\/catch_ui_lints$/mu);
  assert.ok(fs.existsSync(new URL("../catch_ui_lints/pubspec.yaml", optionsUrl)));
});

test("Widgetbook enables the Catch semantic lint plugin", () => {
  const optionsUrl = new URL("../../widgetbook/analysis_options.yaml", import.meta.url);
  const options = fs.readFileSync(optionsUrl, "utf8");
  assert.match(options, /^plugins:\n  catch_ui_lints:\n    path: \.\.\/packages\/catch_ui_lints$/mu);
  assert.ok(fs.existsSync(new URL("../packages/catch_ui_lints/pubspec.yaml", optionsUrl)));
});

// The analyzer loads plugins only from the workspace root and warns on a
// `plugins:` block anywhere else, so an app package gets them by including the
// root options and staying inside the root analysis. Seeded violations prove it
// today; this keeps the wiring that makes that true.
test("app packages reach the plugins through the root options, not a block of their own", () => {
  const root = new URL("../../", import.meta.url).pathname;
  const rootOptions = fs.readFileSync(path.join(root, "analysis_options.yaml"), "utf8");
  assert.match(rootOptions, /^plugins:\n(?:  .*\n)*  riverpod_lint:/mu);
  assert.match(rootOptions, /^plugins:\n(?:  .*\n)*  catch_ui_lints:/mu);
  assert.doesNotMatch(rootOptions, /^\s*- apps(?:\/|\b)/mu);

  const apps = fs.readdirSync(path.join(root, "apps"));
  assert.ok(apps.includes("host") && apps.includes("consumer"));
  for (const app of apps) {
    const options = fs.readFileSync(path.join(root, "apps", app, "analysis_options.yaml"), "utf8");
    assert.match(options, /^include: \.\.\/\.\.\/analysis_options\.yaml$/mu, app);
    assert.doesNotMatch(options, /^plugins:/mu, app);
  }

  for (const name of ["kernel", "l10n", "platform"]) {
    assert.doesNotMatch(rootOptions, new RegExp(`^\\s*- packages/${name}(?:/|\\b)`, "mu"));
    const options = fs.readFileSync(path.join(root, "packages", name, "analysis_options.yaml"), "utf8");
    assert.match(options, /^include: \.\.\/\.\.\/analysis_options\.yaml$/mu, name);
    assert.doesNotMatch(options, /^plugins:/mu, name);
  }
});

test("the analysis job starts without the test plan, and the lint smoke check it selected stays required", () => {
  const source = fs.readFileSync(new URL("../../.github/workflows/flutter-ci.yml", import.meta.url), "utf8");
  const job = (id) => source.split(`\n  ${id}:\n`)[1].split(/\n  [a-z][a-z-]*:\n/u)[0];
  assert.doesNotMatch(job("analysis-gates"), /^    needs:|needs[.[]/mu);
  assert.match(job("ui-lint-smoke"), /^    needs: test-plan$/mu);
  assert.match(job("ui-lint-smoke"), /run: bash tool\/check_catch_ui_lints\.sh/u);
  const result = job("analyze-and-test");
  assert.match(result, /^      - analysis-gates$/mu);
  assert.match(result, /^      - ui-lint-smoke$/mu);
  const step = result.split("- name: Check the Catch UI lint smoke result\n")[1];
  const selected = "needs.test-plan.outputs.ui_lint_smoke == 'true' && !inputs.ui_lint_smoke_in_tools";
  assert.ok(job("ui-lint-smoke").includes(`    if: \${{ ${selected} }}`) && step.includes(`SELECTED: \${{ ${selected} }}`),
    "the job runs exactly when the result check expects it to");
  const script = step.split("run: |\n")[1].split(/\n {0,8}\S/u)[0];
  for (const [RESULT, SELECTED, passes] of [["success", "true", true], ["skipped", "false", true], ["skipped", "true", false],
    ["failure", "true", false], ["cancelled", "true", false], ["", "false", false]]) {
    const {status} = spawnSync("bash", ["-e", "-c", script], {env: {...process.env, RESULT, SELECTED}});
    assert.equal(status === 0, passes, `${RESULT || "no result"}, selected ${SELECTED}`);
  }
});

// `dart analyze` exits before analyzer plugins finish and drops their late
// findings, so every package whose options load a plugin, directly or through
// an include, is analyzed by the runner that waits for all plugin results.
const pluginOptions = {
  ...repositoryPubspecs,
  "analysis_options.yaml": "include: package:flutter_lints/flutter.yaml\n\nplugins:\n  catch_ui_lints:\n    path: packages/catch_ui_lints\n" +
    "analyzer:\n  exclude:\n    - packages/catch_tokens/**\n    - packages/catch_ui/**\n    - tool/widget_dedupe/**\n    - widgetbook/**\n    - '**/*.g.dart'\n",
  "apps/host/analysis_options.yaml": "include: ../../analysis_options.yaml\n",
  "packages/catch_ui/analysis_options.yaml": "include: package:flutter_lints/flutter.yaml\nplugins:\n  catch_ui_lints:\n    path: ../catch_ui_lints\n",
  "packages/catch_tokens/analysis_options.yaml": "include: package:flutter_lints/flutter.yaml\n# plugins:\n#   catch_ui_lints:\n",
  "tool/widget_dedupe/analysis_options.yaml": "linter:\n  rules:\n    - prefer_single_quotes\n",
};

test("a package whose options load a plugin is analyzed by the complete-analysis runner", () => {
  const steps = Object.fromEntries(buildWorkspaceAnalysisPlan(snapshot(pluginOptions)).steps
    .filter((step) => step.phase === "analyze").map((step) => [step.directory, [step.command, ...step.args].join(" ")]));
  assert.equal(steps[""], "node tool/ci/complete_dart_analysis.mjs --format machine --fatal-infos");
  assert.equal(steps["packages/catch_ui"], "node ../../tool/ci/complete_dart_analysis.mjs lib test --fatal-infos");
  assert.equal(steps["packages/catch_tokens"], "dart analyze lib --fatal-infos", "a commented-out plugin block loads nothing");
  assert.equal(steps["tool/widget_dedupe"], "flutter analyze --fatal-infos --no-pub", "its own options, no plugin");
  assert.equal(steps.widgetbook, "node ../tool/ci/complete_dart_analysis.mjs . --fatal-infos");
});

test("a package the root analysis covers is not analyzed again", () => {
  const plan = buildWorkspaceAnalysisPlan(snapshot(pluginOptions));
  assert.deepEqual(plan.rootCovered, ["apps/host", "packages/catch_test_support", "packages/kernel", "packages/l10n", "packages/platform"]);
  assert.deepEqual(plan.steps.filter((step) => step.phase === "analyze").map((step) => step.directory),
    ["", "packages/catch_tokens", "packages/catch_ui", "tool/widget_dedupe", "widgetbook"]);
});

test("a package the root options exclude, or with its own rules or resolution, keeps its own analysis", () => {
  const covered = (changes) => buildWorkspaceAnalysisPlan(snapshot({...pluginOptions, ...changes})).rootCovered;
  const excluding = pluginOptions["analysis_options.yaml"].replace("  exclude:\n", "  exclude:\n    - packages/kernel/**\n");
  assert.ok(!covered({"analysis_options.yaml": excluding}).includes("packages/kernel"));
  assert.ok(!covered({"packages/kernel/analysis_options.yaml": "include: package:lints/recommended.yaml\n"}).includes("packages/kernel"));
  assert.ok(!covered({"packages/kernel/analysis_options.yaml": "include: ../../analysis_options.yaml\nplugins:\n  other:\n    path: x\n"}).includes("packages/kernel"));
  assert.ok(!covered({"packages/kernel/pubspec.yaml": "name: catch_kernel\n"}).includes("packages/kernel"));
});

test("every repository package is analyzed by the root or on its own, never both", () => {
  const plan = buildWorkspaceAnalysisPlan();
  const own = plan.steps.filter((step) => step.phase === "analyze").map((step) => step.directory);
  assert.deepEqual([...own, ...plan.rootCovered].sort(), plan.packages.map((entry) => entry.directory).sort());
  assert.deepEqual([...own].sort(), ["", "packages/catch_tokens", "packages/catch_ui", "packages/catch_ui_lints", "tool/widget_dedupe", "widgetbook"]);
});

test("a covered file the root analysis did not reach is reported; excluded and separate ones are not", () => {
  const files = {...pluginOptions, "lib/a.dart": "", "apps/host/lib/b.dart": "", "apps/host/lib/b.g.dart": "",
    "packages/kernel/lib/c.dart": "", "packages/catch_ui/lib/d.dart": "", "widgetbook/lib/e.dart": ""};
  const plan = buildWorkspaceAnalysisPlan(snapshot(files));
  assert.deepEqual(rootFilesNotAnalyzed(snapshot(files), plan, ["lib/a.dart", "packages/kernel/test/labelled_test.dart"]),
    ["apps/host/lib/b.dart", "packages/kernel/lib/c.dart"]);
});

test("the gate fails when the root analysis skips a file it covers, even with no findings", async () => {
  const run = (analyzed) => runWorkspaceAnalysis({snapshot: snapshot({...pluginOptions, "apps/host/lib/b.dart": ""}),
    runner(command, args) {
      const at = args.indexOf("--files-out");
      if (at >= 0 && analyzed) fs.writeFileSync(args[at + 1], JSON.stringify(analyzed));
      return {status: 0, stdout: "", stderr: ""};
    }});
  const kernelTest = "packages/kernel/test/labelled_test.dart";
  await run([kernelTest, "apps/host/lib/b.dart"]);
  await assert.rejects(run([kernelTest]), /did not analyze 1 Dart file\(s\) it covers, such as:\n {2}apps\/host\/lib\/b\.dart/u);
  await assert.rejects(run(null), /did not analyze 2 Dart file/u, "a run that reports no files proves nothing");
});

test("the repository's plugin-enabled packages, the root included, use the complete-analysis runner", () => {
  const steps = buildWorkspaceAnalysisPlan().steps.filter((step) => step.phase === "analyze");
  const runner = (directory) => steps.find((step) => step.directory === directory).command === "node";
  for (const directory of ["", "packages/catch_ui", "widgetbook"]) {
    assert.ok(runner(directory), directory || ".");
  }
  for (const directory of ["packages/catch_tokens", "packages/catch_ui_lints", "tool/widget_dedupe"]) {
    assert.ok(!runner(directory), directory);
  }
});

test("root diagnostics are captured from the complete-analysis runner", async (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-root-analysis-"));
  t.after(() => fs.rmSync(directory, {recursive: true, force: true}));
  const finding = "INFO|LINT|CATCH_NO_ASYNC_FLUSH_HACK|/repo/test/a_test.dart|1|1|1|m\n";
  let rootCalls = 0;
  await assert.rejects(runWorkspaceAnalysis({snapshot: snapshot(pluginOptions), rootDiagnosticsDir: directory,
    runner(command, args, options) {
      if (options.cwd === "/repo" && command === "node") {
        rootCalls += 1;
        assert.deepEqual(args.slice(0, 4), ["tool/ci/complete_dart_analysis.mjs", "--format", "machine", "--fatal-infos"]);
        assert.deepEqual(options.stdio, ["inherit", "pipe", "pipe"]);
        return {status: 1, stdout: finding, stderr: ""};
      }
      return {status: 0};
    },
  }), /analyze failed for \. with status 1/u);
  assert.equal(rootCalls, 1);
  assert.equal(fs.readFileSync(path.join(directory, "analyze.status"), "utf8"), "1\n");
  assert.equal(fs.readFileSync(path.join(directory, "analyze.machine"), "utf8"), finding);
});
