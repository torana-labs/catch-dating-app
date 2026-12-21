#!/usr/bin/env node
import path from "node:path";
import fs from "node:fs";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {performance} from "node:perf_hooks";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";
import {contextPackageRoots} from "../lib/catch_source_roots.mjs";
import {barrelProblem} from "../design/generate_catch_ui_barrel.mjs";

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
  return {
    packages,
    steps: [
      ...packages
        .filter((entry) => entry.directory === "" || !entry.workspaceMember)
        .map((entry) => ({phase: "resolve", directory: entry.directory, command: "flutter", args: ["pub", "get"]})),
      ...packages
        .filter((entry) => untrackedCodegenPackages.includes(entry.directory))
        .map((entry) => ({phase: "generate", directory: entry.directory, command: "dart", args: ["run", "build_runner", "build"]})),
      ...packages.map((entry) => {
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

export function runWorkspaceAnalysis({
  snapshot = createRepositorySnapshot(),
  runner = spawnSync,
  rootDiagnosticsDir,
} = {}) {
  const plan = buildWorkspaceAnalysisPlan(snapshot);
  const startedAt = performance.now();
  for (const step of plan.steps) {
    const label = step.directory || ".";
    console.log(`==> ${step.phase} ${label}: ${step.command} ${step.args.join(" ")}`);
    const capture = rootDiagnosticsDir && step.phase === "analyze" && step.directory === "";
    const result = runner(step.command, step.args, {
      cwd: path.join(snapshot.root, step.directory),
      env: process.env,
      encoding: "utf8",
      stdio: capture ? ["inherit", "pipe", "pipe"] : "inherit",
      maxBuffer: 32 * 1024 * 1024,
    });
    if (capture) {
      const output = (result.stdout ?? "") + (result.stderr ?? "");
      fs.mkdirSync(rootDiagnosticsDir, {recursive: true});
      fs.writeFileSync(path.join(rootDiagnosticsDir, "analyze.machine"), output);
      const pluginFailed = output.includes("An error occurred while executing an analyzer plugin");
      fs.writeFileSync(path.join(rootDiagnosticsDir, "analyze.status"), String(pluginFailed ? 1 : result.status ?? 1) + "\n");
      if (output) process.stdout.write(output);
      if (pluginFailed) {
        throw new Error("Root analyzer plugin failed; diagnostics cannot be reused.");
      }
    }
    if (result.error) throw result.error;
    if (result.status !== 0) {
      throw new Error(`${step.phase} failed for ${label} with status ${result.status}.`);
    }
  }
  const seconds = ((performance.now() - startedAt) / 1000).toFixed(1);
  console.log(`Flutter workspace analysis passed: ${plan.packages.length} packages in ${seconds}s.`);
  return plan;
}

if (process.argv[1] === scriptPath) {
  const args = process.argv.slice(2);
  let rootDiagnosticsDir;
  const unknown = [];
  for (let i = 0; i < args.length; i += 1) {
    if (args[i] === "--list") continue;
    if (args[i] === "--root-diagnostics-dir" && args[i + 1] && !args[i + 1].startsWith("--")) {
      rootDiagnosticsDir = path.resolve(args[++i]);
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
      runWorkspaceAnalysis({snapshot, rootDiagnosticsDir});
    }
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exit(1);
  }
}
