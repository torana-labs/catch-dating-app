// What a screen move regenerates instead of rewriting, the carried-screens
// hook, and the comment cleanup that follows a move. Generated files are only
// ever written by their own generators.
import fs from "node:fs";
import path from "node:path";
import {execFileSync, spawnSync} from "node:child_process";
import {carriedScreensPath} from "./screen_move_rewrite.mjs";
import {
  newRootFindings,
  registryLegacyMembers,
  registryPath,
  scanLibrary,
} from "../../design/check_library_shims.mjs";

const hostFeaturesPath = "design/features/host_feature_responsibilities.json";

// The host-destination READMEs build_host_feature_responsibilities.mjs
// writes, one per feature target root.
export function hostFeatureReadmes(contractSource) {
  if (contractSource == null) return [];
  let contract;
  try {
    contract = JSON.parse(contractSource);
  } catch {
    return [];
  }
  return (contract.features ?? [])
    .map((feature) => feature.targetRoot)
    .filter((root) => typeof root === "string" && root !== "")
    .map((root) => `${root.replace(/\/$/u, "")}/README.md`);
}

// Every file a move must leave to a generator, before and after the move.
export function regeneratedOutputs({readBefore, readAfter}) {
  return new Set([
    ...hostFeatureReadmes(readBefore(hostFeaturesPath)),
    ...hostFeatureReadmes(readAfter(hostFeaturesPath)),
  ]);
}

// The generator steps, in the order --apply runs them. The route inventory
// and the widget catalog inventory are derived from live source by the
// checks that read them, so a move regenerates neither.
export function regenerationSteps() {
  return [
    {
      id: "host-feature-readmes",
      when: "before-commit",
      command: ["node", "tool/design/build_host_feature_responsibilities.mjs"],
      outputs: "host-destination READMEs",
    },
    {
      id: "l10n",
      when: "before-commit",
      command: ["node", "tool/harness/lib/check_flutter_l10n_generated.mjs", "--check"],
      outputs: "none (confirms the ARB still generates localizations)",
    },
  ];
}

export function runRegeneration(root, when) {
  const ran = [];
  for (const step of regenerationSteps().filter((candidate) => candidate.when === when)) {
    const {command} = step;
    const result = spawnSync(command[0], command.slice(1), {
      cwd: root,
      encoding: "utf8",
      env: {...process.env, GITHUB_ACTIONS: ""},
      maxBuffer: 1 << 26,
    });
    if (result.status !== 0) {
      throw new Error(`${command.join(" ")} failed:\n${result.stderr || result.stdout}`);
    }
    ran.push(step.id);
  }
  return ran;
}

// tool/architecture/carried_screens.json (lane P2) lists files under the
// new roots that keep the lint rules of the legacy path they came from:
// {"description": ..., "carried": [{"path": <new path>, "from": <old path>}]}.
// Only this codemod adds entries. The new roots are read from the lints'
// own migration_scope.dart, so both sides agree on what is already drawn.
const migrationScopePath = "packages/catch_ui_lints/lib/src/migration_scope.dart";

// migration_scope.dart lists the roots one per line in _newRootPatterns, so
// parallel lanes add their own lines; an older single raw _newRoot RegExp is
// still read.
export function newRootMatcher(migrationScopeSource) {
  const source = migrationScopeSource ?? "";
  const list = /const _newRootPatterns = <String>\[([\s\S]*?)\];/u.exec(source);
  if (list != null) {
    const entries = [...list[1].matchAll(/^\s*r'([^']+)',/gmu)].map((entry) => entry[1]);
    if (entries.length === 0) throw new Error(`${migrationScopePath} lists no _newRootPatterns; update newRootMatcher.`);
    const pattern = new RegExp(`^(?:${entries.join("|")})`, "u");
    return (file) => pattern.test(file);
  }
  const match = /final _newRoot = RegExp\(\s*r'([^']+)'/u.exec(source);
  if (match == null) {
    throw new Error(`${migrationScopePath} defines neither _newRootPatterns nor a raw _newRoot RegExp; update newRootMatcher.`);
  }
  const pattern = new RegExp(match[1], "u");
  return (file) => pattern.test(file);
}

export function parseCarried(source) {
  const json = JSON.parse(source);
  if (json == null || typeof json !== "object" || !Array.isArray(json.carried)) {
    throw new Error(`${carriedScreensPath} must be {"description": ..., "carried": [...]}.`);
  }
  return json;
}

