#!/usr/bin/env node
// Writes the export list of package:catch_ui from the libraries themselves, so
// a lane that adds a component adds its file and nothing else
// (docs/plans/parallel_lane_shared_files.md, "Barrel").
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
// --check fails when the barrel differs from a fresh run.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

import {repoRoot} from "../lib/repo_paths.mjs";

export const packageLib = "packages/catch_ui/lib";
export const barrelPath = `${packageLib}/catch_ui.dart`;
const sourceRoot = `${packageLib}/src`;
const generatedRoot = `${sourceRoot}/generated/`;
const lineLength = 80;

const barrelHead = [
  "/// Catch shared presentation foundations, primitives, and components.",
  "library;",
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
    exports.push({uri: relative, clause: marker.clause ?? null});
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

/** The barrel's full text. */
export function renderBarrel(exports) {
  return `${[...barrelHead, ...exports.map(formatExport)].join("\n")}\n`;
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

export function runBarrel({root = repoRoot, check = false} = {}) {
  const expected = renderBarrel(barrelExports({root}));
  const file = path.join(root, barrelPath);
  const current = fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null;
  if (check) {
    if (current === expected) return {ok: true, message: `${barrelPath} is current.`};
    return {ok: false, message: [
      `${barrelPath} is ${current == null ? "missing" : "stale"}; run node tool/design/generate_catch_ui_barrel.mjs.`,
      ...(current == null ? [] : exportDifference(current, expected)),
      "A library that is not public starts with `// catch_ui: internal`; one that exports only some names starts with `// catch_ui: export show A, B` (or `hide`).",
    ].join("\n")};
  }
  if (current !== expected) fs.writeFileSync(file, expected);
  return {ok: true, message: current === expected ? `${barrelPath} is current.` : `Wrote ${barrelPath}.`};
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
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
