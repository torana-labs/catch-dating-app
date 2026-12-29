// Every bounded context is its own package, packages/catch_<id>/ (#1481).
// The pure parts of tool/architecture/promote_context_package.mjs, which
// scaffolds a new context's package: its pubspec and starter files, and the
// checks --verify runs on every context package.
import path from "node:path";
import {manualSourceRootReaders, retiredContextsRoot} from "../../lib/catch_source_roots.mjs";
import {pathTextExcluded} from "./dart_moves.mjs";

/** [text] with every regular-expression metacharacter escaped. */
export function escapeRegExp(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&");
}

// Files that keep old package URIs on purpose: the path rewrite's exclusions,
// and the lint probe fixtures and rule tests (synthetic legacy-shaped paths).
export const mentionExcluded = [
  ...pathTextExcluded,
  /^tool\/check_catch_ui_lints\.sh$/u,
  /^tool\/catch_ui_lints_probe\//u,
  /^test\/tool\/catch_[a-z0-9_]+_test\.dart$/u,
];

export const sourceRootModules = Object.freeze([
  "catch_source_roots.mjs",
  "package:catch_ui_lints/source_roots.dart",
  // A rule inside the lint package imports the mirror relatively.
  "import 'source_roots.dart';",
  // A reader outside the workspace's lint package reads the map itself.
  "tool/architecture/context_map.json",
]);

/** The dev dependencies a package's generators need. */
function codegenDevDependencies(codegen) {
  const generators = [
    ...(codegen.json ? ["json_serializable"] : []),
    ...(codegen.freezed ? ["freezed"] : []),
    ...(codegen.riverpod ? ["riverpod_generator"] : []),
  ];
  return generators.length === 0 ? [] : ["build_runner", ...generators];
}

export function packageNameOf(id) {
  return `catch_${id}`;
}

export function packageDirOf(id) {
  return `packages/${packageNameOf(id)}/`;
}

/** Where context [id] lived before it became a package, which stays empty. */
export function retiredFolderOf(id) {
  return `${retiredContextsRoot}${id}/`;
}

/** The schema contract generator, which writes untracked Dart into some context packages. */
export const contractGeneratorPath = "tool/contracts/generate_schema_contracts.mjs";

/**
 * Which layers a context package holds (domain, data, actions, parts, and
 * data/generated), read from its files. The generated layer is untracked, so
 * [read], when given, also finds it in the schema contract generator's
 * targets.
 */
export function contextLayers(id, files, read) {
  const root = `${packageDirOf(id)}lib/`;
  const layers = new Set();
  const generator = read?.(contractGeneratorPath) ?? "";
  if (generator.includes(`"${root}data/generated"`)) layers.add("data/generated");
  for (const file of files) {
    if (!file.startsWith(root)) continue;
    const below = file.slice(root.length).split("/");
    if (below.length > 1) layers.add(below[0]);
    if (below[0] === "data" && below[1] === "generated") layers.add("data/generated");
  }
  return layers;
}

/** The version constraint a pubspec gives [name] in its dependency blocks. */
export function pubspecConstraint(pubspec, name) {
  const match = new RegExp(`^  ${escapeRegExp(name)}:[ \\t]*(\\S.*)$`, "mu").exec(pubspec);
  return match == null ? null : match[1].trim();
}

/**
 * The lines a pubspec's dependency blocks give [name]: one line for a version
 * constraint, or the key and its indented body for a block such as
 * `flutter: sdk: flutter`. Null when the pubspec does not name it.
 */