// One entry per line with a blank line between entries, sorted by path, so
// moves that carry or drop different files touch no shared line and their
// pull requests merge cleanly.
export function formatCarried(json) {
  const {carried, ...rest} = json;
  const entries = [...carried]
    .map((entry) => ({path: entry.path, from: entry.from}))
    // Code-unit order, as Dart's String.compareTo sorts: catch_new_root_scope_test
    // holds the list to it, and localeCompare would put "_actions" before ".".
    .sort((a, b) => (a.path < b.path ? -1 : a.path > b.path ? 1 : 0))
    .map((entry) => `    {"path": ${JSON.stringify(entry.path)}, "from": ${JSON.stringify(entry.from)}}`);
  const head = Object.entries(rest).map(([key, value]) => `  ${JSON.stringify(key)}: ${JSON.stringify(value)},`);
  return ["{", ...head, "  \"carried\": [", entries.join(",\n\n"), "  ]", "}", ""].join("\n");
}

// The carried list after a move: every moved handwritten Dart file whose old
// path is not under a new root is carried at its new path, unless it moves
// into lib/contexts (never carried) or out of the new roots; an entry whose
// file moves again follows it and keeps its original `from`.
export function carriedAfterMove({json, moves, isNewRoot, contextsRoot = "lib/contexts/"}) {
  const byPath = new Map(json.carried.map((entry) => [entry.path, entry]));
  const added = [];
  for (const [from, to] of [...moves].sort()) {
    if (!from.endsWith(".dart") || /\.(?:g|freezed)\.dart$/u.test(from)) continue;
    const existing = byPath.get(from);
    if (existing != null) {
      byPath.delete(from);
      if (!to.startsWith(contextsRoot) && isNewRoot(to)) byPath.set(to, {path: to, from: existing.from});
      continue;
    }
    if (!from.startsWith("lib/") || isNewRoot(from) || to.startsWith(contextsRoot) || !isNewRoot(to)) continue;
    byPath.set(to, {path: to, from});
    added.push(to);
  }
  return {json: {...json, carried: [...byPath.values()]}, added};
}

export function readCarried(root) {
  const file = path.join(root, carriedScreensPath);
  return fs.existsSync(file) ? parseCarried(fs.readFileSync(file, "utf8")) : null;
}

// Writes the carry entries for a move. Without lane P2's file (an older
// branch) nothing is carried.
export function updateCarriedScreens({root, moves}) {
  const json = readCarried(root);
  if (json == null) {
    return {status: "skipped", reason: `${carriedScreensPath} is not on this branch; no carry entries were written.`};
  }
  const isNewRoot = newRootMatcher(readText(root, migrationScopePath));
  const result = carriedAfterMove({json, moves, isNewRoot});
  fs.writeFileSync(path.join(root, carriedScreensPath), formatCarried(result.json));
  return {status: "written", added: result.added.length, entries: result.json.carried.length};
}

// Drops every entry the analyzer reports as catch_arch_stale_carry: the file
// already meets the new-root rules. catch_arch_stale_carry judges the lints
// alone, and tool/design/check_library_shims.mjs also skips carried files, so
// a library stays carried, with its parts, while that gate would flag any of
// its files (a legacy or deprecated catch_ui symbol, or a silenced Catch lint).
export function dropStaleCarries({root, findings, shimFlagged = (files) => shimFlaggedFiles(root, files)}) {
  const json = readCarried(root);
  if (json == null) return [];
  const reported = new Set(findings
    .filter((finding) => /catch_arch_stale_carry$/iu.test(finding.code))
    .map((finding) => finding.file));
  const candidates = json.carried.map((entry) => entry.path).filter((file) => reported.has(file));
  const flagged = shimFlagged(candidates);
  const blockedLibraries = new Set(candidates.filter((file) => flagged.has(file))
    .map((file) => libraryOfFile(root, file)));
  const stale = new Set(candidates.filter((file) => !blockedLibraries.has(libraryOfFile(root, file))));
  const dropped = json.carried.filter((entry) => stale.has(entry.path)).map((entry) => entry.path);
  if (dropped.length > 0) {
    fs.writeFileSync(path.join(root, carriedScreensPath), formatCarried({
      ...json,
      carried: json.carried.filter((entry) => !stale.has(entry.path)),
    }));
  }
  return dropped;
}

