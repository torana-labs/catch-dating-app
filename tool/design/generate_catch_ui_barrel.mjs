#!/usr/bin/env node
// Writes the export list of package:catch_ui from the libraries themselves, so
// a lane that adds a component adds its file and nothing else
// (docs/plans/parallel_lane_shared_files.md, "Barrel").
//
// The public barrel, packages/catch_ui/lib/catch_ui.dart, is a tracked stub
// that exports packages/catch_ui/lib/src/generated/catch_ui_exports.dart. That
// file is written here and never committed, so no lane edits a shared list.
//
// Every library under packages/catch_ui/lib/src/ is exported, sorted by path,
// except:
// - `part of` files, which their library exports;
// - generated `.g.dart` and `.freezed.dart` files, which their hand-written
//   library reaches;
// - libraries whose leading comment block holds `// catch_ui: internal`.
// A leading `// catch_ui: export show A, B` (or `hide x`) line exports the
// library with that clause. The leading comment block is every line before the
// first directive or declaration, so a generator's "do not edit" header and a
// marker can share it.
//
// --check fails when the stub or the export list differs from a fresh run.
// Tools that follow the barrel read the export list through packageSource, so
// they need no generated file on disk.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

import {repoRoot} from "../lib/repo_paths.mjs";

export const packageLib = "packages/catch_ui/lib";
export const barrelPath = `${packageLib}/catch_ui.dart`;
const sourceRoot = `${packageLib}/src`;
const generatedRoot = `${sourceRoot}/generated/`;
export const exportsPath = `${generatedRoot}catch_ui_exports.dart`;
export const generateCommand = "node tool/design/generate_catch_ui_barrel.mjs";
const lineLength = 80;

// The tracked barrel. No lane edits it: a new library is exported through the
// generated list.
export const barrelStub = `/// Catch shared presentation foundations, primitives, and components.
/// If the export below is missing or stale, run:
///   ${generateCommand}
library;

export 'src/generated/catch_ui_exports.dart';
`;

const exportsHead = [
  `// Written by ${generateCommand} from the libraries`,
  "// under packages/catch_ui/lib/src. Not committed; do not edit.",
  "",
];

const markerPattern = /^\/\/\s*catch_ui:\s*(.*?)\s*$/u;

/**
 * What a library's leading comment block declares: `{internal: true}`,
 * `{clause: "show A, B"}`, or `{}` for a plain export. Throws on a marker it
 * does not understand, so a typo cannot quietly drop a library.
 */
export function libraryMarker(source, file = "library") {
  const declared = [];
  for (const line of source.split("\n")) {
    const trimmed = line.trim();
    if (trimmed !== "" && !trimmed.startsWith("//")) break;
    const marker = markerPattern.exec(trimmed);
    if (marker) declared.push(marker[1]);
  }
  if (declared.length > 1) throw new Error(`${file}: one catch_ui marker per library, found ${declared.length}.`);
  if (declared.length === 0) return {};
  const [marker] = declared;
  if (marker === "internal") return {internal: true};
  const clause = /^export\s+((?:show|hide)\s+[A-Za-z_$][\w$]*(?:\s*,\s*[A-Za-z_$][\w$]*)*)$/u.exec(marker);
  if (clause) return {clause: clause[1].replace(/\s*,\s*/gu, ", ").replace(/\s+/gu, " ")};
  throw new Error(`${file}: unknown catch_ui marker "${marker}"; use "internal" or "export show|hide <names>".`);
}

/** Whether a Dart source is a part of another library. */
export function isPart(source) {
  return /^\s*part\s+of\b/mu.test(source);
}

/** The exports of every library under lib/src, in barrel order. */
export function barrelExports({root = repoRoot} = {}) {
  const exports = [];
  for (const file of dartFiles(path.join(root, sourceRoot))) {
    const relative = path.relative(path.join(root, packageLib), file).split(path.sep).join("/");
    if (`${packageLib}/${relative}`.startsWith(generatedRoot)) continue;
    if (/\.(?:g|freezed)\.dart$/u.test(relative)) continue;
    const source = fs.readFileSync(file, "utf8");
    if (isPart(source)) continue;
    const marker = libraryMarker(source, `${packageLib}/${relative}`);
    if (marker.internal) continue;
    // Relative to lib/src/generated/, where the export list lives.
    exports.push({uri: `../${relative.slice("src/".length)}`, clause: marker.clause ?? null});
  }
  return exports.sort((a, b) => (a.uri < b.uri ? -1 : a.uri > b.uri ? 1 : 0));
}

/** One export directive as `dart format` lays it out. */
export function formatExport({uri, clause}) {
  const head = `export '${uri}'`;
  const flat = `${head}${clause ? ` ${clause}` : ""};`;
  if (flat.length <= lineLength || !clause) return flat;
  const wrapped = `    ${clause};`;
  if (wrapped.length <= lineLength) return `${head}\n${wrapped}`;
  const [keyword, ...rest] = clause.split(" ");
  const names = rest.join(" ").split(", ");
  return [head, `    ${keyword}`, ...names.map((name, index) =>
    `        ${name}${index === names.length - 1 ? ";" : ","}`)].join("\n");
}

