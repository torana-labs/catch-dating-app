#!/usr/bin/env node
// `dart analyze` and `flutter analyze` exit when the analysis server's own
// analysis finishes. Analyzer plugins (catch_ui_lints, riverpod_lint) run in
// a separate isolate and are still sending results then, so whatever they have
// not reached is dropped: 24 to 73 of catch_ui's 438 libraries a run, measured
// 22 Dec 2026 on Dart 3.14.3. The server forwards no plugin status to clients.
//
// This runner speaks the analysis server protocol itself and waits for the one
// completion signal there is: the plugin server sends one analysis.errors
// notification for every unit it analyzes, empty or not, and the server
// forwards each one. So every Dart file of a plugin-enabled context ends with
// two notifications, the server's and the plugins'. The exception is a file
// its analysis options exclude, such as a generated part of an analyzed
// library: the server reports it, the plugins skip it. The runner reports only
// after the server is idle and every other Dart file has both, held for a quiet
// period with nothing new arriving, and fails closed on a timeout instead of
// passing on partial results.
//
// Output and exit codes follow `dart analyze`: the default and machine
// formats, and 3 for errors, 2 for warnings, 1 for infos under --fatal-infos.
import {spawn} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const scriptPath = fileURLToPath(import.meta.url);
export const pluginNotificationsPerFile = 2;
// The protocol does not say which source sent a notification, so a file the
// server reports twice before the plugins do would look complete. Results are
// taken only after this long with the count rule met and nothing new arriving.
export const quietMilliseconds = 2000;
const severityRank = {ERROR: 3, WARNING: 2, INFO: 1};

export function parseArguments(argv) {
  const options = {targets: [], fatalInfos: false, fatalWarnings: true, format: "default", timeoutSeconds: 900, filesOut: null};
  for (let index = 0; index < argv.length; index += 1) {
    const argument = argv[index];
    if (argument === "--fatal-infos") options.fatalInfos = true;
    else if (argument === "--no-fatal-warnings") options.fatalWarnings = false;
    else if (argument === "--format" && argv[index + 1]) options.format = argv[++index];
    else if (argument.startsWith("--format=")) options.format = argument.slice("--format=".length);
    else if (argument === "--timeout-seconds" && /^\d+$/u.test(argv[index + 1] ?? "")) options.timeoutSeconds = Number(argv[++index]);
    else if (argument === "--files-out" && argv[index + 1]) options.filesOut = argv[++index];
    else if (argument.startsWith("-")) throw new Error(`Unknown or incomplete argument: ${argument}`);
    else options.targets.push(argument);
  }
  if (!["default", "machine"].includes(options.format)) throw new Error(`Unsupported format: ${options.format}`);
  if (options.targets.length === 0) options.targets.push(".");
  return options;
}

