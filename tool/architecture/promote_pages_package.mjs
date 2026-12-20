#!/usr/bin/env node
// Moves the shared pages, lib/pages/, into their own package,
// packages/catch_pages/ (#3094), so no app depends on the root package. See --help.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {
  git,
  packageRoots,
  pathTextExcluded,
  pathTextExtensions,
  rewriteDartDirectives,
  rewritePathMentions,
  sortDirectives,
  sortPackages,
  trackedFiles,
} from "./lib/dart_moves.mjs";
import {analysisOptions, escapeRegExp, renderPubspec} from "./lib/context_promotion.mjs";
import {
  flutterCiPath,
  hostWorkflowPath,
  lanesPath,
  nxPath,
  policyPath,
  withCoveragePackage,
  withHostTrigger,
  withNxPackageInputs,
  withPackagePolicy,
  withPathDependency,
  withScanPrefix,
  withWorkspaceMember,
} from "./promote_context_package.mjs";

export const rootName = "catch_dating_app";
export const pagesName = "catch_pages";
export const pagesFrom = "lib/pages/";
export const pagesDir = "packages/catch_pages/";
export const pagesLib = `${pagesDir}lib/`;
export const contextMapPath = "tool/architecture/context_map.json";
// The record the new-widget inventory reads, so a moved widget is carried,
// not new.
export const recordPath = "tool/architecture/context_promotions/pages.json";
// The link #326 added so the apps could bundle the fonts from the root
// package's lib/. #366 moved the fonts into catch_ui, and no font key has
// named the link since, so it retires rather than moves.
export const retiredFontsLink = "lib/assets/fonts";
export const readmeMove = Object.freeze({from: "lib/README.md", to: `${pagesLib}README.md`});
export const assetKey = Object.freeze({from: `packages/${rootName}/`, to: `packages/${pagesName}/`});
// History keeps the paths it recorded.
export const historyPaths = Object.freeze([
  /^tool\/architecture\/(?:screen_moves|context_promotions)\//u,
  /^docs\/plans\//u,
  /^tool\/architecture\/promote_pages_package\.mjs$/u,
  /^tool\/manifest\/tools\/architecture\.pages-promotion\.json$/u,
]);
// Every package has a lib/README.md, so a bare mention of the root one is
// ambiguous. These name a context package's own README and keep their text.
export const packageReadmeMentions = Object.freeze({
  "docs/app_architecture.md": ["an empty public API (`lib/<id>.dart`) and `lib/README.md`"],
  "tool/architecture/promote_context_package.mjs": [
    "API (lib/<id>.dart) and lib/README.md",
    "[`${dir}lib/README.md`]",
  ],
});

// Rewrites a file's path mentions, leaving the package-relative README
// mentions above as they were.
export function rewriteMentions(file, source, moves, packages) {
  const kept = packageReadmeMentions[file] ?? [];
  let masked = source;
  kept.forEach((text, index) => {
    if (!masked.includes(text)) throw new Error(`${file} no longer says ${JSON.stringify(text)}; update packageReadmeMentions.`);
    masked = masked.split(text).join(`\u0000kept${index}\u0000`);
  });
  const result = rewritePathMentions(masked, moves, [[pagesFrom, pagesLib]], packages);
  let next = result.source;
  kept.forEach((text, index) => {
    next = next.split(`\u0000kept${index}\u0000`).join(text);
  });
  return {source: next, count: result.count};
}

// What every package but the root package's own tests must stop naming.
const rootImport = new RegExp(`^(?:import|export)\\s+['"]package:${rootName}/`, "mu");

export function parseArgs(argv) {
  const args = {mode: null, root: null, bootstrap: true};
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (["--plan", "--apply", "--verify"].includes(arg)) {
      if (args.mode != null) throw new Error(`Choose one mode, not --${args.mode} and ${arg}.`);
      args.mode = arg.slice(2);
    } else if (arg === "--root") {
      args.root = argv[(index += 1)];
      if (args.root == null) throw new Error("--root needs a path.");
    } else if (arg === "--no-bootstrap") args.bootstrap = false;
    else if (arg === "--help" || arg === "-h") args.mode = "help";
    else throw new Error(`Unknown argument: ${arg}`);
  }
  if (args.mode == null) throw new Error("Choose a mode: --plan, --apply or --verify.");
  return args;
}

