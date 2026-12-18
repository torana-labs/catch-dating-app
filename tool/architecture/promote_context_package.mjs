#!/usr/bin/env node
// Promotes a bounded context from lib/contexts/<id>/ into its own package,
// packages/catch_<id>/ (#1481). See --help.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {loadContextMap} from "./check_context_map.mjs";
import {
  git,
  packageRoots,
  rewriteDartDirectives,
  rewritePathMentions,
  sortDirectives,
  sortPackages,
  trackedFiles,
} from "./lib/dart_moves.mjs";
import {isMentionText} from "./lib/screen_move_rewrite.mjs";
import {renderSourceRootsDart, sourceRootsDartPath} from "./generate_source_roots.mjs";
import {
  analysisOptions,
  codegenOf,
  contextFolders,
  contextLayers,
  contractGeneratorPath,
  escapeRegExp,
  importedPackages,
  packageDirOf,
  packageNameOf,
  promotionMoves,
  promotionProblems,
  renderPubspec,
} from "./lib/context_promotion.mjs";

const contextMapPath = "tool/architecture/context_map.json";
export const promotionsDir = "tool/architecture/context_promotions/";


export function parseArgs(argv) {
  const args = {mode: null, context: null, root: null, bootstrap: true};
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    const value = () => {
      const next = argv[(index += 1)];
      if (next == null || next.startsWith("--")) throw new Error(`${arg} needs a value.`);
      return next;
    };
    if (["--plan", "--apply", "--verify"].includes(arg)) {
      if (args.mode != null) throw new Error(`Choose one mode, not --${args.mode} and ${arg}.`);
      args.mode = arg.slice(2);
    } else if (arg === "--context") args.context = value();
    else if (arg === "--root") args.root = value();
    else if (arg === "--no-bootstrap") args.bootstrap = false;
    else if (arg === "--help" || arg === "-h") args.mode = "help";
    else throw new Error(`Unknown argument: ${arg}`);
  }
  if (args.mode == null) throw new Error("Choose a mode: --plan, --apply or --verify.");
  if (["plan", "apply"].includes(args.mode) && args.context == null) {
    throw new Error(`--${args.mode} needs --context <id>.`);
  }
  if (args.context != null && !/^[a-z][a-z0-9_]*$/u.test(args.context)) {
    throw new Error(`--context takes a context id such as formats, not ${args.context}.`);
  }
  return args;
}

function printHelp() {
  console.log(`Usage:
  node tool/architecture/promote_context_package.mjs --plan --context <id>
  node tool/architecture/promote_context_package.mjs --apply --context <id> [--no-bootstrap]
  node tool/architecture/promote_context_package.mjs --verify [--context <id>]

--plan prints what --apply would do. --apply moves lib/contexts/<id>/ into
packages/catch_<id>/lib/, writes the package's pubspec, analysis options and
build options, rewrites every import and path mention, adds the package to the
workspace and to each pubspec that now imports it, and adds it to the lists
that name packages by hand: the nx contracts inputs, the lanes scan prefixes,
Flutter CI's --coverage-package and (when the Host build imports it) the Host
website's push paths. It names the package in ${contextMapPath} and
regenerates ${sourceRootsDartPath}. Then it runs flutter pub get and rebuilds
Widgetbook's generated catalog (--no-bootstrap skips both). It does not commit.

--verify checks every promoted context (or only <id>): nothing is left under
lib/contexts/<id>/, no file names its old package: URI, the map and workspace
name the package, and every reader in manualSourceRootReaders
(tool/lib/catch_source_roots.mjs) sees packages/catch_<id>/lib/.

Runbook for one promotion (docs/app_architecture.md, Phase 6, is the full one; --plan reports a missing public API under publicApi):
  1. --plan, then --apply, on a fresh worktree of main.
  2. By hand, where --verify still names them:
     - tool/check_catch_ui_lints.sh: probes that place a file under the new
       package as the context. Each layer's rules fire (domain framework
       import, Firestore boundary, clock, context order, upward layer), and
       another context imports it through its barrel.
     - tool/platform/check_app_package_graph.mjs: the package's policy
       (required, allowed and forbidden packages). That check fails a promoted
       package with no policy.
  3. --verify, the lint harness, dart analyze for the root, the new package and
     both apps, the root and app test suites, and all six tool buckets
     (node tool/ci/tool_buckets.mjs ids --bucket <n> | node tool/run.mjs check).
  4. Compare the gates and the lint scope before and after, as #2924 did.`);
}

