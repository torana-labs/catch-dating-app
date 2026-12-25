#!/usr/bin/env node
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {parseArgs} from "node:util";
import {fileURLToPath} from "node:url";
import {fromRepo, repoRoot} from "../lib/repo_paths.mjs";

// Shrink-only ratchet over Knip (tool/audit/knip.jsonc): unused files, exports,
// types and dependencies, plus imports of packages a workspace does not declare.
// A new finding fails; a fixed one must leave the baseline in the same change.
// Knip runs a second time on what ships, without tests and stories: code only
// they reach is unused, and "shipped" findings have no baseline to hide in.
// Each CI lane checks the workspaces it owns with --workspace.
export const configPath = fromRepo("tool/audit/knip.jsonc");
const featureListPath = fromRepo("tool/firebase/feature_states.json");
export const defaultBaselinePath = fromRepo("tool/audit/unused_code_baseline.json");
export const workspaces = Object.freeze(["admin", "website", "packages/web-ui", "packages/web-config", "functions", "."]);

export function workspaceOf(file) {
  return workspaces.find((name) => name !== "." && file.startsWith(`${name}/`)) ?? ".";
}

/** Stable finding keys from Knip's JSON reporter. */
export function findingKeys(report) {
  const keys = [];
  for (const issue of report.issues ?? []) {
    const file = issue.file;
    if ((issue.files ?? []).length > 0) keys.push(`file ${file}`);
    for (const [kind, entries] of [["export", issue.exports], ["type", issue.types],
      ["unlisted", issue.unlisted], ["unresolved", issue.unresolved],
      ["dependency", issue.dependencies], ["devDependency", issue.devDependencies],
      ["binary", issue.binaries]]) {
      for (const entry of entries ?? []) keys.push(`${kind} ${file} ${entry.name}`);
    }
    for (const group of issue.duplicates ?? []) {
      keys.push(`duplicate ${file} ${group.map((entry) => entry.name).sort().join("|")}`);
    }
  }
  return [...new Set(keys)].sort();
}

/** Whole files no shipped code imports, and exports only tests or stories use. */
export function shippedFindings(report, {read, scripts = []}) {
  const problems = [];
  for (const issue of report.issues ?? []) {
    const reported = [...(issue.files ?? []).length > 0 ? [`file ${issue.file}`] : [],
      ...(issue.exports ?? []).map(({name}) => `export ${issue.file} ${name}`)];
    if (reported.length === 0) continue;
    // Scripts load compiled Functions modules (functions/lib/...), which Knip cannot follow.
    const compiled = issue.file.startsWith("functions/src/") && issue.file.slice("functions/src/".length, -".ts".length);
    const loaders = compiled ? scripts.filter((text) => ["\"", "'", "`", ".js"].some((end) => text.includes(`/${compiled}${end}`))) : [];
    const loaded = (key) => key.startsWith("file ") ? loaders.length > 0 :
      loaders.some((text) => new RegExp(`\\b${key.split(" ")[2]}\\b`, "u").test(text));
    const kept = /@(?:internal|public) \S|@feature \S/u.test(read(issue.file).slice(0, 2_000));
    problems.push(...reported.filter((key) => !loaded(key) && !(kept && key.startsWith("file "))));
  }
  return problems.sort();
}

/**
 * `@feature <id>` marks code that waits for a switch; the list must say so.
 * `@public <path>` names the tool that loads it; that file must still name it.
 * `@internal <why>` keeps a door only tests use, so it says what they need it for.
 */
export function noteProblems(files, {read, features, exists}) {
  const loaders = files.flatMap((file) => [...read(file).matchAll(/@public[ \t]+([\w./-]+\/[\w.-]+\.\w+)/gu)]
    .filter(([, loader]) => !exists(loader) || !read(loader).includes(path.basename(file).replace(/\.\w+$/u, "")))
    .map(([, loader]) => `${file}: @public names ${loader}, which ${exists(loader) ? "no longer loads it" : "does not exist"}`));
  const unexplained = files.filter((file) => /@internal(?!\s+(?:\S+\s+){2}\S)/u.test(read(file)))
    .map((file) => `${file}: @internal must say why its tests need it`);
  return loaders.concat(unexplained, files.flatMap((file) => [...read(file).matchAll(/@feature\b[ \t]*([\w-]*)/gu)].flatMap(([, id]) => {
    const state = features.get(id);
    if (state === undefined) return [`${file}: @feature ${id || "(no id)"} is not in tool/firebase/feature_states.json`];
    return state === "on" ? [`${file}: "${id}" is on, so remove @feature and use the code or delete it`] : [];
  })));
}

/** Findings new since the baseline, and baseline entries now fixed, within scope. */
export function compare({found, baseline, scope}) {
  const inScope = (key) => scope.includes(workspaceOf(key.split(" ")[1]));
  const known = new Set(baseline.filter(inScope));
  const current = new Set(found.filter(inScope));
  return {
    added: [...current].filter((key) => !known.has(key)),
    fixed: [...known].filter((key) => !current.has(key)),
  };
}

