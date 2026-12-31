#!/usr/bin/env node
// Scaffolds a new bounded context as its own package, packages/catch_<id>/,
// and checks every context package (#1481). Every context is a package:
// lib/contexts/ is retired. See --help.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {loadContextMap} from "./check_context_map.mjs";
import {packageRoots, trackedFiles} from "./lib/dart_moves.mjs";
import {renderSourceRootsDart, sourceRootsDartPath} from "./generate_source_roots.mjs";
import {
  analysisOptions,
  contractGeneratorPath,
  escapeRegExp,
  packageDirOf,
  packageNameOf,
  promotionProblems,
  rootPackageProblems,
  renderBarrel,
  renderPolicy,
  renderPubspec,
  renderReadme,
  scaffoldCodegen,
  scaffoldImports,
} from "./lib/context_promotion.mjs";

const contextMapPath = "tool/architecture/context_map.json";
const specPath = "docs/app_architecture.md";
export const policyPath = "tool/platform/check_app_package_graph.mjs";

// The packages that depend on every context: the shared pages (they draw any
// context), the root package (its tests), both apps, the test support package
// and Widgetbook.
export const dependents = Object.freeze([
  {pubspec: "pubspec.yaml", dir: "."},
  {pubspec: "packages/catch_pages/pubspec.yaml", dir: "packages/catch_pages"},
  {pubspec: "apps/consumer/pubspec.yaml", dir: "apps/consumer"},
  {pubspec: "apps/host/pubspec.yaml", dir: "apps/host"},
  {pubspec: "packages/catch_test_support/pubspec.yaml", dir: "packages/catch_test_support"},
  {pubspec: "widgetbook/pubspec.yaml", dir: "widgetbook"},
]);

export function parseArgs(argv) {
  const args = {mode: null, context: null, owns: null, root: null, bootstrap: true};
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
    else if (arg === "--owns") args.owns = value();
    else if (arg === "--root") args.root = value();
    else if (arg === "--no-bootstrap") args.bootstrap = false;
    else if (arg === "--help" || arg === "-h") args.mode = "help";
    else throw new Error(`Unknown argument: ${arg}`);
  }
  if (args.mode == null) throw new Error("Choose a mode: --plan, --apply or --verify.");
  if (["plan", "apply"].includes(args.mode)) {
    if (args.context == null) throw new Error(`--${args.mode} needs --context <id>.`);
    if (args.owns == null) throw new Error(`--${args.mode} needs --owns "<what the context owns>".`);
  }
  if (args.context != null && !/^[a-z][a-z0-9_]*$/u.test(args.context)) {
    throw new Error(`--context takes a context id such as formats, not ${args.context}.`);
  }
  if (args.owns != null && !/^[A-Z].*\.$/u.test(args.owns.trim())) {
    throw new Error("--owns takes one sentence that starts with a capital and ends with a period.");
  }
  return args;
}

function printHelp() {
  console.log(`Usage:
  node tool/architecture/promote_context_package.mjs --plan --context <id> --owns "<sentence>"
  node tool/architecture/promote_context_package.mjs --apply --context <id> --owns "<sentence>" [--no-bootstrap]
  node tool/architecture/promote_context_package.mjs --verify [--context <id>]

Every bounded context is its own package; lib/contexts/ is retired and
tool/architecture/check_context_map.mjs fails any file under it.

--plan prints what --apply would write. --apply scaffolds a new context as
packages/catch_<id>/: its pubspec, analysis and build options, an empty public
API (lib/<id>.dart) and a README beside it. It declares the context last in
${contextMapPath} and in the context table of ${specPath}, regenerates
${sourceRootsDartPath}, and registers the package where packages are listed by
hand: the workspace, the root, app, test support and Widgetbook pubspecs, the
nx contracts inputs, the lanes scan prefixes, Flutter CI's --coverage-package,
the Host website's push paths and a starter policy in ${policyPath}. Then it
runs flutter pub get at the root and in Widgetbook (--no-bootstrap skips it).
It does not commit.

--verify checks every context package (or only <id>): nothing under
lib/contexts/<id>/, no file names its old package: URI, the map and workspace
name the package, and every reader in manualSourceRootReaders
(tool/lib/catch_source_roots.mjs) sees packages/catch_<id>/lib/. Without
--context it also keeps the root package empty: no file under lib/, and only
its own tests import it.

After --apply (docs/app_architecture.md, Adding a context):
  1. Move the context's place in the map and the table if it should sit
     before a context that will import it.
  2. Add the lint probes in tool/check_catch_ui_lints.sh that place a file in
     the package, as the other contexts have.
  3. Run --verify, the lint harness and the tool buckets.`);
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
  const plan = buildPlan({root, files, map, id: args.context, owns: args.owns.trim()});
  if (args.mode === "plan") {
    console.log(JSON.stringify({context: plan.id, package: plan.package,
      writes: Object.keys(plan.writes).sort()}, null, 2));
    return 0;
  }
  applyPlan({root, plan});
  if (args.bootstrap) bootstrap(root);
  return 0;
}

// The workspace must resolve the new package, Widgetbook (which keeps its
// own lockfile) must resolve it too, and the schema contract generator's
// untracked output must exist before anything analyzes.
export const bootstrapSteps = Object.freeze([
  {cwd: ".", command: "node", args: [contractGeneratorPath]},
  {cwd: ".", command: "flutter", args: ["pub", "get"]},
  {cwd: "widgetbook", command: "flutter", args: ["pub", "get"]},
]);

