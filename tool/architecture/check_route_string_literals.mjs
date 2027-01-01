#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {screenSourceRoots} from "../lib/flutter_source_roots.mjs";
import {fromRepo} from "../lib/repo_paths.mjs";

const navigationMethods = "go|push|replace|pushReplacement";
const optionalTypeArgs = String.raw`(?:<[^>\n]+>)?`;
const rawRouteCallPatterns = [
  new RegExp(
    String.raw`\bcontext\.(?:${navigationMethods})${optionalTypeArgs}\s*\(\s*(['"])(/[^'"]*)\1`,
    "gmu",
  ),
  new RegExp(
    String.raw`\bGoRouter\.(?:of|maybeOf)\s*\(\s*context\s*\)\s*\??\.(?:${navigationMethods})${optionalTypeArgs}\s*\(\s*(['"])(/[^'"]*)\1`,
    "gmu",
  ),
  new RegExp(
    String.raw`\b(?:router|goRouter|appRouter)\??\.(?:${navigationMethods})${optionalTypeArgs}\s*\(\s*(['"])(/[^'"]*)\1`,
    "gmu",
  ),
];

// The Host app opens and closes a page one way
// (apps/host/lib/routing/host_navigation_workspace.dart). A line above the call
// saying `// page-route: replaces -- <why>` or `// page-route: closes -- <why>`
// is an exception, as `in-place` is in check_imperative_pages_modal.mjs.
const hostRules = [
  {
    rule: "opensInPlace",
    marker: "replaces",
    pattern: new RegExp(
      String.raw`\b(?:context|router|goRouter|GoRouter\.of\s*\(\s*context\s*\))\s*\??\.go(?:Named)?${optionalTypeArgs}\s*\(`,
      "gmu",
    ),
    applies: () => true,
    reason:
      "this replaces the page someone is on, so nothing slides in and Back cannot return: open a page with context.pushNamed, or go to a tab or first screen with hostSwitchTo",
  },
  {
    rule: "closesItself",
    marker: "closes",
    pattern:
      /\bNavigator\s*\.\s*(?:of\s*\(\s*context\s*\)\s*\.\s*(?:pop|maybePop)|(?:pop|maybePop)\s*\(\s*context)\b|\bcontext\s*\.\s*(?:pop|canPop)\s*\(/gmu,
    applies: (relativePath) => relativePath.endsWith("_screen.dart"),
    reason:
      "a page opened from another tab is alone on its Navigator, so this does nothing: leave the bar's Back to CatchTopBarBack, and call hostWorkspaceBack or hostWorkspaceDone elsewhere (a sheet pops its own builder's context, named sheetContext)",
  },
];

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) runCli();

export function scanRouteStringLiterals({root}) {
  const files = screenSourceRoots(root)
    .flatMap((sourceRoot) => collectDartFiles(path.join(root, sourceRoot)));
  const checkedFiles = files.filter((file) => {
    const relativePath = normalizePath(path.relative(root, file));
    return !isRoutingFile(relativePath);
  });
  const findings = [];

  for (const file of checkedFiles) {
    const source = fs.readFileSync(file, "utf8");
    const relativePath = normalizePath(path.relative(root, file));
    findings.push(...scanFile({relativePath, source}));
  }

  return {
    checkedFiles: checkedFiles.length,
    findings,
  };
}

export function scanFile({relativePath, source}) {
  if (isRoutingFile(relativePath)) return [];

  const findings = [];
  for (const pattern of rawRouteCallPatterns) {
    for (const match of source.matchAll(pattern)) {
      const offset = match.index ?? 0;
      findings.push({
        rule: "rawRouteStringLiteral",
        path: relativePath,
        line: lineForOffset(source, offset),
        route: match[2],
        expression: compactExpression(match[0]),
        reason:
          "navigation outside packages/catch_pages/lib/frame/routing must use named routes or route constants instead of raw path strings",
      });
    }
  }
  // A link or a notification opens a page with nothing under it, and popping
  // that throws. `context.pop(result)` closes a sheet, which always has one.
  for (const match of source.matchAll(/\bcontext\.pop\(\)/gu)) {
    const offset = match.index ?? 0;
    if (/canPop\(\)[^;]{0,40}$/u.test(source.slice(0, offset))) continue;
    findings.push({
      rule: "uncheckedBack",
      path: relativePath,
      line: lineForOffset(source, offset),
      route: "context.pop()",
      expression: compactExpression(match[0]),
      reason: "a page opened by a link has nothing under it: check context.canPop() and otherwise go to its parent (hostWorkspaceBack in the Host app)",
    });
  }
  findings.push(...scanHostNavigation({relativePath, source}));
  return findings.sort(
    (a, b) => a.line - b.line || a.expression.localeCompare(b.expression),
  );
}

function scanHostNavigation({relativePath, source}) {
  if (
    !relativePath.startsWith("apps/host/lib/") ||
    relativePath.startsWith("apps/host/lib/routing/")
  ) {
    return [];
  }
  const lines = source.split("\n");
  const findings = [];
  for (const {rule, marker, pattern, applies, reason} of hostRules) {
    if (!applies(relativePath)) continue;
    for (const match of source.matchAll(pattern)) {
      const line = lineForOffset(source, match.index ?? 0);
      if (/^\s*\/\//u.test(lines[line - 1])) continue;
      if (hasMarker(lines, line - 1, marker)) continue;
      findings.push({
        rule,
        path: relativePath,
        line,
        route: compactExpression(match[0]),
        expression: compactExpression(match[0]),
        reason,
      });
    }
  }
  return findings;
}

/// Whether the comment right above [index] names [marker] and says why.
function hasMarker(lines, index, marker) {
  for (let at = index - 1; at >= 0; at -= 1) {
    const comment = lines[at].match(/^\s*\/\/\s*(.*)$/u);
    if (comment == null) return false;
    if (comment[1].startsWith(`page-route: ${marker} -- `)) return true;
  }
  return false;
}

function collectDartFiles(root) {
  if (!fs.existsSync(root)) return [];
  const files = [];
  walk(root, files);
  return files
    .filter((file) => file.endsWith(".dart"))
    .filter((file) => !file.endsWith(".g.dart"))
    .filter((file) => !file.endsWith(".freezed.dart"))
    .sort((a, b) => a.localeCompare(b));
}

function walk(directory, files) {
  for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
    const absolutePath = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      walk(absolutePath, files);
    } else if (entry.isFile()) {
      files.push(absolutePath);
    }
  }
}

