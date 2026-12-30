#!/usr/bin/env node
import path from "node:path";
import fs from "node:fs";
import os from "node:os";
import {spawn, spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {performance} from "node:perf_hooks";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";
import {contextPackageRoots} from "../lib/catch_source_roots.mjs";
import {barrelProblem} from "../design/generate_catch_ui_barrel.mjs";
import {globToRegExp, makeExcludedCheck, optionsExcludes} from "./complete_dart_analysis.mjs";

const scriptPath = fileURLToPath(import.meta.url);

// Packages whose build_runner output is gitignored rather than committed. The
// analyzer must see what the build produces, so these generate after pub get
// and before analysis; skipping it would report the missing file instead.
export const untrackedCodegenPackages = ["widgetbook"];

// `dart analyze` and `flutter analyze` exit before analyzer plugins finish and
// drop the findings still in flight, so a package whose options load a plugin
// is analyzed by the runner that waits for every plugin result.
export const completeAnalysisScript = "tool/ci/complete_dart_analysis.mjs";

/** The analysis options file the analyzer uses for a package: its own, or the nearest above it. */
function analysisOptionsFor(snapshot, directory) {
  for (let current = directory; ; current = path.posix.dirname(current)) {
    const candidate = current === "" || current === "." ? "analysis_options.yaml" : `${current}/analysis_options.yaml`;
    if (snapshot.listFiles().includes(candidate)) return candidate;
    if (current === "" || current === ".") return null;
  }
}

/** Whether an options file, or a file it includes from the repository, declares an analyzer plugin. */
export function analysisOptionsLoadPlugins(snapshot, optionsPath, seen = new Set()) {
  if (!optionsPath || seen.has(optionsPath)) return false;
  seen.add(optionsPath);
  const source = snapshot.readText(optionsPath) ?? "";
  const lines = source.split(/\r?\n/u).map((line) => line.replace(/(^|\s)#.*$/u, "")).filter((line) => line.trim());
  const pluginsAt = lines.findIndex((line) => /^plugins:\s*$/u.test(line));
  if (pluginsAt >= 0 && /^\s+\S/u.test(lines[pluginsAt + 1] ?? "")) return true;
  const include = lines.map((line) => line.match(/^include:\s*['"]?([^'"\s]+)/u)?.[1]).find(Boolean);
  if (!include || include.startsWith("package:")) return false;
  const included = path.posix.normalize(path.posix.join(path.posix.dirname(optionsPath), include));
  return analysisOptionsLoadPlugins(snapshot, included, seen);
}

/** Whether a package's options are the root's, or include them from the repository. */
function usesRootOptions(snapshot, optionsPath, seen = new Set()) {
  if (optionsPath === "analysis_options.yaml") return true;
  if (!optionsPath || seen.has(optionsPath)) return false;
  seen.add(optionsPath);
  const source = snapshot.readText(optionsPath) ?? "";
  if (/^plugins:/mu.test(source)) return false;
  const include = source.match(/^include:\s*['"]?([^'"\s]+)/mu)?.[1];
  if (!include || include.startsWith("package:")) return false;
  return usesRootOptions(snapshot, path.posix.normalize(path.posix.join(path.posix.dirname(optionsPath), include)), seen);
}

const readSnapshot = (snapshot) => (file) => {
  const text = snapshot.readText(path.relative(snapshot.root, file).split(path.sep).join("/"));
  if (text === undefined || text === null) throw new Error(`Missing ${file}`);
  return text;
};

/**
 * Packages the root analysis already covers: workspace members that use the
 * root options, plugins included, and that the root options do not exclude.
 * Analyzing one again from its own folder repeats the same rules on the same
 * files, at the cost of another server and plugin start.
 */
export function rootCoveredPackages(snapshot, packages) {
  if (!analysisOptionsLoadPlugins(snapshot, analysisOptionsFor(snapshot, ""))) return [];
  const excludes = optionsExcludes(path.join(snapshot.root, "analysis_options.yaml"), readSnapshot(snapshot))
    .map(({glob}) => globToRegExp(glob));
  return packages
    .filter((entry) => entry.directory !== "" && entry.workspaceMember &&
      usesRootOptions(snapshot, analysisOptionsFor(snapshot, entry.directory)) &&
      !excludes.some((glob) => glob.test(`${entry.directory}/lib/library.dart`)))
    .map((entry) => entry.directory);
}

/**
 * Dart files the root analysis owes a result for and did not report. Coverage
 * is read from what the run analyzed, so a package that drops out of the root
 * analysis for any reason fails the gate instead of going unchecked.
 */
export function rootFilesNotAnalyzed(snapshot, plan, analyzed) {
  const seen = new Set(analyzed);
  const files = new Set(snapshot.listFiles());
  const relative = (file) => path.relative(snapshot.root, file).split(path.sep).join("/");
  const excluded = makeExcludedCheck({exists: (file) => files.has(relative(file)), read: readSnapshot(snapshot)});
  const separate = plan.packages.map((entry) => entry.directory)
    .filter((directory) => directory !== "" && !plan.rootCovered.includes(directory));
  return [...files].filter((file) => file.endsWith(".dart") && !seen.has(file) &&
    !separate.some((directory) => file.startsWith(`${directory}/`)) &&
    !excluded(path.join(snapshot.root, file))).sort();
}

function completeAnalysisStep(directory, args) {
  const script = directory === "" ? completeAnalysisScript : path.posix.relative(directory, completeAnalysisScript);
  return {phase: "analyze", directory, command: "node", args: [script, ...args]};
}

export function buildWorkspaceAnalysisPlan(snapshot = createRepositorySnapshot()) {
  const pubspecPaths = snapshot.listFiles()
    .filter((relativePath) => relativePath === "pubspec.yaml" || relativePath.endsWith("/pubspec.yaml"))
    .sort((left, right) => {
      if (left === "pubspec.yaml") return -1;
      if (right === "pubspec.yaml") return 1;
      return left.localeCompare(right);
    });
  if (!pubspecPaths.includes("pubspec.yaml")) {
    throw new Error("The repository-root pubspec.yaml is required.");
  }
  const packages = pubspecPaths.map((pubspecPath) => {
    const directory = path.posix.dirname(pubspecPath);
    const source = snapshot.readText(pubspecPath, {required: true});
    return {
      directory: directory === "." ? "" : directory,
      pubspecPath,
      workspaceMember: /^resolution:\s*workspace\s*$/mu.test(source),
    };
  });
  const rootCovered = rootCoveredPackages(snapshot, packages);
  return {
    packages,
    rootCovered,
    steps: [
      ...packages
        .filter((entry) => entry.directory === "" || !entry.workspaceMember)
        .map((entry) => ({phase: "resolve", directory: entry.directory, command: "flutter", args: ["pub", "get"]})),
      ...packages
        .filter((entry) => untrackedCodegenPackages.includes(entry.directory))
        .map((entry) => ({phase: "generate", directory: entry.directory, command: "dart", args: ["run", "build_runner", "build"]})),
      ...packages.filter((entry) => !rootCovered.includes(entry.directory)).map((entry) => {
        const plugins = analysisOptionsLoadPlugins(snapshot, analysisOptionsFor(snapshot, entry.directory));
        if (entry.directory === "") {
          const args = ["--format", "machine", "--fatal-infos"];
          return plugins ? completeAnalysisStep("", args) : {phase: "analyze", directory: "", command: "dart", args: ["analyze", ...args]};
        }
        // The root excludes nested packages. Flutter's directory-wide analyzer
        // can report success without visiting design packages; an explicit Dart
        // source target is required (verified with a seeded unresolved symbol).
        if (["packages/catch_test_support", "packages/catch_tokens", "packages/catch_ui", "packages/kernel", "packages/l10n", "packages/platform",
          ...contextPackageRoots(snapshot.root).map((root) => root.replace(/\/lib$/u, ""))].includes(entry.directory)) {
          const args = ["lib", ...(snapshot.listFiles().some((file) => file.startsWith(`${entry.directory}/test/`)) ? ["test"] : []), "--fatal-infos"];
          return plugins ? completeAnalysisStep(entry.directory, args) : {phase: "analyze", directory: entry.directory, command: "dart", args: ["analyze", ...args]};
        }
        return plugins
          ? completeAnalysisStep(entry.directory, [".", "--fatal-infos"])
          : {phase: "analyze", directory: entry.directory, command: "flutter", args: ["analyze", "--fatal-infos", "--no-pub"]};
      }),
    ],
  };
}

// Each step has its own server, and most of a small step's time is fixed cost:
// starting the server and plugin isolate and building the plugin. Steps
// therefore run a few at a time, the largest first. Three keeps a 4-vCPU,
// 16 GB CI runner busy without contention swamping the gain.
export const defaultAnalysisJobs = 3;

/** Dart files a step analyzes, used only to start the largest packages first. */
function stepWeight(snapshot, step, packageDirectories) {
  const prefix = step.directory === "" ? "" : `${step.directory}/`;
  const nested = packageDirectories.filter((directory) => directory !== step.directory && directory.startsWith(prefix));
  return snapshot.listFiles().filter((file) => file.endsWith(".dart") && file.startsWith(prefix) &&
    !nested.some((directory) => file.startsWith(`${directory}/`))).length;
}

/** Runs a command with its output captured, like spawnSync but without blocking the pool. */
function spawnCaptured(command, args, options) {
  return new Promise((resolve) => {
    const child = spawn(command, args, {cwd: options.cwd, env: options.env, stdio: options.stdio});
    let stdout = "";
    let stderr = "";
    child.stdout?.setEncoding("utf8").on("data", (chunk) => { stdout += chunk; });
    child.stderr?.setEncoding("utf8").on("data", (chunk) => { stderr += chunk; });
    child.on("error", (error) => resolve({status: null, stdout, stderr, error}));
    child.on("close", (status, signal) => resolve({status: status ?? (signal ? 128 : null), stdout, stderr}));
  });
}

export async function runWorkspaceAnalysis({
  snapshot = createRepositorySnapshot(),
  runner,
  rootDiagnosticsDir,
  jobs = defaultAnalysisJobs,
} = {}) {
  const plan = buildWorkspaceAnalysisPlan(snapshot);
  const startedAt = performance.now();
  const optionsFor = (step, stdio) => ({
    cwd: path.join(snapshot.root, step.directory),
    env: process.env,
    encoding: "utf8",
    stdio,
    maxBuffer: 32 * 1024 * 1024,
  });

  // Resolution and code generation change the files analysis reads, so they
  // run one at a time, in plan order, before any analysis starts.
  for (const step of plan.steps.filter((entry) => entry.phase !== "analyze")) {
    const label = step.directory || ".";
    console.log(`==> ${step.phase} ${label}: ${step.command} ${step.args.join(" ")}`);
    const result = await (runner ?? spawnSync)(step.command, step.args, optionsFor(step, "inherit"));
    if (result.error) throw result.error;
    if (result.status !== 0) {
      throw new Error(`${step.phase} failed for ${label} with status ${result.status}.`);
    }
  }

  // The root step's weight includes the packages it covers.
  const packageDirectories = plan.packages.map((entry) => entry.directory)
    .filter((directory) => !plan.rootCovered.includes(directory));
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "catch-workspace-analysis-"));
  const rootFilesPath = path.join(scratch, "root-files.json");
  const queue = plan.steps
    .filter((entry) => entry.phase === "analyze")
    .map((step) => ({step, weight: stepWeight(snapshot, step, packageDirectories)}))
    .sort((left, right) => right.weight - left.weight)
    .map((entry) => entry.step);
  const failures = [];
  const analyze = async (step) => {
    const label = step.directory || ".";
    const stepStartedAt = performance.now();
    const reportsFiles = step.directory === "" && plan.rootCovered.length > 0;
    const args = reportsFiles ? [...step.args, "--files-out", rootFilesPath] : step.args;
    const result = await (runner ?? spawnCaptured)(step.command, args, optionsFor(step, ["inherit", "pipe", "pipe"]));
    const output = (result.stdout ?? "") + (result.stderr ?? "");
    const seconds = ((performance.now() - stepStartedAt) / 1000).toFixed(1);
    // Each package's output is printed whole when it finishes, so parallel
    // packages never interleave their lines.
    process.stdout.write(`==> analyze ${label}: ${step.command} ${step.args.join(" ")} (${seconds}s)\n${output}`);
    if (rootDiagnosticsDir && step.directory === "") {
      fs.mkdirSync(rootDiagnosticsDir, {recursive: true});
      fs.writeFileSync(path.join(rootDiagnosticsDir, "analyze.machine"), output);
      const pluginFailed = output.includes("An error occurred while executing an analyzer plugin");
      fs.writeFileSync(path.join(rootDiagnosticsDir, "analyze.status"), String(pluginFailed ? 1 : result.status ?? 1) + "\n");
      if (pluginFailed) {
        failures.push("Root analyzer plugin failed; diagnostics cannot be reused.");
        return;
      }
    }
    if (reportsFiles && !result.error && [0, 1, 2, 3].includes(result.status)) {
      const analyzed = fs.existsSync(rootFilesPath) ? JSON.parse(fs.readFileSync(rootFilesPath, "utf8")) : [];
      const missing = rootFilesNotAnalyzed(snapshot, plan, analyzed);
      if (missing.length > 0) {
        failures.push(`The root analysis did not analyze ${missing.length} Dart file(s) it covers, such as:\n` +
          missing.slice(0, 20).map((file) => `  ${file}`).join("\n"));
      }
    }
    if (result.error) failures.push(`analyze failed for ${label}: ${result.error.message}`);
    else if (result.status !== 0) failures.push(`analyze failed for ${label} with status ${result.status}.`);
  };
  // Every step runs even after one fails, so a run reports all of them.
  const workers = Array.from({length: Math.max(1, Math.min(jobs, queue.length))}, async () => {
    for (let step = queue.shift(); step; step = queue.shift()) await analyze(step);
  });
  try {
    await Promise.all(workers);
  } finally {
    fs.rmSync(scratch, {recursive: true, force: true});
  }
  if (failures.length > 0) throw new Error(failures.join("\n"));

  const seconds = ((performance.now() - startedAt) / 1000).toFixed(1);
  console.log(`Flutter workspace analysis passed: ${plan.packages.length} packages in ${seconds}s, ` +
    `${plan.rootCovered.length} of them in the root analysis, ${jobs} at a time.`);
  return plan;
}

if (process.argv[1] === scriptPath) {
  const args = process.argv.slice(2);
  let rootDiagnosticsDir;
  let jobs = defaultAnalysisJobs;
  const unknown = [];
  for (let i = 0; i < args.length; i += 1) {
    if (args[i] === "--list") continue;
    if (args[i] === "--root-diagnostics-dir" && args[i + 1] && !args[i + 1].startsWith("--")) {
      rootDiagnosticsDir = path.resolve(args[++i]);
    } else if (args[i] === "--jobs" && /^[1-9]\d*$/u.test(args[i + 1] ?? "")) {
      jobs = Number(args[++i]);
    } else unknown.push(args[i]);
  }
  if (unknown.length > 0) {
    console.error(`Unknown or incomplete argument(s): ${unknown.join(", ")}`);
    process.exit(64);
  }
  try {
    const snapshot = createRepositorySnapshot();
    const plan = buildWorkspaceAnalysisPlan(snapshot);
    if (process.argv.includes("--list")) {
      for (const entry of plan.packages) console.log(entry.directory || ".");
    } else {
      const barrel = barrelProblem({root: snapshot.root});
      if (barrel) throw new Error(barrel);
      await runWorkspaceAnalysis({snapshot, rootDiagnosticsDir, jobs});
    }
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exit(1);
  }
}