function read(root) {
  return (file) => {
    const absolute = path.join(root, file);
    return fs.existsSync(absolute) ? fs.readFileSync(absolute, "utf8") : null;
  };
}

export function runCli(argv) {
  const args = parseArgs(argv);
  if (args.mode === "help") {
    printHelp();
    return 0;
  }
  const root = args.root ? path.resolve(args.root) : fromRepo();
  const files = trackedFiles(root);
  const map = loadContextMap(fs.readFileSync(path.join(root, contextMapPath), "utf8"));
  if (args.mode === "verify") return runVerify({root, files, map, only: args.context});
  const plan = buildPlan({root, files, map, id: args.context});
  if (args.mode === "plan") {
    console.log(JSON.stringify({...plan, moves: plan.moves.size, pubspec: plan.pubspec}, null, 2));
    if (plan.publicApi.missing) {
      console.error(`${plan.id} has no public API: write ${plan.dir}lib/${plan.publicApi.barrel} after --apply, ` +
        `exporting only what code outside it imports (publicApi.imported).`);
    }
    return 0;
  }
  applyPlan({root, files, plan});
  if (args.bootstrap) bootstrap(root);
  return 0;
}

// After a move the schema contract generator must write a context's
// untracked data/generated Dart into the package (--apply rewrote its target),
// the workspace must resolve the new package, and Widgetbook's ignored
// generated catalog (lib/main.directories.g.dart) must be rebuilt: a stale one
// still names deleted symbols and fails every Widgetbook test.
export const bootstrapSteps = Object.freeze([
  {cwd: ".", command: "node", args: [contractGeneratorPath]},
  {cwd: ".", command: "flutter", args: ["pub", "get"]},
  {cwd: "widgetbook", command: "dart", args: ["run", "build_runner", "build", "--delete-conflicting-outputs"]},
]);

function bootstrap(root) {
  for (const step of bootstrapSteps) {
    console.log(`$ (cd ${step.cwd} && ${step.command} ${step.args.join(" ")})`);
    execFileSync(step.command, step.args, {cwd: path.join(root, step.cwd), stdio: "inherit"});
  }
}

function runVerify({root, files, map, only}) {
  const ids = only != null ? [only] : map.contexts.filter((context) => context.package != null)
    .map((context) => context.id);
  const problems = ids.flatMap((id) => promotionProblems({map, id, files, read: read(root)}));
  if (problems.length > 0) {
    console.error(`Context promotion check failed (${problems.length} problem(s)):`);
    for (const problem of problems) console.error(`- ${problem}`);
    return 1;
  }
  console.log(ids.length === 0
    ? "No context is promoted to a package yet."
    : `Promoted contexts ${ids.join(", ")} live wholly in their packages and every source-root reader sees them.`);
  return 0;
}

export function buildPlan({root, files, map, id}) {
  const context = map.contexts.find((candidate) => candidate.id === id);
  if (context == null) throw new Error(`${id} is not a context in ${contextMapPath}.`);
  if (context.package != null) throw new Error(`${id} already lives in ${context.package}.`);
  const moves = promotionMoves(map, id, files);
  if (moves.size === 0) throw new Error(`Nothing is tracked under ${contextFolders(map, id).from}.`);
  const reader = read(root);
  const name = packageNameOf(id);
  const sources = [...moves.keys()].filter((file) => file.endsWith(".dart") &&
    !/\.(?:g|freezed)\.dart$/u.test(file)).map((file) => reader(file));
  const ownUri = `package:catch_dating_app/${contextFolders(map, id).from.slice("lib/".length)}`;
  const rootImports = sources.flatMap((source) => [...source.matchAll(
    /^(?:import|export)\s+['"](package:catch_dating_app\/[^'"]+)['"]/gmu)].map((match) => match[1]))
    .filter((uri) => !uri.startsWith(ownUri));
  if (rootImports.length > 0) {
    throw new Error(`${id} imports the root package outside itself, so it cannot leave it: ${rootImports[0]}`);
  }
  const imports = importedPackages(sources, [name, "catch_dating_app"]);
  const codegen = codegenOf([...moves.keys()], reader);
  const workspacePackages = packageRoots(root, files);
  const pubspec = renderPubspec({id, owns: context.owns, imports, workspacePackages,
    rootPubspec: reader("pubspec.yaml"), codegen});
  return {id, package: name, dir: packageDirOf(id), from: contextFolders(map, id).from, moves, imports, codegen,
    layers: [...contextLayers(map, id, files, reader)].sort(), pubspec,
    publicApi: publicApiOf({files, read: reader, id, from: contextFolders(map, id).from})};
}

