#!/usr/bin/env node
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";
import {
  contextRootOf,
  placeContextPathIn,
  retiredContextsRoot,
  retiredPagesRoot,
  retiredRootLib,
} from "../lib/catch_source_roots.mjs";
import {renderSourceRootsDart, sourceRootsDartPath} from "./generate_source_roots.mjs";

const contextMapPath = "tool/architecture/context_map.json";
const specPath = "docs/app_architecture.md";
const specHeading = "## Bounded Context Contract";

const declaredLayers = new Set(["kernel", "platform", "context", "pages", "app"]);

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) runCli();

export function loadContextMap(source) {
  let map;
  try {
    map = JSON.parse(source);
  } catch (error) {
    throw new Error(`Context map ${contextMapPath} is invalid: ${error.message}`);
  }
  const contexts = map.contexts ?? [];
  const contextRank = new Map();
  for (const [index, context] of contexts.entries()) {
    if (!/^[a-z][a-z_]*$/u.test(context?.id ?? "")) {
      throw new Error(`Context map has an invalid context id: ${context?.id}`);
    }
    if (contextRank.has(context.id)) {
      throw new Error(`Context map declares ${context.id} twice.`);
    }
    if (typeof context.owns !== "string" || context.owns.trim() === "") {
      throw new Error(`Context ${context.id} must say what it owns.`);
    }
    // Every context is its own package, in packages/<package>/lib/; the name
    // is fixed so tools can derive it, and every root reader learns it from
    // this map. There is no packageless home: lib/contexts/ is retired.
    if (context.package !== `catch_${context.id}`) {
      throw new Error(`Context ${context.id} must name its package catch_${context.id}: ` +
        "every bounded context is its own package (docs/app_architecture.md, Adding a context).");
    }
    contextRank.set(context.id, index);
  }
  const roots = map.roots ?? {};
  if ("contexts" in roots) {
    throw new Error(`Context map root contexts is retired: every context names its package.`);
  }
  for (const root of ["pages", "kernel", "platform"]) {
    if (typeof roots[root] !== "string" || !roots[root].endsWith("/")) {
      throw new Error(`Context map root ${root} must be a folder ending in /.`);
    }
  }
  const legacy = [];
  const seen = new Set();
  for (const entry of map.legacy ?? []) {
    if (seen.has(entry.path)) {
      throw new Error(`Context map places ${entry.path} twice.`);
    }
    seen.add(entry.path);
    if (entry.context != null && !contextRank.has(entry.context)) {
      throw new Error(`${entry.path} names undeclared context ${entry.context}.`);
    }
    if (entry.context == null && !declaredLayers.has(entry.layer)) {
      throw new Error(`${entry.path} needs a declared context or layer.`);
    }
    checkMoveFields(entry);
    legacy.push(entry);
  }
  legacy.sort((a, b) => b.path.length - a.path.length);
  return {
    roots,
    contexts,
    contextRank,
    legacy,
    forbidLegacyContextFiles: map.forbidLegacyContextFiles === true,
  };
}

// A legacy entry may say where its files move ("moveTo") and which screen-move
// group moves them ("group"). The screen move retired with its last group
// (docs/app_architecture.md, Phase 4); the fields stay checked so a new
// legacy entry cannot name a destination no move may enter. A folder moves to
// a folder and a Dart file to a Dart file.
function checkMoveFields(entry) {
  const unknown = Object.keys(entry)
    .filter((key) => !["path", "context", "layer", "moveTo", "group"].includes(key));
  if (unknown.length > 0) {
    throw new Error(`${entry.path} has unknown field(s): ${unknown.join(", ")}.`);
  }
  if (entry.group != null) {
    if (typeof entry.group !== "string" || !/^[a-z0-9]+(?:-[a-z0-9]+)*$/u.test(entry.group)) {
      throw new Error(`${entry.path} needs a kebab-case group, not ${JSON.stringify(entry.group)}.`);
    }
    if (entry.moveTo == null) throw new Error(`${entry.path} has a group but no moveTo.`);
  }
  if (entry.moveTo == null) return;
  if (typeof entry.moveTo !== "string" || entry.moveTo === entry.path) {
    throw new Error(`${entry.path} needs a moveTo path that differs from its own.`);
  }
  const folder = entry.path.endsWith("/");
  if (!folder && !entry.path.endsWith(".dart")) {
    throw new Error(`${entry.path} must name a folder or a Dart file to carry a moveTo.`);
  }
  if (folder !== entry.moveTo.endsWith("/") || (!folder && !entry.moveTo.endsWith(".dart"))) {
    throw new Error(`${entry.path} must move to a ${folder ? "folder ending in /" : "Dart file"}, not ${entry.moveTo}.`);
  }
}