function printHelp() {
  console.log(`Usage:
  node tool/architecture/promote_pages_package.mjs --plan
  node tool/architecture/promote_pages_package.mjs --apply [--no-bootstrap]
  node tool/architecture/promote_pages_package.mjs --verify

--apply moves every file under ${pagesFrom} to ${pagesLib}, so
package:${rootName}/pages/<path> becomes package:${pagesName}/<path>. It moves
${readmeMove.from} with them, retires ${retiredFontsLink}, rewrites every directive,
path mention and asset key, writes the package's pubspec, analysis and build
options and its package-graph policy, swaps ${rootName} for ${pagesName} in
every pubspec that imported the pages, registers the package where packages
are listed by hand, points the map's pages root at ${pagesLib} and writes
${recordPath}. Then it runs the contract generator, flutter pub get at the
root and in Widgetbook, and Widgetbook's build_runner (--no-bootstrap skips
them). It does not commit.

--verify checks that ${pagesFrom} and the rest of lib/ hold no file, that no
Dart file outside the root's own tests imports package:${rootName}/, that no
pubspec but the root names ${rootName}, and that the map, the workspace and
${policyPath} name ${pagesName}.`);
}

function reader(root) {
  return (file) => {
    const absolute = path.join(root, file);
    return fs.existsSync(absolute) ? fs.readFileSync(absolute, "utf8") : null;
  };
}

/** Each moved path to its new home. */
export function pageMoves(files) {
  const moves = new Map(files.filter((file) => file.startsWith(pagesFrom))
    .map((file) => [file, `${pagesLib}${file.slice(pagesFrom.length)}`]));
  if (files.includes(readmeMove.from)) moves.set(readmeMove.from, readmeMove.to);
  return moves;
}