function isRoutingFile(relativePath) {
  return normalizePath(relativePath).startsWith("packages/catch_pages/lib/frame/routing/");
}

function lineForOffset(source, offset) {
  let line = 1;
  for (let index = 0; index < offset; index += 1) {
    if (source.charCodeAt(index) === 10) line += 1;
  }
  return line;
}

function compactExpression(expression) {
  return expression.replace(/\s+/gu, " ").trim();
}

function normalizePath(filePath) {
  return filePath.split(path.sep).join("/");
}

function parseArgs(rawArgs) {
  const parsed = {
    help: false,
    json: false,
    root: null,
  };

  for (let index = 0; index < rawArgs.length; index += 1) {
    const arg = rawArgs[index];
    if (arg === "--help" || arg === "-h") {
      parsed.help = true;
    } else if (arg === "--json") {
      parsed.json = true;
    } else if (arg === "--root") {
      parsed.root = requireValue(rawArgs, (index += 1), arg);
    } else {
      console.error(`Unknown argument: ${arg}`);
      process.exit(2);
    }
  }

  return parsed;
}

function requireValue(argsList, index, flag) {
  const value = argsList[index];
  if (value == null || value.startsWith("--")) {
    console.error(`Missing value for ${flag}`);
    process.exit(2);
  }
  return path.resolve(value);
}

function printFindings(result) {
  console.error(
    `Route string literal check failed (${result.findings.length} finding(s)).`,
  );
  for (const finding of result.findings) {
    console.error(`- ${finding.path}: ${finding.reason}`);
    console.error(`  L${finding.line} ${finding.rule}: ${finding.expression}`);
  }
}

function printHelp() {
  console.log(`Usage:
  node tool/architecture/check_route_string_literals.mjs
  node tool/architecture/check_route_string_literals.mjs --json

Scans production lib/**/*.dart and apps/*/lib/**/*.dart files outside packages/catch_pages/lib/frame/routing/
for navigation calls that pass raw route path strings, such as context.push('/...') or
GoRouter.of(context).go('/...'). Use named routes or route constants instead.

In apps/host/lib outside routing/ it also refuses any other way to open or close
a page than context.pushNamed, hostSwitchTo, hostWorkspaceBack and
hostWorkspaceDone. A comment above the call, "// page-route: replaces -- <why>"
or "// page-route: closes -- <why>", is an exception.`);
}

function runCli() {
  const args = parseArgs(process.argv.slice(2));

  if (args.help) {
    printHelp();
    process.exit(0);
  }

  const result = scanRouteStringLiterals({root: args.root ?? fromRepo()});

  if (args.json) {
    console.log(JSON.stringify(result, null, 2));
  }

  if (result.findings.length > 0) {
    if (!args.json) printFindings(result);
    process.exit(1);
  }

  if (!args.json) {
    console.log(
      `Route string literal check passed (${result.checkedFiles} lib Dart files scanned).`,
    );
  }
}