// Where a moveTo may point: an app package's lib/, a shared page, a
// context's actions/ or data/ folder, or the platform and test-support
// packages. A root test file (test/ or integration_test/) may also move into
// an app package's test/ or integration_test/ folder. Never the Widgetbook corpus sources packages/catch_pages/lib/startup/ and
// a context package's parts/, which a mechanical move cannot enter without new
// golden baselines.
export function checkMoveTargets({map, files}) {
  const appPackages = new Set(files
    .map((file) => /^apps\/([^/]+)\/pubspec\.yaml$/u.exec(file)?.[1])
    .filter(Boolean));
  const findings = [];
  for (const entry of map.legacy) {
    if (entry.moveTo == null) continue;
    const reason = moveTargetProblem(entry.moveTo, map, appPackages, entry.path);
    if (reason == null) continue;
    findings.push({
      rule: "moveToInvalid",
      path: contextMapPath,
      line: 1,
      reason: `${entry.path} moves to ${entry.moveTo}, but ${reason}`,
    });
  }
  return findings;
}

function moveTargetProblem(target, map, appPackages, source) {
  const app = /^apps\/([^/]+)\/lib\/./u.exec(target);
  if (app != null) {
    return appPackages.has(app[1]) ? null : `apps/${app[1]} has no pubspec.yaml`;
  }
  const appTest = /^apps\/([^/]+)\/(?:test|integration_test)\/./u.exec(target);
  if (appTest != null) {
    if (!/^(?:test|integration_test)\//u.test(source)) {
      return "only a root test file may move into an app's test/ or integration_test/ folder";
    }
    return appPackages.has(appTest[1]) ? null : `apps/${appTest[1]} has no pubspec.yaml`;
  }
  if (target.startsWith(map.roots.pages)) {
    if (target.startsWith(`${map.roots.pages}startup/`)) {
      return `${map.roots.pages}startup/ is a Widgetbook corpus source`;
    }
    return target.length > map.roots.pages.length ? null : "it names no page";
  }
  const context = placeContextPathIn(map, target);
  if (context != null) {
    return ["actions", "data"].includes(context.layer)
      ? null
      : "a move into a context goes to its actions/ or data/ folder";
  }
  if (/^packages\/(?:platform|catch_test_support)\/lib\/./u.test(target)) return null;
  return "a moveTo must sit under apps/<app>/lib/, packages/catch_pages/lib/, " +
    "packages/catch_<context>/lib/(actions|data)/ or packages/(platform|catch_test_support)/lib/, " +
    "or, for a root test file, apps/<app>/(test|integration_test)/";
}

// Returns where a lib/ path sits: {layer, context, legacy}. Target roots win;
// otherwise the longest legacy prefix decides. Legacy UI (presentation/ and
// shared/ folders) is app composition until it is redrawn into apps/.
export function placePath(relativePath, map) {
  const {roots} = map;
  const context = placeContextPathIn(map, relativePath);
  if (context != null) {
    return {layer: "context", context: context.context, legacy: false};
  }
  for (const layer of ["pages", "kernel", "platform"]) {
    if (relativePath.startsWith(roots[layer])) {
      return {layer, context: null, legacy: false};
    }
  }
  const entry = map.legacy.find((candidate) =>
    relativePath.startsWith(candidate.path));
  if (entry == null) return null;
  if (entry.context == null) {
    return {layer: entry.layer, context: null, legacy: true};
  }
  const isLegacyUi = /\/(?:presentation|shared)\//u.test(relativePath);
  return {
    layer: isLegacyUi ? "app" : "context",
    context: entry.context,
    legacy: true,
  };
}