/** The export list's full text. */
export function renderExports(exports) {
  return `${[...exportsHead, ...exports.map(formatExport)].join("\n")}\n`;
}

/**
 * A catch_ui file's text as the analyzer sees it, by repository path: the
 * export list is rendered fresh, so a reader needs no generated file. Null
 * when the file does not exist.
 */
export function packageSource(root, file) {
  if (file === exportsPath) return renderExports(barrelExports({root}));
  const absolute = path.join(root, file);
  return fs.existsSync(absolute) ? fs.readFileSync(absolute, "utf8") : null;
}

function dartFiles(directory) {
  if (!fs.existsSync(directory)) return [];
  return fs.readdirSync(directory, {withFileTypes: true}).flatMap((entry) => {
    const child = path.join(directory, entry.name);
    if (entry.isDirectory()) return dartFiles(child);
    return entry.name.endsWith(".dart") ? [child] : [];
  });
}

// The export directives one barrel has and the other lacks, one per line.
function exportDifference(current, expected) {
  const directives = (text) => new Set(text.replace(/\n {4}/gu, " ").replace(/\s+/gu, " ")
    .split(";").map((part) => part.trim()).filter((part) => part.startsWith("export ")));
  const have = directives(current);
  const want = directives(expected);
  return [
    ...[...want].filter((line) => !have.has(line)).map((line) => `  + ${line};`),
    ...[...have].filter((line) => !want.has(line)).map((line) => `  - ${line};`),
  ];
}

function readOrNull(file) {
  return fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null;
}

const markerHint = "A library that is not public starts with `// catch_ui: internal`; one that exports only some names starts with `// catch_ui: export show A, B` (or `hide`).";

export function runBarrel({root = repoRoot, check = false} = {}) {
  const expected = renderExports(barrelExports({root}));
  const stubFile = path.join(root, barrelPath);
  const exportsFile = path.join(root, exportsPath);
  const stub = readOrNull(stubFile);
  const current = readOrNull(exportsFile);
  // The stub is tracked, so no run rewrites it: a write would hide a hand edit
  // from the --check that follows it in CI. A differing stub fails both modes.
  const stubProblems = stub === barrelStub ? [] : [
    `${barrelPath} is not the stub: it holds only the export of src/generated/catch_ui_exports.dart.`,
    ...(stub == null ? [] : exportDifference(stub, barrelStub)),
    "A new library needs no line there: every library under lib/src is exported unless it is marked.",
    `Restore it with git checkout origin/main -- ${barrelPath}.`,
  ];
  if (check) {
    const problems = [...stubProblems];
    if (current !== expected) {
      problems.push(`${exportsPath} is ${current == null ? "missing" : "stale"}; run ${generateCommand}.`,
        ...(current == null ? [] : exportDifference(current, expected)));
    }
    if (problems.length === 0) return {ok: true, message: `${barrelPath} and ${exportsPath} are current.`};
    // The markers explain a list that differs, not one that was never written.
    const stale = current != null && current !== expected;
    return {ok: false, message: [...problems, ...(stale ? [markerHint] : [])].join("\n")};
  }
  if (current !== expected) {
    fs.mkdirSync(path.dirname(exportsFile), {recursive: true});
    fs.writeFileSync(exportsFile, expected);
  }
  const wrote = current === expected ? `${exportsPath} is current.` : `Wrote ${exportsPath}.`;
  if (stubProblems.length > 0) return {ok: false, message: [wrote, ...stubProblems].join("\n")};
  return {ok: true, message: wrote};
}

/**
 * Null when the barrel stub and its export list are current, else the message
 * that names the command to run. Entry points that run Dart call this first,
 * so a missing export list fails in one line, not as a wall of undefined
 * names. A checkout without catch_ui has nothing to check.
 */
export function barrelProblem({root = repoRoot} = {}) {
  if (!fs.existsSync(path.join(root, barrelPath))) return null;
  const result = runBarrel({root, check: true});
  return result.ok ? null : result.message;
}

// Real paths, so a run through a symlink (macOS /var, say) is not a silent no-op.
const realPath = (file) => { try { return fs.realpathSync(file); } catch { return path.resolve(file); } };
if (process.argv[1] && realPath(process.argv[1]) === realPath(fileURLToPath(import.meta.url))) {
  const args = process.argv.slice(2);
  const unknown = args.filter((argument) => argument !== "--check");
  if (unknown.length > 0) {
    console.error(`Unknown argument: ${unknown[0]}\nUsage: node tool/design/generate_catch_ui_barrel.mjs [--check]`);
    process.exit(64);
  }
  try {
    const result = runBarrel({check: args.includes("--check")});
    (result.ok ? console.log : console.error)(result.message);
    process.exit(result.ok ? 0 : 1);
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