// The context's public API and what code outside the context imports from it.
// A context with no barrel needs one written before it can be a package: it
// exports only what is already imported, so the package's API is no wider
// than the context's was (docs/app_architecture.md, Phase 6).
export function publicApiOf({files, read, id, from}) {
  const barrel = `${id}.dart`;
  const uri = new RegExp(`['"]package:catch_dating_app/${escapeRegExp(from.slice("lib/".length))}([^'"]+)['"]`, "gu");
  const imported = new Set();
  for (const file of files) {
    if (!file.endsWith(".dart") || file.startsWith(from) || /\.(?:g|freezed)\.dart$/u.test(file)) continue;
    for (const match of read(file).matchAll(uri)) imported.add(match[1]);
  }
  imported.delete(barrel);
  return {barrel, missing: !files.includes(`${from}${barrel}`), imported: [...imported].sort()};
}

// Adds a path dependency to a pubspec's dependencies block, before the first
// key that sorts after it.
export function withPathDependency(pubspec, name, relativePath) {
  if (new RegExp(`^  ${escapeRegExp(name)}:`, "mu").test(pubspec)) return pubspec;
  const lines = pubspec.split("\n");
  const start = lines.indexOf("dependencies:");
  if (start < 0) throw new Error(`A pubspec has no dependencies block for ${name}.`);
  let insert = start + 1;
  for (let index = start + 1; index < lines.length; index += 1) {
    const line = lines[index];
    if (line !== "" && !line.startsWith(" ") && !line.startsWith("#")) {
      insert = index;
      while (insert > start + 1 && lines[insert - 1].trim() === "") insert -= 1;
      break;
    }
    const key = /^ {2}([A-Za-z_][A-Za-z0-9_]*):/u.exec(line)?.[1];
    if (key != null && key > name) {
      insert = index;
      break;
    }
    insert = index + 1;
  }
  lines.splice(insert, 0, `  ${name}:`, `    path: ${relativePath}`);
  return lines.join("\n");
}

export function withWorkspaceMember(pubspec, dir) {
  if (pubspec.includes(`\n  - ${dir}\n`)) return pubspec;
  const lines = pubspec.split("\n");
  const start = lines.indexOf("workspace:");
  let insert = start + 1;
  while (lines[insert]?.startsWith("  - ") && lines[insert].slice(4) < dir) insert += 1;
  lines.splice(insert, 0, `  - ${dir}`);
  return lines.join("\n");
}

export const hostWorkflowPath = ".github/workflows/host-website.yml";

// Adds a package to the Host website's push paths, among the package lines,
// so a change to a package in the Host build releases the Host website.
export function withHostTrigger(workflow, dir) {
  const line = `      - "${dir}**"`;
  if (workflow.split("\n").includes(line)) return workflow;
  const lines = workflow.split("\n");
  const packageLine = /^ {6}- "packages\/[^"]+\/\*\*"$/u;
  const block = lines.flatMap((text, index) => (packageLine.test(text) ? [index] : []));
  if (block.length === 0) throw new Error(`${hostWorkflowPath} lists no package push paths to join.`);
  const after = block.find((index) => lines[index] > line);
  lines.splice(after ?? block.at(-1) + 1, 0, line);
  return lines.join("\n");
}

export const nxPath = "nx.json";
export const lanesPath = "tool/nx/lanes.mjs";
export const flutterCiPath = ".github/workflows/flutter-ci.yml";

