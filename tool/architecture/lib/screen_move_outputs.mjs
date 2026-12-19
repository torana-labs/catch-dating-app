// What a screen move regenerates instead of rewriting, the new-root check,
// and the comment cleanup that follows a move. Generated files are only
// ever written by their own generators.
import fs from "node:fs";
import path from "node:path";
import {execFileSync, spawnSync} from "node:child_process";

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

// The new roots are read from the lints' own migration_scope.dart, so the
// codemod and the lints agree on what is already drawn.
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

// The moves that would land a handwritten Dart file from a legacy lib/ path
// under a new root. The carried list once kept such a file to its legacy
// path's rules until its redraw; it is retired, so every file under a new root
// meets the new-root rules and --plan refuses these moves instead.
export function legacyRuleMoves({moves, isNewRoot, contextsRoot = "lib/contexts/"}) {
  return [...moves].sort()
    .filter(([from, to]) => from.endsWith(".dart") && !/\.(?:g|freezed)\.dart$/u.test(from) &&
      from.startsWith("lib/") && !isNewRoot(from) && !to.startsWith(contextsRoot) && isNewRoot(to))
    .map(([from, to]) => ({from, to}));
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