/** The baseline with this scope's fixed findings removed; refuses to grow. */
export function shrinkBaseline({baseline, added, fixed}) {
  assert.deepEqual(added, [], `The baseline only shrinks. Remove these new findings instead:\n${added.join("\n")}`);
  return baseline.filter((key) => !fixed.includes(key));
}

/**
 * What packages/web-ui offers and neither product takes is unused too. Knip
 * calls every export of an entry file used unless told otherwise, and stories
 * may still take one, so only the shipped run is told.
 */
function shippedConfig(directory) {
  const text = fs.readFileSync(configPath, "utf8");
  const start = "\"packages/web-ui\": {";
  assert.ok(text.includes(start), `${path.relative(repoRoot, configPath)} no longer has a packages/web-ui workspace.`);
  const file = path.join(directory, "knip.jsonc");
  fs.writeFileSync(file, text.replace(start, `${start}"includeEntryExports": true,`));
  return file;
}

function runKnip(scope, {shipped = false} = {}) {
  const binary = path.join(repoRoot, "node_modules", ".bin", "knip");
  assert.ok(fs.existsSync(binary), "Knip is not installed; run npm ci at the repository root.");
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "knip-"));
  const args = ["--config", shipped ? shippedConfig(directory) : configPath, "--reporter", "json", "--no-exit-code", "--no-progress",
    ...shipped ? ["--production", "--include", "files,exports"] : [],
    // A lane may own one side only; what ships is judged against every user of it.
    ...shipped ? [] : scope.flatMap((name) => ["--workspace", name])];
  const result = spawnSync(binary, args, {cwd: repoRoot, encoding: "utf8", maxBuffer: 64 * 1024 * 1024});
  fs.rmSync(directory, {recursive: true, force: true});
  assert.equal(result.status, 0, result.stderr || "Knip failed.");
  return JSON.parse(result.stdout);
}

const repoFiles = {
  read: (file) => fs.readFileSync(fromRepo(file), "utf8"),
  exists: (file) => fs.existsSync(fromRepo(file)),
};

function scriptTexts() {
  const {stdout} = spawnSync("git", ["ls-files", "tool", "functions/scripts", "operations"], {cwd: repoRoot, encoding: "utf8"});
  return stdout.split("\n").filter((file) => /\.[cm]?js$/u.test(file) && !/\.test\./u.test(file) && repoFiles.exists(file))
    .map(repoFiles.read).filter((text) => /\blib\b/u.test(text));
}

function notedFiles(scope) {
  const {stdout} = spawnSync("git", ["grep", "-lE", "@(public|feature|internal)([^a-zA-Z]|$)", "--", "functions/src", "website", "admin/src",
    "packages/web-ui/src", ":!*.test.*"], {cwd: repoRoot, encoding: "utf8"});
  return stdout.split("\n").filter((file) => /\.[cm]?[jt]sx?$/u.test(file) && scope.includes(workspaceOf(file)));
}

export function main(argv = process.argv.slice(2), {baselinePath = defaultBaselinePath, knip = runKnip,
  files = repoFiles, noted = notedFiles, scripts = scriptTexts} = {}) {
  const {values} = parseArgs({args: argv, options: {
    check: {type: "boolean"}, update: {type: "boolean"},
    workspace: {type: "string", multiple: true},
  }});
  assert.ok(values.check !== values.update, "Pass exactly one of --check or --update.");
  const scope = values.workspace?.length ? values.workspace : [...workspaces];
  for (const name of scope) assert.ok(workspaces.includes(name), `Unknown workspace: ${name}`);
  const document = JSON.parse(fs.readFileSync(baselinePath, "utf8"));
  const baseline = document.findings;
  const {added, fixed} = compare({found: findingKeys(knip(scope)), baseline, scope});
  if (values.update) {
    const findings = shrinkBaseline({baseline, added, fixed});
    fs.writeFileSync(baselinePath, `${JSON.stringify({...document, findings}, null, 2)}\n`);
    console.log(`Removed ${fixed.length} fixed findings from the baseline.`);
    return 0;
  }
  const features = new Map(JSON.parse(fs.readFileSync(featureListPath, "utf8")).features.map(({id, state}) => [id, state]));
  const shipped = [...shippedFindings(knip(scope, {shipped: true}), {...files, scripts: scripts()})
    .filter((key) => scope.includes(workspaceOf(key.split(" ")[1]))),
  ...noteProblems(noted(scope), {...files, features})];
  if (shipped.length) {
    console.error(`Only tests or stories use this code (Knip, without them):\n${shipped.join("\n")}\n` +
      "Read it for anything worth keeping, then remove it, or say why it stays: see the top of tool/audit/knip.jsonc.");
  }
  if (added.length) console.error(`New unused code or undeclared imports (Knip):\n${added.join("\n")}`);
  if (fixed.length) {
    console.error(`Fixed findings still listed in ${path.relative(repoRoot, baselinePath)}; ` +
      `run node tool/audit/check_unused_code.mjs --update${scope.map((name) => ` --workspace ${name}`).join("")}:\n` +
      fixed.join("\n"));
  }
  if (added.length || fixed.length || shipped.length) return 1;
  console.log(`Unused-code ratchet passed for ${scope.join(", ")}.`);
  return 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = main();