// Adds the package's lib/ to every nx input list that names the kernel's
// lib/ (the contracts tasks), among that list's package lib/ lines.
export function withNxPackageInputs(nx, dir) {
  const lines = nx.split("\n");
  const packageLib = /^(\s*)"\{workspaceRoot\}\/packages\/[^"]+\/lib\/\*\*\/\*",$/u;
  const kernel = /^\s*"\{workspaceRoot\}\/packages\/kernel\/lib\/\*\*\/\*",$/u;
  const entry = `"{workspaceRoot}/${dir}lib/**/*",`;
  let found = 0;
  for (let index = 0; index < lines.length; index += 1) {
    if (!kernel.test(lines[index])) continue;
    found += 1;
    let start = index;
    while (start > 0 && packageLib.test(lines[start - 1])) start -= 1;
    let end = index;
    while (end + 1 < lines.length && packageLib.test(lines[end + 1])) end += 1;
    const run = lines.slice(start, end + 1);
    if (run.some((line) => line.trim() === entry)) continue;
    const indent = packageLib.exec(lines[index])[1];
    const at = run.findIndex((line) => line.trim() > entry);
    lines.splice(at < 0 ? end + 1 : start + at, 0, `${indent}${entry}`);
    index = end + 1;
  }
  if (found === 0) throw new Error(`${nxPath} has no packages/kernel/lib input list to join.`);
  return lines.join("\n");
}

// Points every nx input rooted at the context's old folder at the package's
// lib/. Path mentions skip a path after "{workspaceRoot}/", so this one is
// rewritten here (lane-admin-design reads events' parts/, for one).
export function withNxContextFolder(nx, from, dir) {
  return nx.replaceAll(`"{workspaceRoot}/${from}`, `"{workspaceRoot}/${dir}lib/`);
}

// Adds the package's lib/ to contractsConsumerScanPrefixes, which
// tool/nx/shadow_plan.test.mjs holds equal to the nx inputs above.
export function withScanPrefix(lanes, dir) {
  const head = "export const contractsConsumerScanPrefixes = [";
  const start = lanes.indexOf(head);
  const end = start < 0 ? -1 : lanes.indexOf("];", start);
  if (end < 0) throw new Error(`${lanesPath} has no contractsConsumerScanPrefixes list.`);
  const prefix = `${dir}lib/`;
  const body = lanes.slice(start + head.length, end);
  const entries = [...body.matchAll(/"([^"]+)"/gu)];
  if (entries.some((match) => match[1] === prefix)) return lanes;
  const next = entries.find((match) => match[1] > prefix);
  const at = start + head.length + (next == null ? body.trimEnd().length : next.index);
  const insert = next == null ? `, "${prefix}"` : `"${prefix}", `;
  return `${lanes.slice(0, at)}${insert}${lanes.slice(at)}`;
}

// Adds the package to the Flutter tests' --coverage-package alternation.
export function withCoveragePackage(workflow, name) {
  const pattern = /--coverage-package '\^\(([^)]*)\)\$'/u;
  const match = pattern.exec(workflow);
  if (match == null) throw new Error(`${flutterCiPath} has no --coverage-package list.`);
  const names = match[1].split("|");
  if (names.includes(name)) return workflow;
  // A function, not a string: in a replacement string $' means "after the match".
  return workflow.replace(pattern, () => `--coverage-package '^(${[...names, name].join("|")})$'`);
}

export function withContextPackage(mapSource, id, name) {
  const pattern = new RegExp(`(\\{"id": "${escapeRegExp(id)}", "owns": "(?:[^"\\\\]|\\\\.)*")\\}`, "u");
  if (!pattern.test(mapSource)) throw new Error(`Cannot find the ${id} context line in ${contextMapPath}.`);
  return mapSource.replace(pattern, `$1, "package": "${name}"}`);
}