/** The packages the moved Dart imports, other than the root and itself. */
export function importedPackages(sources) {
  const names = new Set();
  for (const source of sources) {
    for (const match of source.matchAll(/^(?:import|export)\s+['"]package:([A-Za-z_][A-Za-z0-9_]*)\//gmu)) {
      if (![rootName, pagesName].includes(match[1])) names.add(match[1]);
    }
  }
  return [...names].sort();
}

export function codegenOf(files, read) {
  const generated = files.filter((file) => file.endsWith(".g.dart")).map((file) => read(file) ?? "");
  const marks = (generator) => generated.some((source) => source.includes(`// ${generator}`));
  return {
    json: marks("JsonSerializableGenerator"),
    freezed: files.some((file) => file.endsWith(".freezed.dart")),
    riverpod: marks("RiverpodGenerator"),
  };
}

// Removes a dependency's lines from a pubspec's dependencies block: a key
// with its value, or a key and its indented body.
export function withoutDependency(pubspec, name) {
  const lines = pubspec.split("\n");
  const start = lines.findIndex((line) => new RegExp(`^  ${escapeRegExp(name)}:`, "u").test(line));
  if (start < 0) return pubspec;
  let end = start + 1;
  while (end < lines.length && /^ {4,}\S/u.test(lines[end])) end += 1;
  lines.splice(start, end - start);
  return lines.join("\n");
}

// Adds a package to a policy's forbiddenPackages, which an app policy holds
// to its pubspec.
export function withForbiddenPackage(source, policy, name) {
  const lines = source.split("\n");
  const start = lines.indexOf(`  ${policy}: {`);
  if (start < 0) throw new Error(`${policyPath} has no ${policy} policy.`);
  const end = lines.findIndex((line, index) => index > start && line === "  },");
  const at = lines.findIndex((line, index) => index > start && index < end && /^ {4}forbiddenPackages: \[/u.test(line));
  if (at < 0) throw new Error(`The ${policy} policy has no forbiddenPackages.`);
  const names = JSON.parse(lines[at].trim().replace(/^forbiddenPackages: /u, "").replace(/,$/u, ""));
  if (names.includes(name)) return source;
  lines[at] = `    forbiddenPackages: ${JSON.stringify([...names, name].sort()).replaceAll(",", ", ")},`;
  return lines.join("\n");
}

export function renderPolicy(imports) {
  const list = (names) => JSON.stringify([...names].sort()).replaceAll(",", ", ");
  return [
    "  // The pages both apps show (#3094): event, organizer, chat, sign-in, the",
    "  // app frame. A page composes any context with catch_ui, and no app or the",
    "  // root package may join it.",
    `  ${pagesName}: {`,
    `    projectRoot: "${pagesDir.slice(0, -1)}",`,
    "    requiredPackages: [\"catch_platform\", \"catch_ui\", \"flutter\"],",
    `    allowedPackages: ${list(imports)},`,
    `    forbiddenPackages: ${list([rootName, "health", "razorpay_flutter"])},`,
    "    requiredPlugins: [],",
    "    forbiddenPlugins: [],",
    "    boundary: \"shared pages\",",
    "  },",
  ].join("\n");
}

// The root package's code map becomes the pages package's: its title and
// Structure section describe the package, its relative links climb two more
// folders, and the rest (ownership notes, the UI library surface, the feature
// READMEs, the audience pilot, the cross-cutting docs) carries over.
export const readmeStructure = `## Structure

\`${pagesName}\` holds the pages both apps show: the event page, the organizer
page, sign-in and onboarding, the inbox and chat, the live room, check-in,
reviews and memberships, and the app frame with its routing and startup. Host
and consumer screens, view models and flow controllers live in
\`apps/host/lib/\` and \`apps/consumer/lib/\`. Every bounded context is its own
package, \`packages/catch_<context>/lib/\`, with a public API file
\`<context>.dart\`. \`tool/architecture/context_map.json\` declares the contexts
and their order, and the \`catch_arch_*\` lints fail on imports against it.
The root package holds no library code: a file under \`lib/\` fails. The
package may not depend on an app or on the root package:
\`tool/platform/check_app_package_graph.mjs\` holds it to its policy. Read the
Bounded Context Contract in \`docs/app_architecture.md\` (Adding a context)
before adding a context or moving code.

- \`packages/catch_<context>/lib/domain\`: Freezed models, enums, value objects,
  and pure domain helpers.
- \`packages/catch_<context>/lib/data\`: repositories, Firebase adapters, and
  Riverpod providers.
- \`packages/catch_<context>/lib/actions\` and \`parts\`: mutations with their
  controllers, and bindings from domain data to \`catch_ui\` components.
- \`${pagesLib}<page>\`: screens, view models and page state both apps show.
  \`startup/\` is a Widgetbook corpus source, so nothing moves into it
  mechanically.

`;

export function renderReadme(previous) {
  const replace = (text, from, to) => {
    if (!text.includes(from)) throw new Error(`${readmeMove.from} no longer says ${JSON.stringify(from)}.`);
    return text.split(from).join(to);
  };
  let next = replace(previous, "# Lib Code Map", "# Shared Pages Code Map");
  const structureStart = next.indexOf("## Structure\n");
  const structureEnd = next.indexOf("Current ownership clarifications:");
  if (structureStart < 0 || structureEnd < structureStart) {
    throw new Error(`${readmeMove.from} has no Structure section before its ownership notes.`);
  }
  next = next.slice(0, structureStart) + readmeStructure + next.slice(structureEnd);
  next = replace(next, "](../", "](../../../");
  // The Host destination READMEs left lib/hosts/ with their screens.
  return replace(next, "`lib/hosts/{today,events,organizer}/README.md`",
    "`apps/host/lib/{today,events,organizer}/README.md`");
}

export function buildPlan({root, files}) {
  const read = reader(root);
  if (read(`${pagesDir}pubspec.yaml`) != null) throw new Error(`${pagesDir} already exists.`);
  const moves = pageMoves(files);
  if (![...moves.keys()].some((file) => file.startsWith(pagesFrom))) {
    throw new Error(`${pagesFrom} holds no file to move.`);
  }
  const moved = [...moves.keys()].filter((file) => file.startsWith(pagesFrom));
  const imports = importedPackages(moved.filter((file) => file.endsWith(".dart")).map((file) => read(file) ?? ""));
  const codegen = codegenOf(moved, read);
  const packages = packageRoots(root, files);
  const pubspec = renderPubspec({
    id: "pages",
    imports,
    workspacePackages: packages,
    rootPubspec: read("pubspec.yaml"),
    codegen,
    description: "The pages both apps show: event, organizer, chat, sign-in and the app frame.",
  });
  return {moves, imports, codegen, pubspec};
}

function applyPlan({root, files, plan}) {
  const read = reader(root);
  const write = (file, text) => {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  };
  const {moves} = plan;
  const longLines = (text) => new Set(text.split("\n").filter((line) => line.length > 80));
  const overlong = new Set();

  // 1. The package and its files.
  write(`${pagesDir}pubspec.yaml`, plan.pubspec);
  write(`${pagesDir}analysis_options.yaml`, analysisOptions);
  if (read("build.yaml") != null) write(`${pagesDir}build.yaml`, read("build.yaml"));
  for (const [from, to] of moves) {
    fs.mkdirSync(path.dirname(path.join(root, to)), {recursive: true});
    git(["mv", from, to], root);
  }
  if (files.includes(retiredFontsLink)) git(["rm", "-q", retiredFontsLink], root);

  // 2. Every directive, read from where each file now lives.
  const packages = sortPackages([...packageRoots(root, files),
    {name: pagesName, dir: pagesDir, lib: pagesLib}]);
  const importers = new Set();
  for (const file of files.filter((candidate) => candidate.endsWith(".dart"))) {
    const now = moves.get(file) ?? file;
    const source = read(now);
    if (source == null) continue;
    const {source: next, changed} = rewriteDartDirectives({file, source, moves, packages});
    if (changed) write(now, next);
    if (next.includes(`package:${pagesName}/`)) importers.add(now);
  }

  // 3. Whole-path and folder mentions, and the asset keys that named the
  // root package's lib/.
  const isText = (file) => pathTextExtensions.test(file) &&
    !pathTextExcluded.some((pattern) => pattern.test(file)) &&
    !historyPaths.some((pattern) => pattern.test(file));
  const assetPattern = new RegExp(escapeRegExp(assetKey.from), "gu");
  for (const file of trackedFiles(root).filter(isText)) {
    const source = read(file);
    if (source == null) continue;
    let {source: next, count} = rewriteMentions(file, source, moves, packages);
    const keyed = next.replace(assetPattern, assetKey.to);
    if (keyed !== next) count += 1;
    next = keyed;
    if (count === 0) continue;
    write(file, next);
    const before = longLines(source);
    if (file.endsWith(".dart") && [...longLines(next)].some((line) => !before.has(line))) overlong.add(file);
  }
  write(readmeMove.to, renderReadme(read(readmeMove.to)));

  // 4. Pubspecs: the workspace, every package that now imports the pages,
  // and every one that no longer imports the root package.
  write("pubspec.yaml", withWorkspaceMember(read("pubspec.yaml"), pagesDir.slice(0, -1)));
  const owners = new Set([...importers].map((file) =>
    packages.find((candidate) => file.startsWith(candidate.dir))).filter((owner) =>
    owner != null && owner.name !== pagesName));
  for (const owner of owners) {
    const pubspecPath = `${owner.dir}pubspec.yaml`;
    const relative = path.posix.relative(owner.dir === "" ? "." : owner.dir.slice(0, -1), pagesDir.slice(0, -1));
    write(pubspecPath, withPathDependency(read(pubspecPath), pagesName, relative));
  }
  const dartOf = (dir) => trackedFiles(root).filter((file) => file.startsWith(dir) && file.endsWith(".dart"));
  for (const owner of packages.filter((candidate) => candidate.dir !== "" && candidate.name !== pagesName)) {
    const pubspecPath = `${owner.dir}pubspec.yaml`;
    const pubspec = read(pubspecPath);
    if (pubspec == null || !new RegExp(`^  ${rootName}:`, "mu").test(pubspec)) continue;
    if (dartOf(owner.dir).some((file) => rootImport.test(read(file) ?? ""))) continue;
    write(pubspecPath, withoutDependency(pubspec, rootName));
  }

  // 5. The readers that list packages by hand.
  write(hostWorkflowPath, withHostTrigger(read(hostWorkflowPath), pagesDir));
  write(nxPath, withNxPackageInputs(read(nxPath), pagesDir));
  write(lanesPath, withScanPrefix(read(lanesPath), pagesDir));
  write(flutterCiPath, withCoveragePackage(read(flutterCiPath), pagesName));
  let policy = withPackagePolicy(read(policyPath), renderPolicy(plan.imports));
  for (const app of ["consumer", "host"]) policy = withForbiddenPackage(policy, app, rootName);
  write(policyPath, policy);

  // 6. The map's pages root, and the record of the moves.
  const map = read(contextMapPath);
  const pagesRoot = `"pages": "${pagesFrom}"`;
  if (!map.includes(pagesRoot)) throw new Error(`${contextMapPath} has no ${pagesRoot} root.`);
  write(contextMapPath, map.replace(pagesRoot, `"pages": "${pagesLib}"`));
  write(recordPath, `${JSON.stringify({root: "pages", package: pagesName,
    moves: Object.fromEntries([...moves].filter(([from]) => from.endsWith(".dart")))}, null, 2)}\n`);

  sortDirectives(root, [...owners].map((owner) => owner.dir || ".").concat(pagesDir.slice(0, -1)));
  if (overlong.size > 0) {
    execFileSync("dart", ["format", ...[...overlong].filter((file) => fs.existsSync(path.join(root, file))).sort()],
      {cwd: root, stdio: "ignore"});
  }
  console.log(JSON.stringify({package: pagesName, moved: moves.size, importers: importers.size,
    pubspecs: [...owners].map((owner) => `${owner.dir}pubspec.yaml`).sort()}, null, 2));
}

export const bootstrapSteps = Object.freeze([
  {cwd: ".", command: "node", args: ["tool/contracts/generate_schema_contracts.mjs"]},
  {cwd: ".", command: "flutter", args: ["pub", "get"]},
  {cwd: "widgetbook", command: "flutter", args: ["pub", "get"]},
  {cwd: "widgetbook", command: "dart", args: ["run", "build_runner", "build", "--delete-conflicting-outputs"]},
]);

function bootstrap(root) {
  for (const step of bootstrapSteps) {
    console.log(`$ (cd ${step.cwd} && ${step.command} ${step.args.join(" ")})`);
    execFileSync(step.command, step.args, {cwd: path.join(root, step.cwd), stdio: "inherit"});
  }
}

/** What still ties code to the root package's lib/. */
export function pagesProblems({files, read}) {
  const problems = [];
  const left = files.filter((file) => file.startsWith("lib/"));
  if (left.length > 0) problems.push(`${left.length} file(s) remain under lib/, e.g. ${left[0]}.`);
  if (read(`${pagesDir}pubspec.yaml`) == null) problems.push(`${pagesDir}pubspec.yaml is missing.`);
  if (!new RegExp(`^  - ${escapeRegExp(pagesDir.slice(0, -1))}$`, "mu").test(read("pubspec.yaml") ?? "")) {
    problems.push(`The root pubspec's workspace must list ${pagesDir.slice(0, -1)}.`);
  }
  if (!(read(contextMapPath) ?? "").includes(`"pages": "${pagesLib}"`)) {
    problems.push(`${contextMapPath} must give the pages root as ${pagesLib}.`);
  }
  if (!(read(policyPath) ?? "").includes(`  ${pagesName}: {`)) problems.push(`${policyPath} has no ${pagesName} policy.`);
  for (const file of files) {
    if (file.endsWith("pubspec.yaml") && file !== "pubspec.yaml" &&
        new RegExp(`^  ${rootName}:`, "mu").test(read(file) ?? "")) {
      problems.push(`${file} still depends on ${rootName}.`);
    }
    // The root package's own tests and integration tests may import it; no
    // other package can.
    if (file.endsWith(".dart") && !/^(?:test|integration_test)\//u.test(file) &&
        rootImport.test(read(file) ?? "")) {
      problems.push(`${file} still imports package:${rootName}/.`);
    }
  }
  return problems;
}

export function runCli(argv) {
  const args = parseArgs(argv);
  if (args.mode === "help") {
    printHelp();
    return 0;
  }
  const root = args.root ? path.resolve(args.root) : fromRepo();
  const files = trackedFiles(root);
  if (args.mode === "verify") {
    const problems = pagesProblems({files, read: reader(root)});
    if (problems.length > 0) {
      console.error(`Pages package check failed (${problems.length} problem(s)):`);
      for (const problem of problems) console.error(`- ${problem}`);
      return 1;
    }
    console.log(`The shared pages live wholly in ${pagesDir}, and no package but the root depends on ${rootName}.`);
    return 0;
  }
  const plan = buildPlan({root, files});
  if (args.mode === "plan") {
    console.log(JSON.stringify({package: pagesName, moves: plan.moves.size, imports: plan.imports,
      codegen: plan.codegen}, null, 2));
    return 0;
  }
  applyPlan({root, files, plan});
  if (args.bootstrap) bootstrap(root);
  return 0;
}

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