function bootstrap(root) {
  for (const step of bootstrapSteps) {
    console.log(`$ (cd ${step.cwd} && ${step.command} ${step.args.join(" ")})`);
    execFileSync(step.command, step.args, {cwd: path.join(root, step.cwd), stdio: "inherit"});
  }
}

function runVerify({root, files, map, only}) {
  const ids = only != null ? [only] : map.contexts.map((context) => context.id);
  const problems = ids.flatMap((id) => promotionProblems({map, id, files, read: read(root)}));
  if (only == null) problems.push(...rootPackageProblems({files, read: read(root)}));
  if (problems.length > 0) {
    console.error(`Context package check failed (${problems.length} problem(s)):`);
    for (const problem of problems) console.error(`- ${problem}`);
    return 1;
  }
  console.log(`Contexts ${ids.join(", ")} live wholly in their packages and every source-root reader sees them.`);
  return 0;
}

/** Every file --apply writes for context [id], path to full text. */
export function buildPlan({root, files, map, id, owns}) {
  if (map.contexts.some((context) => context.id === id)) {
    throw new Error(`${id} is already a context in ${contextMapPath}.`);
  }
  const name = packageNameOf(id);
  const dir = packageDirOf(id);
  if (files.some((file) => file.startsWith(dir))) throw new Error(`${dir} already holds tracked files.`);
  const reader = read(root);
  const need = (file) => {
    const text = reader(file);
    if (text == null) throw new Error(`${file} is missing.`);
    return text;
  };
  const writes = {
    [`${dir}pubspec.yaml`]: renderPubspec({id, owns, imports: [...scaffoldImports],
      workspacePackages: packageRoots(root, files), rootPubspec: need("pubspec.yaml"), codegen: scaffoldCodegen}),
    [`${dir}analysis_options.yaml`]: analysisOptions,
    [`${dir}build.yaml`]: need("build.yaml"),
    [`${dir}lib/${id}.dart`]: renderBarrel(id),
    [`${dir}lib/README.md`]: renderReadme(id, owns),
  };
  const edit = (file, change) => {
    writes[file] = change(writes[file] ?? need(file));
  };
  edit("pubspec.yaml", (text) => withWorkspaceMember(text, dir.slice(0, -1)));
  for (const dependent of dependents) {
    edit(dependent.pubspec, (text) => withPathDependency(text, name, path.posix.relative(dependent.dir, dir.slice(0, -1))));
  }
  edit(nxPath, (text) => withNxPackageInputs(text, dir));
  edit(lanesPath, (text) => withScanPrefix(text, dir));
  edit(flutterCiPath, (text) => withCoveragePackage(text, name));
  edit(hostWorkflowPath, (text) => withHostTrigger(text, dir));
  edit(policyPath, (text) => withPackagePolicy(text, renderPolicy(id, owns)));
  edit(specPath, (text) => withSpecRow(text, map.contexts.length + 1, id, owns));
  edit(contextMapPath, (text) => withContextEntry(text, {id, owns, package: name}));
  writes[sourceRootsDartPath] = renderSourceRootsDart(JSON.parse(writes[contextMapPath]));
  return {id, package: name, dir, writes};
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

// Declares a context last in the map's contexts list, on one line like the
// others, so it may import every context before it.
export function withContextEntry(mapSource, context) {
  const lines = mapSource.split("\n");
  const start = lines.indexOf('  "contexts": [');
  const end = start < 0 ? -1 : lines.indexOf("  ],", start);
  if (end < 0) throw new Error(`${contextMapPath} has no contexts list.`);
  if (end > start + 1) lines[end - 1] = `${lines[end - 1]},`;
  const entry = Object.entries(context).map(([key, value]) => `${JSON.stringify(key)}: ${JSON.stringify(value)}`);
  lines.splice(end, 0, `    {${entry.join(", ")}}`);
  return lines.join("\n");
}

// Adds the context's row to the context table, which check_context_map.mjs
// holds equal to the map.
export function withSpecRow(spec, number, id, owns) {
  const lines = spec.split("\n");
  const row = /^\| \d+ \| `[a-z_]+` \| .+ \|$/u;
  const last = lines.findLastIndex((line) => row.test(line));
  if (last < 0) throw new Error(`${specPath} has no context table.`);
  lines.splice(last + 1, 0, `| ${number} | \`${id}\` | ${owns} |`);
  return lines.join("\n");
}

// Adds a policy after the last context package's policy.
export function withPackagePolicy(source, policy) {
  const lines = source.split("\n");
  const contexts = lines.flatMap((line, index) => (/^ {4}context: "/u.test(line) ? [index] : []));
  if (contexts.length === 0) throw new Error(`${policyPath} has no context package policy to follow.`);
  const close = lines.findIndex((line, index) => index > contexts.at(-1) && line === "  },");
  if (close < 0) throw new Error(`${policyPath} has an unclosed context package policy.`);
  lines.splice(close + 1, 0, policy);
  return lines.join("\n");
}

function applyPlan({root, plan}) {
  for (const [file, text] of Object.entries(plan.writes)) {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  }
  console.log(JSON.stringify({context: plan.id, package: plan.package,
    wrote: Object.keys(plan.writes).sort()}, null, 2));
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