// catch_ui_lints reads the context roots from a generated Dart mirror of this map.
export function checkSourceRootsMirror({source, map}) {
  if (source === renderSourceRootsDart(map)) return [];
  return [{
    path: sourceRootsDartPath,
    reason: "is stale; run node tool/architecture/generate_source_roots.mjs",
  }];
}

// The spec's context table must list the map's contexts, in order, with the
// same ownership sentence.
export function checkSpecTable({source, map}) {
  const finding = (reason) => [{rule: "specOutOfSync", path: specPath, line: 1, reason}];
  if (source == null) return finding(`${specPath} is missing`);
  const start = source.indexOf(`\n${specHeading}\n`);
  if (start < 0) return finding(`${specPath} has no "${specHeading}" section`);
  const end = source.indexOf("\n## ", start + specHeading.length + 2);
  const section = source.slice(start, end < 0 ? source.length : end);
  const rows = [...section.matchAll(/^\|\s*(\d+)\s*\|\s*`([a-z_]+)`\s*\|\s*(.+?)\s*\|\s*$/gmu)]
    .map((match) => `${match[1]} ${match[2]}: ${match[3]}`);
  const expected = [...map.contexts.entries()]
    .map(([index, context]) => `${index + 1} ${context.id}: ${context.owns}`);
  const missing = expected.filter((row) => !rows.includes(row));
  const extra = rows.filter((row) => !expected.includes(row));
  if (missing.length === 0 && extra.length === 0) return [];
  return finding(`the context table in "${specHeading}" disagrees with ${contextMapPath}; expected ${missing.join("; ") || "nothing"}; found extra ${extra.join("; ") || "nothing"}`);
}

// Every root and legacy entry must still place at least one tracked file. A
// folder that moved or was deleted leaves an entry that silently places
// nothing, so a stale map reads as a live one.
export function checkMappedPaths({map, files}) {
  const entries = [
    ...Object.entries(map.roots).map(([root, rootPath]) =>
      ({path: rootPath, label: `root ${root}`})),
    ...map.legacy.map((entry) => ({path: entry.path, label: "legacy entry"})),
  ];
  return entries
    .filter(({path: mappedPath}) =>
      !files.some((file) => file.startsWith(mappedPath)))
    .map(({path: mappedPath, label}) => ({
      rule: "mappedPathMissing",
      path: contextMapPath,
      line: 1,
      reason: `${label} ${mappedPath} matches no tracked file; remove it or ` +
        "point it at the folder's new home",
    }));
}

// lib/contexts/ is retired: every bounded context is its own package (#1481),
// so any file under it fails, with no exceptions. A file for a declared
// context belongs in that context's package; one for a new context starts as
// a package (docs/app_architecture.md, Adding a context).
export function checkRetiredContextsRoot({map, files}) {
  return files
    .filter((file) => file.startsWith(retiredContextsRoot))
    .map((file) => {
      const [id, ...rest] = file.slice(retiredContextsRoot.length).split("/");
      const declared = map.contextRank.has(id);
      const home = declared ? `${contextRootOf(map, id)}${rest.join("/")}` : `packages/catch_${id}/lib/${rest.join("/")}`;
      return {
        rule: "retiredContextsRoot",
        path: file,
        line: 1,
        reason: `${retiredContextsRoot} is retired: every bounded context is its own package. ` +
          (declared
            ? `Move this file to ${home}.`
            : `Scaffold packages/catch_${id}/ with node tool/architecture/promote_context_package.mjs ` +
              `--apply --context ${id} --owns "<what it owns>", which also declares it in ${contextMapPath}, ` +
              `then move this file to ${home}.`) +
          " See docs/app_architecture.md, Adding a context.",
      };
    });
}

// The rule holds once the map's pages root has left lib/, as it has in the
// real map; a synthetic map that still places pages there is not held to it.
export function checkRetiredRootLib({map, files}) {
  if (map.roots.pages.startsWith(retiredRootLib)) return [];
  return files
    .filter((file) => file.startsWith(retiredRootLib) && !file.startsWith(retiredContextsRoot))
    .map((file) => ({
      rule: "retiredRootLib",
      path: file,
      line: 1,
      reason: `${retiredRootLib} is retired: the root package holds no library code, and no app depends on it. ` +
        (file.startsWith(retiredPagesRoot)
          ? `Move this file to ${map.roots.pages}${file.slice(retiredPagesRoot.length)}.`
          : `Shared pages live in ${map.roots.pages}, each bounded context in packages/catch_<context>/lib/ ` +
            "and screens in apps/<app>/lib/.") +
        " See docs/app_architecture.md, Adding a context.",
    }));
}