function applyPlan({root, files, plan}) {
  const write = (file, text) => {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  };
  // The formatter never splits a directive, so only a path mention that
  // lengthens a line past 80 columns needs formatting. Generated Dart keeps
  // its generator's layout otherwise.
  const overlong = new Set();
  const longLines = (text) => new Set(text.split("\n").filter((line) => line.length > 80));
  const reader = read(root);
  const {id, dir, moves} = plan;
  const name = plan.package;

  // 1. The package and its files.
  write(`${dir}pubspec.yaml`, plan.pubspec);
  write(`${dir}analysis_options.yaml`, analysisOptions);
  if (plan.codegen.json) write(`${dir}build.yaml`, reader("build.yaml"));
  for (const [from, to] of moves) {
    fs.mkdirSync(path.dirname(path.join(root, to)), {recursive: true});
    git(["mv", from, to], root);
  }
  // The generator's untracked output under the old folder is stale once its
  // target moves; the bootstrap writes it into the package.
  if (plan.layers.includes("data/generated")) {
    fs.rmSync(path.join(root, `${plan.from}data/generated`), {recursive: true, force: true});
  }

  // 2. Every directive, read from where each file now lives.
  const packages = sortPackages([...packageRoots(root, files),
    {name, dir, lib: `${dir}lib/`}]);
  const importers = new Set();
  for (const file of files.filter((candidate) => candidate.endsWith(".dart"))) {
    const now = moves.get(file) ?? file;
    const source = reader(now);
    if (source == null) continue;
    const {source: next, changed} = rewriteDartDirectives({file, source, moves, packages});
    if (changed) write(now, next);
    if (next.includes(`package:${name}/`)) importers.add(now);
  }

  // 3. Whole-path and folder mentions in text.
  const {from, to} = {from: `lib/contexts/${id}/`, to: `${dir}lib/`};
  for (const file of trackedFiles(root).filter((candidate) => isMentionText(candidate))) {
    if (file === contextMapPath) continue;
    const source = reader(file);
    if (source == null) continue;
    const {source: next, count} = rewritePathMentions(source, moves, [[from, to]], packages);
    if (count === 0) continue;
    write(file, next);
    const before = longLines(source);
    if (file.endsWith(".dart") && [...longLines(next)].some((line) => !before.has(line))) overlong.add(file);
  }

  // 4. Pubspecs: the workspace, and every package that now imports the context.
  write("pubspec.yaml", withWorkspaceMember(reader("pubspec.yaml"), dir.slice(0, -1)));
  const owners = new Set([...importers].map((file) =>
    packages.find((candidate) => file.startsWith(candidate.dir))).filter((owner) =>
    owner != null && owner.name !== name));
  for (const owner of owners) {
    const pubspecPath = `${owner.dir}pubspec.yaml`;
    const relative = path.posix.relative(owner.dir === "" ? "." : owner.dir.slice(0, -1), dir.slice(0, -1));
    write(pubspecPath, withPathDependency(reader(pubspecPath), name, relative));
  }

  // The root package and the Host app are both in the Host build, so a
  // package either imports changes the Host website.
  if ([...owners].some((owner) => owner.dir === "" || owner.dir === "apps/host/")) {
    write(hostWorkflowPath, withHostTrigger(reader(hostWorkflowPath), dir));
  }

  // The readers that list packages by hand and whose edit is mechanical. The
  // rest (the lint probes, the package-graph policy) take judgement; --verify
  // names any that still miss the package.
  write(nxPath, withNxContextFolder(withNxPackageInputs(reader(nxPath), dir), plan.from, dir));
  write(lanesPath, withScanPrefix(reader(lanesPath), dir));
  write(flutterCiPath, withCoveragePackage(reader(flutterCiPath), name));

  // 5. The map, the lint mirror, and a record of the moves.
  const mapSource = withContextPackage(reader(contextMapPath), id, name);
  write(contextMapPath, mapSource);
  write(sourceRootsDartPath, renderSourceRootsDart(JSON.parse(mapSource)));
  write(`${promotionsDir}${id}.json`, `${JSON.stringify({context: id, package: name,
    moves: Object.fromEntries(moves)}, null, 2)}\n`);

  sortDirectives(root, [...owners].map((owner) => owner.dir || ".").concat(dir.slice(0, -1)));
  if (overlong.size > 0) {
    execFileSync("dart", ["format", ...[...overlong].sort()], {cwd: root, stdio: "ignore"});
  }
  console.log(JSON.stringify({context: id, package: name, moved: moves.size,
    importers: importers.size, pubspecs: [...owners].map((owner) => `${owner.dir}pubspec.yaml`)}, null, 2));
}

// Last, so every module constant (hostWorkflowPath, bootstrapSteps) is
// initialized before a command reads it.
const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) {
  try {
    process.exitCode = runCli(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