export function pubspecDependencyLines(pubspec, name) {
  const lines = pubspec.split("\n");
  const key = new RegExp(`^  ${escapeRegExp(name)}:[ \\t]*(.*)$`, "u");
  let block = null;
  for (let start = 0; start < lines.length; start += 1) {
    const top = /^([A-Za-z_]+):/u.exec(lines[start]);
    if (top != null) block = top[1];
    if (!dependencyBlocks.includes(block)) continue;
    const match = key.exec(lines[start]);
    if (match == null) continue;
    const inline = match[1].replace(/\s*#.*$/u, "").trim();
    if (inline !== "") return [`  ${name}: ${inline}`];
    const body = [];
    for (let index = start + 1; index < lines.length && /^ {4,}\S/u.test(lines[index]); index += 1) {
      body.push(lines[index].replace(/\s+#.*$/u, ""));
    }
    return body.length === 0 ? null : [`  ${name}:`, ...body];
  }
  return null;
}

const dependencyBlocks = Object.freeze(["dependencies", "dev_dependencies", "dependency_overrides"]);

// The SDK packages, first in a block as Flutter's templates place them.
const sdkPackages = Object.freeze(["flutter", "flutter_localizations", "flutter_test"]);
// Flutter's Material and Cupertino libraries ship outside the SDK but build
// on it, so a package that imports either declares the Flutter SDK too.
const flutterUiPackages = Object.freeze(["cupertino_ui", "material_ui"]);
const sdkFirst = (left, right) =>
  Number(!sdkPackages.includes(left)) - Number(!sdkPackages.includes(right)) || left.localeCompare(right);

/**
 * The new package's pubspec. Workspace packages are path dependencies; SDK
 * packages copy the root's `sdk:` block; others take the root package's
 * constraint. A package that imports Flutter, or its Material or Cupertino
 * library, gets the Flutter SDK and flutter_test for its own tests. A package
 * that is not a context, such as the shared pages, passes its own description. No analyzer pin: only the catch_ui lint plugin depends on the analyzer.
 */
export function renderPubspec({id, owns, imports, workspacePackages, rootPubspec, codegen,
  description = `The ${id} bounded context. ${owns}`}) {
  const dir = packageDirOf(id);
  const lines = [
    `name: ${packageNameOf(id)}`,
    `description: ${JSON.stringify(description)}`,
    "version: 0.1.0",
    "publish_to: 'none'",
    "resolution: workspace",
    "",
    "environment:",
    "  sdk: ^3.12.0",
    "",
    "dependencies:",
  ];
  const fromRoot = (name) => {
    const entry = pubspecDependencyLines(rootPubspec, name);
    if (entry == null) throw new Error(`The root pubspec gives no constraint for ${name}.`);
    return entry;
  };
  const dependencies = new Set(imports);
  if (codegen.json) dependencies.add("json_annotation");
  if (flutterUiPackages.some((name) => dependencies.has(name))) dependencies.add("flutter");
  for (const name of [...dependencies].sort(sdkFirst)) {
    const local = workspacePackages.find((candidate) => candidate.name === name);
    if (local != null) {
      lines.push(`  ${name}:`, `    path: ${path.posix.relative(dir, local.dir === "" ? "." : local.dir)}`);
      continue;
    }
    lines.push(...fromRoot(name));
  }
  const devDependencies = ["flutter_lints",
    ...(dependencies.has("flutter") ? ["flutter_test"] : []),
    ...codegenDevDependencies(codegen)];
  lines.push("", "dev_dependencies:");
  for (const name of devDependencies.sort(sdkFirst)) lines.push(...fromRoot(name));
  return `${lines.join("\n")}\n`;
}

export const analysisOptions = "include: ../../analysis_options.yaml\n\nanalyzer:\n  exclude:\n    - build/**\n";

/**
 * A manual source-root reader sees a context package when it reads the
 * source-roots module or names the package. A reader with `layers` only
 * reads those layers, so it is held to a context that has one of them.
 */
export function readerSeesPackage(text, id) {
  return sourceRootModules.some((module) => text.includes(module)) ||
    new RegExp(`(?<![A-Za-z0-9_])${escapeRegExp(packageNameOf(id))}(?![A-Za-z0-9_])`, "u").test(text);
}

export function readerCoverageProblems({id, layers, readers = manualSourceRootReaders, read}) {
  const problems = [];
  for (const reader of readers) {
    if (reader.layers != null && !reader.layers.some((layer) => layers.has(layer))) continue;
    const text = read(reader.path);
    if (text == null) {
      problems.push(`${reader.path} is listed as a source-root reader but does not exist.`);
    } else if (!readerSeesPackage(text, id)) {
      problems.push(`${reader.path} does not see ${packageDirOf(id)}lib/ (${reader.reason}).`);
    }
  }
  return problems;
}

/** What must hold for context [id], which lives in its package. */
export function promotionProblems({map, id, files, read, readers = manualSourceRootReaders}) {
  const problems = [];
  const name = packageNameOf(id);
  const dir = packageDirOf(id);
  const context = map.contexts.find((candidate) => candidate.id === id);
  if (context == null) return [`${id} is not a context in tool/architecture/context_map.json.`];
  if (context.package !== name) {
    problems.push(`tool/architecture/context_map.json must give ${id} "package": "${name}".`);
  }
  const from = retiredFolderOf(id);
  const left = files.filter((file) => file.startsWith(from));
  if (left.length > 0) problems.push(`${left.length} file(s) remain under ${from}, e.g. ${left[0]}.`);
  // Read, not looked up in the tracked list: --verify runs right after --apply, before git add.
  if (read(`${dir}pubspec.yaml`) == null) problems.push(`${dir}pubspec.yaml is missing.`);
  if (!files.includes(`${dir}lib/${id}.dart`)) problems.push(`${dir}lib/${id}.dart, the public API, is missing.`);
  const workspace = read("pubspec.yaml") ?? "";
  if (!new RegExp(`^  - ${escapeRegExp(dir.slice(0, -1))}$`, "mu").test(workspace)) {
    problems.push(`The root pubspec's workspace must list ${dir.slice(0, -1)}.`);
  }
  if ((read("nx.json") ?? "").includes(`"{workspaceRoot}/${from}`)) {
    problems.push(`nx.json still has an input under {workspaceRoot}/${from}.`);
  }
  const oldUri = `package:catch_dating_app/${from.slice("lib/".length)}`;
  for (const file of files) {
    if (!/\.(?:dart|md|json|mjs|yaml|arb)$/u.test(file)) continue;
    // Synthetic fixtures keep old shapes on purpose.
    if (mentionExcluded.some((pattern) => pattern.test(file))) continue;
    if ((read(file) ?? "").includes(oldUri)) problems.push(`${file} still names ${oldUri}.`);
  }
  problems.push(...readerCoverageProblems({id, layers: contextLayers(id, files, read), readers, read}));
  return problems;
}

/**
 * What still ties code to the root package. Its lib/ is empty (#1481, #3094),
 * so only its own tests may import it and no package may depend on it.
 */
export function rootPackageProblems({files, read}) {
  const left = files.filter((file) => file.startsWith("lib/"));
  const problems = left.length === 0 ? [] :
    [`${left.length} file(s) are back under lib/, e.g. ${left[0]}; code belongs in an app or a package.`];
  for (const file of files) {
    if (file.endsWith("/pubspec.yaml") && /^ {2}catch_dating_app:/mu.test(read(file) ?? "")) {
      problems.push(`${file} depends on the root package, catch_dating_app.`);
    }
    if (file.endsWith(".dart") && !/^(?:test|integration_test)\//u.test(file) &&
        !mentionExcluded.some((pattern) => pattern.test(file)) &&
        /^(?:import|export)\s+['"]package:catch_dating_app\//mu.test(read(file) ?? "")) {
      problems.push(`${file} imports the root package, catch_dating_app.`);
    }
  }
  return problems;
}

// What a new context starts from: the annotations its Freezed models, JSON
// shapes and generated providers use, with their generators. The context
// adds packages as its code needs them and widens its package-graph policy
// to match.
export const scaffoldImports = Object.freeze(["freezed_annotation", "riverpod_annotation"]);
export const scaffoldCodegen = Object.freeze({json: true, freezed: true, riverpod: true});

/** The packages a scaffolded pubspec declares, which its starter policy allows. */
export function scaffoldDependencies() {
  return [...scaffoldImports, ...(scaffoldCodegen.json ? ["json_annotation"] : [])].sort();
}

export function renderBarrel(id) {
  return [
    `// Public API of the ${id} context: what other contexts, pages and apps may`,
    "// import. Export a file here when code outside the context first needs it;",
    "// parts/ widgets stay out unless a page or app draws them.",
    "",
  ].join("\n");
}

export function renderReadme(id, owns) {
  const title = id.split("_").map((word) => word[0].toUpperCase() + word.slice(1)).join(" ");
  return [
    "---",
    "status: active",
    "---",
    "",
    `# ${title}`,
    "",
    `${owns}`,
    "",
    "## Layout",
    "",
    `- \`${id}.dart\` is the public API: the only file other contexts, pages`,
    "  and apps import.",
    "- `domain/` holds Freezed models, value objects and pure rules.",
    "- `data/` holds repositories, Firebase adapters and query providers. It is",
    "  the only layer that imports `cloud_firestore`.",
    "- `actions/` holds mutations and their controllers.",
    "- `parts/` holds bindings from domain data to `catch_ui` components. They",
    "  take values and callbacks and watch no provider.",
    "",
    "Add only the folders the context uses. Screens, view models and flow",
    "controllers live in an app or in `packages/catch_pages/lib/`, never here. See",
    "docs/app_architecture.md, Bounded Context Contract.",
    "",
  ].join("\n");
}

/** The starter package-graph policy for a scaffolded context package. */
export function renderPolicy(id, owns) {
  const name = packageNameOf(id);
  const list = (values) => `[${values.map((value) => JSON.stringify(value)).join(", ")}]`;
  return [
    `  // ${owns} Scaffolded by promote_context_package.mjs: widen`,
    "  // allowedPackages as the context's code needs more.",
    `  ${name}: {`,
    `    context: ${JSON.stringify(id)},`,
    `    projectRoot: ${JSON.stringify(packageDirOf(id).slice(0, -1))},`,
    "    requiredPackages: [],",
    `    allowedPackages: ${list(scaffoldDependencies())},`,
    `    forbiddenPackages: ${list(["health", "razorpay_flutter"])},`,
    "    requiredPlugins: [],",
    `    forbiddenPlugins: ${list(["health", "razorpay_flutter"])},`,
    `    boundary: ${JSON.stringify(`${id} context`)},`,
    "  },",
  ].join("\n");
}
