#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {screenSourceRoots} from "../lib/flutter_source_roots.mjs";
import {fromRepo} from "../lib/repo_paths.mjs";

// A screen with peer views switches them in one way: its RouteView and
// switchRouteView (packages/platform/lib/routing/route_view.dart). A screen
// whose views have no link to live in says so in its own file.
const viewScreen = /\bCatchViewScreen\s*</u;
const routedSwitch = /\bswitchRouteView\s*\(/u;
const localMarker = /^[ \t]*\/\/[ \t]*view-switch:[ \t]*local[ \t]+--[ \t]+\S/mu;
const handRolledHelper =
  /^\s*(?:void|bool|Future<void>)\s+(open\w*View)\s*\(/gmu;

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) runCli();

export function scanRouteViewSwitch({root}) {
  const files = screenSourceRoots(root).flatMap((sourceRoot) =>
    collectDartFiles(path.join(root, sourceRoot)),
  );
  const findings = [];
  let viewScreens = 0;
  for (const file of files) {
    const source = fs.readFileSync(file, "utf8");
    const relativePath = normalizePath(path.relative(root, file));
    if (viewScreen.test(source)) viewScreens += 1;
    findings.push(...scanFile({relativePath, source}));
  }
  return {checkedFiles: files.length, viewScreens, findings};
}

export function scanFile({relativePath, source}) {
  const findings = [];
  const match = viewScreen.exec(source);
  if (match && !routedSwitch.test(source) && !localMarker.test(source)) {
    findings.push({
      rule: "VIEW-SWITCH-001",
      path: relativePath,
      line: lineForOffset(source, match.index),
      reason:
        "a CatchViewScreen switches its view with switchRouteView and the screen's RouteView, or says `// view-switch: local -- <why>` when its views have no link",
    });
  }
  for (const helper of source.matchAll(handRolledHelper)) {
    findings.push({
      rule: "VIEW-SWITCH-002",
      path: relativePath,
      line: lineForOffset(source, helper.index ?? 0),
      reason: `${helper[1]} hand-rolls a view switch; declare a RouteView and call switchRouteView`,
    });
  }
  return findings;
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
  node tool/architecture/check_route_view_switch.mjs [--json]

Checks that every CatchViewScreen in lib/**, packages/platform/lib/**, the
context packages and apps/*/lib/** switches views through switchRouteView and
a RouteView (or marks itself \`// view-switch: local -- <why>\`), and that no
hand-rolled open*View helper returns.`);
    return;
  }
  const unknown = args.filter((arg) => arg !== "--json");
  if (unknown.length > 0) {
    console.error(`Unknown argument: ${unknown[0]}`);
    process.exit(2);
  }
  const result = scanRouteViewSwitch({root: fromRepo()});
  if (args.includes("--json")) console.log(JSON.stringify(result, null, 2));
  if (result.findings.length > 0) {
    if (!args.includes("--json")) {
      console.error(
        `Route view switch check failed (${result.findings.length} finding(s)).`,
      );
      for (const finding of result.findings) {
        console.error(`- ${finding.path}:${finding.line} ${finding.rule}: ${finding.reason}`);
      }
    }
    process.exit(1);
  }
  if (result.viewScreens === 0) {
    console.error("Route view switch check found no CatchViewScreen; the scan roots are wrong.");
    process.exit(1);
  }
  if (!args.includes("--json")) {
    console.log(
      `Route view switch check passed (${result.viewScreens} view screens in ${result.checkedFiles} Dart files).`,
    );
  }
}
