#!/usr/bin/env node
// Runs Flutter test files named by repository path, each from the package
// that holds it, so a caller never has to know which package a test lives in.
//
//   node tool/test/run_flutter_tests.mjs [flutter test flags] <repo test path>...
//   node tool/test/run_flutter_tests.mjs [flutter test flags] --paths-from <json>
//
// The JSON file holds {"tests": ["<repo test path>", ...]}. Workflows read
// their paths from such a file, so a screen move rewrites the path there
// instead of in the workflow.
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {repoRoot} from "../lib/repo_paths.mjs";
import {barrelProblem} from "../design/generate_catch_ui_barrel.mjs";

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) process.exitCode = runCli(process.argv.slice(2));

/** The Flutter package folder that holds a repo path: apps/<app>, packages/<package>, widgetbook or the root. */
export function flutterPackageOf(repoPath) {
  return repoPath.match(/^(apps\/[^/]+|packages\/[^/]+|widgetbook)\//u)?.[1] ?? ".";
}

/** Groups repo test paths by package, keeping their order; each path becomes package-relative. */
export function groupTestsByPackage(repoPaths) {
  const groups = new Map();
  for (const repoPath of repoPaths) {
    if (path.posix.isAbsolute(repoPath) || repoPath.split("/").includes("..")) {
      throw new Error(`Expected a repository-relative test path, got ${repoPath}.`);
    }
    const packageDir = flutterPackageOf(repoPath);
    const relative = packageDir === "." ? repoPath : repoPath.slice(packageDir.length + 1);
    if (!groups.has(packageDir)) groups.set(packageDir, []);
    groups.get(packageDir).push(relative);
  }
  return [...groups].map(([packageDir, tests]) => ({packageDir, tests}));
}

/** Splits CLI arguments into flutter test flags and repo test paths. */
export function parseArgs(args, readText = (file) => fs.readFileSync(path.join(repoRoot, file), "utf8")) {
  const flags = [];
  const tests = [];
  for (let index = 0; index < args.length; index += 1) {
    const arg = args[index];
    if (arg === "--paths-from") {
      const file = args[index + 1];
      if (file == null) throw new Error("--paths-from requires a JSON file.");
      index += 1;
      const table = JSON.parse(readText(file));
      if (!Array.isArray(table.tests) || table.tests.some((test) => typeof test !== "string")) {
        throw new Error(`${file} must hold {"tests": ["<repo test path>", ...]}.`);
      }
      tests.push(...table.tests);
    } else if (arg.startsWith("-")) {
      flags.push(arg);
    } else {
      tests.push(arg);
    }
  }
  if (tests.length === 0) throw new Error("Name at least one test path, or --paths-from <json>.");
  return {flags, tests};
}

function runCli(args) {
  let parsed;
  try {
    parsed = parseArgs(args);
  } catch (error) {
    console.error(error.message);
    return 64;
  }
  const barrel = barrelProblem();
  if (barrel) {
    console.error(barrel);
    return 1;
  }
  let status = 0;
  for (const {packageDir, tests} of groupTestsByPackage(parsed.tests)) {
    const result = spawnSync("flutter", ["test", ...parsed.flags, ...tests], {
      cwd: path.join(repoRoot, packageDir),
      stdio: "inherit",
    });
    if (result.error) {
      console.error(`flutter test failed to start in ${packageDir}: ${result.error.message}`);
      status = 1;
    } else if (result.status !== 0) {
      status = result.status ?? 1;
    }
  }
  return status;
}