// The files check_library_shims.mjs would report once they are no longer
// carried. A checkout without catch_ui has nothing to report.
export function shimFlaggedFiles(root, files) {
  if (files.length === 0 || readText(root, "packages/catch_ui/lib/catch_ui.dart") == null) return new Set();
  const read = (file) => readText(root, file) ?? "";
  const registrySource = readText(root, registryPath);
  const {deprecated, legacy} = scanLibrary(read, registryLegacyMembers(
    registrySource == null ? null : JSON.parse(registrySource)));
  return new Set(files.filter((file) => newRootFindings(read(file), deprecated, legacy).length > 0));
}

// The library a Dart file belongs to: its `part of` target, or itself.
function libraryOfFile(root, file) {
  const partOf = /^part of '([^']+)';/mu.exec(readText(root, file) ?? "");
  return partOf == null ? file : path.posix.normalize(path.posix.join(path.posix.dirname(file), partOf[1]));
}

function readText(root, file) {
  const absolute = path.join(root, file);
  return fs.existsSync(absolute) ? fs.readFileSync(absolute, "utf8") : null;
}

const reviewLine = /^[ \t]*\/\/[ \t]*provider-graph:[ \t]*(\S+)/u;
const ignoreLine = /^[ \t]*\/\/[ \t]*ignore:[ \t]*(catch_ui_lints\/[a-z_]+)[ \t]*(?:--.*)?$/u;

// Removes, from moved Dart files only, the provider-graph reviews the graph
// now reports stale and the catch_ui_lints ignores the analyzer reports as
// stale. Each removal is a whole line.
export function removeStaleComments({files, staleReviewIds, staleIgnores, read, write}) {
  const removed = [];
  for (const file of files) {
    const source = read(file);
    if (source == null) continue;
    const staleLines = new Set(staleIgnores.filter((finding) => finding.file === file)
      .map((finding) => finding.line));
    const keys = new Set(staleReviewIds
      .map((id) => reviewKeyFor(id, file))
      .filter(Boolean));
    const lines = source.split("\n");
    const kept = lines.filter((line, index) => {
      const review = reviewLine.exec(line);
      if (review != null && keys.has(review[1])) {
        removed.push({file, line: index + 1, kind: "provider-graph"});
        return false;
      }
      if (staleLines.has(index + 1) && ignoreLine.test(line)) {
        removed.push({file, line: index + 1, kind: "ignore"});
        return false;
      }
      return true;
    });
    if (kept.length !== lines.length) write(file, kept.join("\n"));
  }
  return removed;
}

// An ownership review id carries the path of the file holding it; any other
// id is the review key itself.
function reviewKeyFor(id, file) {
  const ownership = /^(ownership-[^:]+):([^#]+)#(.+)$/u.exec(id);
  if (ownership == null) return id;
  return ownership[2] === file ? `${ownership[1]}:${ownership[3]}` : null;
}

export function staleReviewIds(root) {
  const result = spawnSync("dart", ["run", "tool/architecture/provider_graph.dart", "--summary"], {
    cwd: root,
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  try {
    return JSON.parse(result.stdout).health?.staleArchitectureReviewIds ?? [];
  } catch {
    throw new Error(`provider_graph.dart --summary did not print JSON:\n${result.stderr}`);
  }
}

// One root analysis (dart analyze takes a single directory; the root covers
// apps/*), as {code, file, line, message} for every reported diagnostic.
export function analyzerFindings(root) {
  const result = spawnSync("dart", ["analyze", "--format=machine", "."], {
    cwd: root,
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  if (result.status === 64 || result.error != null) {
    throw new Error(`dart analyze could not run:\n${result.stderr || result.error?.message}`);
  }
  const realRoot = fs.realpathSync(root);
  const findings = [];
  for (const line of `${result.stdout}\n${result.stderr}`.split("\n")) {
    const fields = line.split("|");
    if (fields.length < 8 || !fs.existsSync(fields[3])) continue;
    findings.push({
      code: fields[2],
      file: path.relative(realRoot, fs.realpathSync.native(fields[3])),
      line: Number(fields[4]),
      message: fields.slice(7).join("|"),
    });
  }
  return findings;
}

// The stale-exception reports among the findings, for the given files.
export function staleIgnoreFindings(findings, files) {
  const wanted = new Set(files);
  return findings.filter((finding) => wanted.has(finding.file) &&
    /catch_arch_invalid_ignore$/iu.test(finding.code) &&
    finding.message.startsWith("Remove this stale exception"));
}

export function headSha(root) {
  return execFileSync("git", ["rev-parse", "HEAD"], {cwd: root, encoding: "utf8"}).trim();
}