// Legacy entries sit one per line with a blank line between neighbours, so
// two moves that each drop an entry never edit adjacent lines and their pull
// requests merge without conflict (tool/architecture/lib/dart_moves.mjs,
// pruneLegacyEntries).
export function checkLegacyLayout(source) {
  const lines = source.split("\n");
  const start = lines.findIndex((line) => line.trim() === '"legacy": [');
  if (start < 0) return [];
  const findings = [];
  for (let index = start + 1; index < lines.length && lines[index].trim() !== "]"; index += 1) {
    const line = lines[index].trim();
    if (line === "") continue;
    const next = lines[index + 1]?.trim();
    if (!/^\{"path": .*\},?$/u.test(line)) {
      findings.push({rule: "legacyLayout", path: contextMapPath, line: index + 1,
        reason: "each legacy entry must be one JSON object on its own line"});
    } else if (next !== "" && next !== "]") {
      findings.push({rule: "legacyLayout", path: contextMapPath, line: index + 1,
        reason: "put a blank line after each legacy entry, so parallel moves never edit adjacent lines"});
    }
  }
  return findings;
}

// What the analyzer cannot see from one file: that the map itself is well
// formed, that every path it places exists, that every moveTo is a valid
// destination, and that the spec agrees with it. Placement and import order are
// catch_arch_* lints in packages/catch_ui_lints.
export function scanContextMap({snapshot}) {
  if (snapshot == null || typeof snapshot.readTexts !== "function" ||
      !Array.isArray(snapshot.files)) {
    throw new Error("Context map check requires a repository snapshot.");
  }
  const sources = snapshot.readTexts([contextMapPath, specPath, sourceRootsDartPath]);
  const mapSource = sources.get(contextMapPath);
  if (mapSource == null) {
    throw new Error(`Required repository path is missing: ${contextMapPath}`);
  }
  const map = loadContextMap(mapSource);
  return {
    contexts: map.contexts.length,
    findings: [
      ...checkLegacyLayout(mapSource),
      ...checkMappedPaths({map, files: snapshot.files}),
      ...checkRetiredContextsRoot({map, files: snapshot.files}),
      ...checkRetiredRootLib({map, files: snapshot.files}),
      ...checkMoveTargets({map, files: snapshot.files}),
      ...checkSpecTable({source: sources.get(specPath), map}),
      ...checkSourceRootsMirror({source: sources.get(sourceRootsDartPath), map}),
    ],
  };
}

function printHelp() {
  console.log(`Usage:
  node tool/architecture/check_context_map.mjs
  node tool/architecture/check_context_map.mjs --json

Checks that ${contextMapPath} is well formed (legacy entries one per line,
with a blank line between neighbours), that every context names its package,
that no file sits under the retired ${retiredContextsRoot}, that every root and legacy
path in it still matches a tracked file, that every moveTo points where a
screen move may land, and that the context table in
${specPath} matches it. Where each file sits and which imports it may make are
catch_arch_* lints in packages/catch_ui_lints, which read the same map.`);
}

function runCli() {
  const args = process.argv.slice(2);
  if (args.includes("--help") || args.includes("-h")) {
    printHelp();
    return;
  }
  const unknown = args.find((arg) => arg !== "--json");
  if (unknown != null) {
    console.error(`Unknown argument: ${unknown}`);
    process.exit(2);
  }
  const result = scanContextMap({snapshot: createRepositorySnapshot({root: fromRepo()})});
  if (args.includes("--json")) console.log(JSON.stringify(result, null, 2));
  if (result.findings.length > 0) {
    if (!args.includes("--json")) {
      console.error(`Context map check failed (${result.findings.length} finding(s)).`);
      for (const finding of result.findings) {
        console.error(`- ${finding.path}: ${finding.reason}`);
      }
    }
    process.exit(1);
  }
  if (!args.includes("--json")) {
    console.log(`Context map check passed (${result.contexts} contexts agree with ${specPath}).`);
  }
}