/** The `analyzer: exclude:` globs of an options file and the repository files it includes. */
export function optionsExcludes(optionsPath, read = (file) => fs.readFileSync(file, "utf8"), seen = new Set()) {
  if (seen.has(optionsPath)) return [];
  seen.add(optionsPath);
  let source;
  try {
    source = read(optionsPath);
  } catch {
    return [];
  }
  const lines = source.split(/\r?\n/u).map((line) => line.replace(/(^|\s)#.*$/u, "")).filter((line) => line.trim());
  const globs = [];
  let analyzerIndent = null;
  let excludeIndent = null;
  let include = null;
  for (const line of lines) {
    const indent = line.length - line.trimStart().length;
    const text = line.trim();
    if (indent === 0) {
      analyzerIndent = text === "analyzer:" ? 0 : null;
      excludeIndent = null;
      include = text.match(/^include:\s*['"]?([^'"\s]+)/u)?.[1] ?? include;
      continue;
    }
    if (analyzerIndent === null) continue;
    if (excludeIndent !== null && indent > excludeIndent && text.startsWith("-")) {
      globs.push(text.slice(1).trim().replace(/^['"]|['"]$/gu, ""));
      continue;
    }
    excludeIndent = text === "exclude:" ? indent : null;
  }
  const own = globs.map((glob) => ({base: path.dirname(optionsPath), glob}));
  if (!include || include.startsWith("package:")) return own;
  return [...own, ...optionsExcludes(path.resolve(path.dirname(optionsPath), include), read, seen)];
}

export function globToRegExp(glob) {
  let pattern = "";
  for (let index = 0; index < glob.length; index += 1) {
    const character = glob[index];
    if (character === "*" && glob[index + 1] === "*") {
      index += 1;
      if (glob[index + 1] === "/") {
        index += 1;
        pattern += "(?:.*/)?";
      } else pattern += ".*";
    } else if (character === "*") pattern += "[^/]*";
    else if (character === "?") pattern += "[^/]";
    else pattern += character.replace(/[.+^${}()|[\]\\]/gu, "\\$&");
  }
  return new RegExp(`^${pattern}$`, "u");
}

/**
 * Whether the analysis options nearest a file exclude it. A glob from an
 * included file is matched from both that file's folder and the including
 * one, so the check never waits for a file the plugins skip.
 */
export function makeExcludedCheck({exists = fs.existsSync, read} = {}) {
  const nearest = new Map();
  const optionsFor = (directory) => {
    if (!nearest.has(directory)) {
      const candidate = path.join(directory, "analysis_options.yaml");
      const parent = path.dirname(directory);
      nearest.set(directory, exists(candidate) ? candidate : parent === directory ? null : optionsFor(parent));
    }
    return nearest.get(directory);
  };
  const matchers = new Map();
  return (file) => {
    const options = optionsFor(path.dirname(file));
    if (!options) return false;
    if (!matchers.has(options)) {
      matchers.set(options, optionsExcludes(options, read).flatMap(({base, glob}) =>
        [...new Set([base, path.dirname(options)])].map((root) => ({root, regex: globToRegExp(glob)}))));
    }
    return matchers.get(options).some(({root, regex}) => {
      const relative = path.relative(root, file).split(path.sep).join("/");
      return !relative.startsWith("../") && regex.test(relative);
    });
  };
}

/**
 * Collects analysis.errors notifications and decides when plugin results are
 * complete. Pure, so the completion rule is tested without a server.
 */
export class AnalysisLedger {
  constructor({isExcluded = () => false} = {}) {
    this.isExcluded = isExcluded;
  }

  notifications = new Map();
  errors = new Map();
  analyzing = true;
  serverErrors = [];

  accept(message) {
    if (message.event === "server.status" && message.params?.analysis) {
      this.analyzing = message.params.analysis.isAnalyzing;
    } else if (message.event === "analysis.errors") {
      const {file, errors} = message.params;
      this.notifications.set(file, (this.notifications.get(file) ?? 0) + 1);
      this.errors.set(file, errors);
    } else if (message.event === "server.error") {
      this.serverErrors.push(message.params);
    }
  }

  /** Dart files still waiting for the plugins' notification. */
  incompleteFiles() {
    return [...this.notifications]
      .filter(([file, count]) => file.endsWith(".dart") && count < pluginNotificationsPerFile && !this.isExcluded(file))
      .map(([file]) => file)
      .sort();
  }

  /** Dart files analyzed to completion, relative to `cwd`. */
  analyzedFiles(cwd) {
    const incomplete = new Set(this.incompleteFiles());
    return [...this.notifications.keys()]
      .filter((file) => file.endsWith(".dart") && !incomplete.has(file))
      .map((file) => path.relative(cwd, file).split(path.sep).join("/"))
      .sort();
  }

  complete() {
    return !this.analyzing && this.notifications.size > 0 && this.incompleteFiles().length === 0;
  }

  /** Diagnostics as `dart analyze` reports them: TODOs left out, most severe first. */
  diagnostics() {
    return [...this.errors.values()].flat()
      .filter((error) => error.type !== "TODO")
      .sort((left, right) => (severityRank[right.severity] - severityRank[left.severity]) ||
        left.location.file.localeCompare(right.location.file) ||
        left.location.offset - right.location.offset);
  }
}

const escapeMachine = (value) => String(value).replace(/[\\|\n\r]/gu,
  (character) => ({"\\": "\\\\", "|": "\\|", "\n": "\\n", "\r": "\\r"})[character]);

export function formatDiagnostics(diagnostics, {format, cwd}) {
  if (format === "machine") {
    return diagnostics.map((error) => [error.severity, error.type, error.code.toUpperCase(),
      escapeMachine(error.location.file), error.location.startLine, error.location.startColumn,
      error.location.length, escapeMachine(error.message)].join("|")).join("\n") + (diagnostics.length ? "\n" : "");
  }
  const lines = diagnostics.map((error) => {
    const file = path.relative(cwd, error.location.file) || error.location.file;
    const correction = error.correction ? ` ${error.correction}` : "";
    return `${error.severity.toLowerCase().padStart(7)} - ${file}:${error.location.startLine}:` +
      `${error.location.startColumn} - ${error.message}${correction} - ${error.code}`;
  });
  const count = diagnostics.length;
  lines.push("", count === 0 ? "No issues found!" : `${count} ${count === 1 ? "issue" : "issues"} found.`);
  return lines.join("\n") + "\n";
}

export function exitCodeFor(diagnostics, {fatalInfos, fatalWarnings}) {
  if (diagnostics.some((error) => error.severity === "ERROR")) return 3;
  if (fatalWarnings && diagnostics.some((error) => error.severity === "WARNING")) return 2;
  if (fatalInfos && diagnostics.some((error) => error.severity === "INFO")) return 1;
  return 0;
}

/** Runs one complete analysis of `targets` under `cwd`. */
export function analyzeCompletely({cwd = process.cwd(), targets, timeoutSeconds, dartBin = process.env.DART_BIN ?? "dart"}) {
  return new Promise((resolve, reject) => {
    const included = targets.map((target) => path.resolve(cwd, target));
    const server = spawn(dartBin, ["language-server", "--protocol=analyzer", "--client-id=catch-complete-analysis",
      "--client-version=1"], {cwd, stdio: ["pipe", "pipe", "inherit"]});
    const ledger = new AnalysisLedger({isExcluded: makeExcludedCheck()});
    let buffer = "";
    let settled = false;
    let nextId = 0;
    const send = (method, params) => server.stdin.write(`${JSON.stringify({id: String(++nextId), method, params})}\n`);
    let quiet = null;
    const finish = (error) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      clearTimeout(quiet);
      server.kill();
      if (error) reject(error); else resolve(ledger);
    };
    const timer = setTimeout(() => {
      const waiting = ledger.incompleteFiles();
      finish(new Error(`Plugin results were incomplete after ${timeoutSeconds}s` +
        (ledger.analyzing ? " (the server was still analyzing)" : "") +
        `; ${waiting.length} Dart file(s) had no plugin notification, such as:\n` +
        waiting.slice(0, 20).map((file) => `  ${path.relative(cwd, file)}`).join("\n")));
    }, timeoutSeconds * 1000);
    server.on("error", finish);
    server.on("exit", (code) => finish(new Error(`The analysis server exited early with status ${code}.`)));
    server.stdout.setEncoding("utf8");
    server.stdout.on("data", (chunk) => {
      buffer += chunk;
      let newline;
      while ((newline = buffer.indexOf("\n")) >= 0) {
        const line = buffer.slice(0, newline).trim();
        buffer = buffer.slice(newline + 1);
        if (!line) continue;
        const message = JSON.parse(line);
        if (message.error) return finish(new Error(`Analysis server request failed: ${JSON.stringify(message.error)}`));
        if (message.event === "server.connected") {
          send("server.setSubscriptions", {subscriptions: ["STATUS"]});
          send("analysis.setAnalysisRoots", {included, excluded: []});
          continue;
        }
        ledger.accept(message);
        if (ledger.serverErrors.length) {
          return finish(new Error(`An error occurred while executing an analyzer plugin or the server: ` +
            JSON.stringify(ledger.serverErrors[0])));
        }
        // Any message restarts the quiet period; it ends only with the count
        // rule still met and the server still idle.
        clearTimeout(quiet);
        if (ledger.complete()) quiet = setTimeout(() => ledger.complete() && finish(), quietMilliseconds);
      }
    });
  });
}

if (process.argv[1] === scriptPath) {
  let options;
  try {
    options = parseArguments(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exit(64);
  }
  const cwd = process.cwd();
  if (options.format === "default") {
    const shown = options.targets.map((target) => target === "." ? path.basename(cwd) : target);
    console.log(`Analyzing ${shown.join(", ")}...`);
  }
  analyzeCompletely({cwd, targets: options.targets, timeoutSeconds: options.timeoutSeconds}).then((ledger) => {
    const diagnostics = ledger.diagnostics();
    if (options.filesOut) fs.writeFileSync(options.filesOut, `${JSON.stringify(ledger.analyzedFiles(cwd))}\n`);
    process.stdout.write(formatDiagnostics(diagnostics, {format: options.format, cwd}));
    process.exitCode = exitCodeFor(diagnostics, options);
  }, (error) => {
    console.error(error.message);
    process.exitCode = 4;
  });
}
