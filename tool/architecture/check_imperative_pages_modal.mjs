#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {screenSourceRoots} from "../lib/flutter_source_roots.mjs";
import {fromRepo} from "../lib/repo_paths.mjs";

// A page that belongs in the app's map opens by name from the route table,
// so a link, a restore and Back all reach it. A raw MaterialPageRoute is for
// a modal moment over the current page: a full-screen dialog, or a page on
// the root navigator above the shell. Anything else says why it stays in
// place, next to the push.
const construction = /\bMaterialPageRoute\s*(?:<[^<>()]*>)?\s*\(/gu;
const fullscreenDialog = /\bfullscreenDialog\s*:\s*true\b/u;
const rootNavigator = /\brootNavigator\s*:\s*true\b/u;
const inPlaceMarker = /^[ \t]*\/\/[ \t]*page-route:[ \t]*in-place[ \t]+--[ \t]+\S/u;
const markerReach = 3;

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) runCli();

export function scanImperativePages({root}) {
  const files = screenSourceRoots(root).flatMap((sourceRoot) =>
    collectDartFiles(path.join(root, sourceRoot)),
  );
  const findings = [];
  let pageRoutes = 0;
  let inPlace = 0;
  for (const file of files) {
    const source = fs.readFileSync(file, "utf8");
    const relativePath = normalizePath(path.relative(root, file));
    const result = scanFile({relativePath, source});
    pageRoutes += result.pageRoutes;
    inPlace += result.inPlace;
    findings.push(...result.findings);
  }
  return {checkedFiles: files.length, pageRoutes, inPlace, findings};
}

export function scanFile({relativePath, source}) {
  const findings = [];
  const lines = source.split("\n");
  let pageRoutes = 0;
  let inPlace = 0;
  for (const match of source.matchAll(construction)) {
    pageRoutes += 1;
    const open = (match.index ?? 0) + match[0].length - 1;
    const args = source.slice(open, closingParen(source, open) + 1);
    if (fullscreenDialog.test(args)) continue;
    if (rootNavigator.test(statementBefore(source, match.index ?? 0))) continue;
    const line = lineForOffset(source, match.index ?? 0);
    const reach = lines.slice(Math.max(0, line - 1 - markerReach), line - 1);
    if (reach.some((text) => inPlaceMarker.test(text))) {
      inPlace += 1;
      continue;
    }
    findings.push({
      rule: "PAGE-ROUTE-001",
      path: relativePath,
      line,
      reason:
        "a page opens by name from the route table; a raw MaterialPageRoute is only for a modal moment (fullscreenDialog: true, or the root navigator), or says `// page-route: in-place -- <why>` just above it",
    });
  }
  return {pageRoutes, inPlace, findings};
}

function closingParen(source, open) {
  let depth = 0;
  for (let index = open; index < source.length; index += 1) {
    const char = source[index];
    if (char === "(") depth += 1;
    else if (char === ")") {
      depth -= 1;
      if (depth === 0) return index;
    }
  }
  return source.length - 1;
}

// The push expression the route is handed to: back to the statement start.
function statementBefore(source, offset) {
  const start = Math.max(
    source.lastIndexOf(";", offset),
    source.lastIndexOf("{", offset),
    source.lastIndexOf("=>", offset),
  );
  return source.slice(start + 1, offset);
}

function collectDartFiles(root) {
  if (!fs.existsSync(root)) return [];
  const files = [];
  const walk = (directory) => {
    for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
      const absolutePath = path.join(directory, entry.name);
      if (entry.isDirectory()) walk(absolutePath);
      else if (entry.isFile()) files.push(absolutePath);
    }
  };
  walk(root);
  return files
    .filter((file) => file.endsWith(".dart"))
    .filter((file) => !/\.(?:g|freezed)\.dart$/u.test(file))
    .sort((a, b) => a.localeCompare(b));
}

function lineForOffset(source, offset) {
  return source.slice(0, offset).split("\n").length;
}

function normalizePath(filePath) {
  return filePath.split(path.sep).join("/");
}

function runCli() {
  const args = process.argv.slice(2);
  if (args.includes("--help") || args.includes("-h")) {
    console.log(`Usage:
  node tool/architecture/check_imperative_pages_modal.mjs [--json]

Checks that every raw MaterialPageRoute in lib/**, packages/platform/lib/**,
the context packages and apps/*/lib/** is a modal moment (fullscreenDialog:
true, or pushed on the root navigator) or carries
\`// page-route: in-place -- <why>\` within three lines above it. Pages that
belong in the app's map open by name from the route table.`);
    return;
  }
  const unknown = args.filter((arg) => arg !== "--json");
  if (unknown.length > 0) {
    console.error(`Unknown argument: ${unknown[0]}`);
    process.exit(2);
  }
  const result = scanImperativePages({root: fromRepo()});
  if (args.includes("--json")) console.log(JSON.stringify(result, null, 2));
  if (result.findings.length > 0) {
    if (!args.includes("--json")) {
      console.error(
        `Imperative page check failed (${result.findings.length} finding(s)).`,
      );
      for (const finding of result.findings) {
        console.error(`- ${finding.path}:${finding.line} ${finding.rule}: ${finding.reason}`);
      }
    }
    process.exit(1);
  }
  if (result.pageRoutes === 0) {
    console.error("Imperative page check found no MaterialPageRoute; the scan roots are wrong.");
    process.exit(1);
  }
  if (!args.includes("--json")) {
    console.log(
      `Imperative page check passed (${result.pageRoutes} raw page routes, ${result.inPlace} marked in place, in ${result.checkedFiles} Dart files).`,
    );
  }
}
