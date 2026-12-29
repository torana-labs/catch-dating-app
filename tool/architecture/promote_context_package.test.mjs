import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {manualSourceRootReaders} from "../lib/catch_source_roots.mjs";
import {loadContextMap} from "./check_context_map.mjs";
import {
  contextLayers,
  escapeRegExp,
  promotionProblems,
  readerCoverageProblems,
  pubspecDependencyLines,
  readerSeesPackage,
  renderPolicy,
  renderPubspec,
  rootPackageProblems,
  scaffoldDependencies,
} from "./lib/context_promotion.mjs";
import {
  bootstrapSteps,
  buildPlan,
  dependents,
  parseArgs,
  withContextEntry,
  withCoveragePackage,
  withNxPackageInputs,
  withPackagePolicy,
  withScanPrefix,
  withSpecRow,
  withHostTrigger,
  withPathDependency,
  withWorkspaceMember,
} from "./promote_context_package.mjs";

const map = {
  roots: {},
  contexts: [
    {id: "account", owns: "Accounts.", package: "catch_account"},
    {id: "formats", owns: "Formats.", package: "catch_formats"},
  ],
};

// A reader text that sees catch_formats, and one that does not.
const seeing = "roots: packages/catch_formats/lib/\n";
const blind = "roots: lib/ packages/platform/lib/\n";

const promotedFiles = [
  "pubspec.yaml",
  "packages/catch_formats/pubspec.yaml",
  "packages/catch_formats/lib/formats.dart",
  "packages/catch_formats/lib/domain/plan.dart",
  ...manualSourceRootReaders.map((reader) => reader.path),
];

function reading({blindTo = new Set(), overrides = {}} = {}) {
  return (file) => {
    if (file in overrides) return overrides[file];
    if (file === "pubspec.yaml") return "workspace:\n  - packages/catch_formats\n";
    if (manualSourceRootReaders.some((reader) => reader.path === file)) {
      return blindTo.has(file) ? blind : seeing;
    }
    return "";
  };
}

test("verify passes when every reader sees the promoted package", () => {
  assert.deepEqual(promotionProblems({map, id: "formats", files: promotedFiles, read: reading()}), []);
});

test("verify names files back in lib/, and imports of and dependencies on the root package", () => {
  const files = {
    "lib/pages/event/x.dart": "",
    "pubspec.yaml": "name: catch_dating_app\n",
    "apps/host/pubspec.yaml": "dependencies:\n  catch_dating_app:\n    path: ../..\n",
    "apps/host/lib/main.dart": "import 'package:catch_dating_app/pages/x.dart';\n",
    "test/architecture/x_test.dart": "import 'package:catch_dating_app/pages/x.dart';\n",
  };
  assert.deepEqual(rootPackageProblems({files: Object.keys(files), read: (file) => files[file] ?? null}), [
    "1 file(s) are back under lib/, e.g. lib/pages/event/x.dart; code belongs in an app or a package.",
    "apps/host/pubspec.yaml depends on the root package, catch_dating_app.",
    "apps/host/lib/main.dart imports the root package, catch_dating_app.",
  ]);
});

function assertEachSkippedReaderFails(files, expectedCount) {
  const layers = contextLayers("formats", files);
  const held = manualSourceRootReaders.filter((reader) =>
    reader.layers == null || reader.layers.some((layer) => layers.has(layer)));
  assert.equal(held.length, expectedCount);
  assert.deepEqual(promotionProblems({map, id: "formats", files, read: reading()}), []);
  for (const reader of held) {
    const problems = promotionProblems({map, id: "formats", files,
      read: reading({blindTo: new Set([reader.path])})});
    assert.equal(problems.length, 1, reader.path);
    assert.ok(problems[0].startsWith(`${reader.path} does not see packages/catch_formats/lib/`), problems[0]);
  }
}

test("verify fails, naming the reader, when any one reader a domain-only context needs is skipped", () => {
  const unlayered = manualSourceRootReaders.filter((reader) => reader.layers == null).length;
  assertEachSkippedReaderFails(promotedFiles, unlayered);
});

test("verify holds a context with every layer to all the readers, and fails on each one skipped", () => {
  const everyLayer = [...promotedFiles,
    "packages/catch_formats/lib/data/generated/request.g.dart",
    "packages/catch_formats/lib/actions/plan_action.dart",
    "packages/catch_formats/lib/parts/plan_row.dart"];
  assertEachSkippedReaderFails(everyLayer, manualSourceRootReaders.length);
});

test("the generated layer, which is untracked, is read from the contract generator's targets", () => {
  const generator = (target) => (file) => file === "tool/contracts/generate_schema_contracts.mjs"
    ? `const owned = new Map([["Request", "${target}"]]);` : null;
  assert.ok(!contextLayers("formats", promotedFiles).has("data/generated"));
  assert.ok(!contextLayers("formats", promotedFiles, generator("packages/catch_events/lib/data/generated")).has("data/generated"));
  // The retired root no longer counts.
  assert.ok(!contextLayers("formats", promotedFiles, generator("lib/contexts/formats/data/generated")).has("data/generated"));
  assert.ok(contextLayers("formats", promotedFiles, generator("packages/catch_formats/lib/data/generated")).has("data/generated"));
});

test("a reader of one layer is held only to contexts that have that layer", () => {
  const parts = manualSourceRootReaders.find((reader) =>
    reader.path === "packages/catch_ui_lints/lib/src/catch_ui_rules.dart");
  const read = () => blind;
  assert.deepEqual(readerCoverageProblems({id: "formats", layers: new Set(["domain"]),
    readers: [parts], read}), []);
  assert.equal(readerCoverageProblems({id: "formats", layers: new Set(["domain", "parts"]),
    readers: [parts], read}).length, 1);
});

test("a reader sees a package by name or through the source-roots module", () => {
  assert.equal(readerSeesPackage("import {contextPackageRoots} from \"../lib/catch_source_roots.mjs\";", "x"), true);
  assert.equal(readerSeesPackage("import 'package:catch_ui_lints/source_roots.dart';", "x"), true);
  assert.equal(readerSeesPackage("'^(catch_dating_app|catch_formats)$'", "formats"), true);
  assert.equal(readerSeesPackage("catch_formats_extra", "formats"), false);
});

test("verify reports a file under the retired folder, a missing package and a stale URI", () => {
  const unpromoted = {...map, contexts: map.contexts.map(({package: _, ...context}) => context)};
  const files = [...promotedFiles, "lib/contexts/formats/domain/left.dart", "apps/host/lib/a.dart"];
  const problems = promotionProblems({map: unpromoted, id: "formats", files,
    read: reading({overrides: {
      "pubspec.yaml": "workspace:\n  - packages/kernel\n",
      "packages/catch_formats/pubspec.yaml": null,
      "apps/host/lib/a.dart": "import 'package:catch_dating_app/contexts/formats/formats.dart';\n",
    }})});
  assert.deepEqual(problems.map((problem) => problem.split(" ")[0]), [
    "tool/architecture/context_map.json",
    "1",
    "packages/catch_formats/pubspec.yaml",
    "The",
    "apps/host/lib/a.dart",
  ]);
  // The new pubspec is read from disk, so verify passes before it is tracked.
  assert.deepEqual(promotionProblems({map, id: "formats",
    files: promotedFiles.filter((file) => file !== "packages/catch_formats/pubspec.yaml"), read: reading()}), []);
});

test("the pubspec names workspace packages by path and others by the root's constraint", () => {
  const pubspec = renderPubspec({
    id: "formats",
    owns: "Formats.",
    imports: ["catch_kernel", "meta"],
    workspacePackages: [{name: "catch_kernel", dir: "packages/kernel/", lib: "packages/kernel/lib/"}],
    rootPubspec: "dependencies:\n  meta: ^1.18.0\n  json_annotation: ^4.12.0\n" +
      "dev_dependencies:\n  build_runner: ^2.16.1\n  flutter_lints: ^6.0.0\n  json_serializable: ^6.15.2\n",
    codegen: {json: true, freezed: false, riverpod: false},
  });
  assert.match(pubspec, /^name: catch_formats$/mu);
  assert.match(pubspec, /^ {2}catch_kernel:\n {4}path: \.\.\/kernel$/mu);
  assert.match(pubspec, /^ {2}json_annotation: \^4\.12\.0$/mu);
  assert.doesNotMatch(pubspec, /analyzer/u);
  assert.match(pubspec, /dev_dependencies:\n {2}build_runner: \^2\.16\.1\n {2}flutter_lints: \^6\.0\.0\n {2}json_serializable/u);
});

test("pubspec and map edits are textual and in place", () => {
  const pubspec = "name: x\n\ndependencies:\n  catch_kernel:\n    path: ../kernel\n  meta: ^1.0.0\n\ndev_dependencies:\n  test: any\n";
  assert.equal(withPathDependency(pubspec, "catch_formats", "../catch_formats"),
    "name: x\n\ndependencies:\n  catch_formats:\n    path: ../catch_formats\n  catch_kernel:\n    path: ../kernel\n  meta: ^1.0.0\n\ndev_dependencies:\n  test: any\n");
  assert.equal(withPathDependency("dependencies:\n  zed: any\n\nflutter:\n", "catch_formats", "x"),
    "dependencies:\n  catch_formats:\n    path: x\n  zed: any\n\nflutter:\n");
  assert.equal(withWorkspaceMember("workspace:\n  - apps/host\n  - packages/kernel\n\n", "packages/catch_formats"),
    "workspace:\n  - apps/host\n  - packages/catch_formats\n  - packages/kernel\n\n");
});

test("the Host website's push paths gain the package among the package lines", () => {
  const workflow = [
    "on:",
    "  push:",
    "    paths:",
    '      - "lib/**"',
    '      - "packages/catch_tokens/**"',
    '      - "packages/kernel/**"',
    '      - "pubspec.yaml"',
    "",
  ].join("\n");
  const added = withHostTrigger(workflow, "packages/catch_formats/");
  assert.equal(added, workflow.replace('      - "packages/catch_tokens/**"',
    '      - "packages/catch_formats/**"\n      - "packages/catch_tokens/**"'));
  assert.equal(withHostTrigger(added, "packages/catch_formats/"), added);
  assert.equal(withHostTrigger(workflow, "packages/catch_zed/"),
    workflow.replace('      - "packages/catch_tokens/**"', '      - "packages/catch_tokens/**"\n      - "packages/catch_zed/**"'));
  assert.throws(() => withHostTrigger("on:\n  push:\n", "packages/catch_formats/"), /no package push paths/u);
});

test("a context id is a plain identifier, and regexes built from it match it literally", () => {
  const owns = ["--owns", "Rooms."];
  assert.equal(parseArgs(["--plan", "--context", "formats", ...owns]).context, "formats");
  assert.throws(() => parseArgs(["--plan", "--context", "../formats", ...owns]), /context id/u);
  assert.throws(() => parseArgs(["--plan", "--context", "a.b", ...owns]), /context id/u);
  assert.throws(() => parseArgs(["--plan", "--context", "rooms"]), /--owns/u);
  assert.throws(() => parseArgs(["--apply", "--context", "rooms", "--owns", "rooms"]), /one sentence/u);
  assert.equal(parseArgs(["--verify"]).context, null);
  assert.equal(escapeRegExp("a.b*(c)[d]\\"), "a\\.b\\*\\(c\\)\\[d\\]\\\\");
  assert.equal(readerSeesPackage("catch_aXb", "a.b"), false);
});

const flutterRoot = [
  "name: catch_dating_app",
  "",
  "dependencies:",
  "  flutter:",
  "    sdk: flutter",
  "  flutter_localizations:",
  "    sdk: flutter # localized widgets",
  "  meta: ^1.18.0",
  "  riverpod_annotation: ^4.0.8",
  "",
  "dev_dependencies:",
  "  flutter_test:",
  "    sdk: flutter",
  "  build_runner: ^2.16.1",
  "  flutter_lints: ^6.0.0",
  "  riverpod_generator: ^4.0.10",
  "",
  "flutter:",
  "  uses-material-design: true",
  "",
].join("\n");

test("a pubspec entry is its constraint line or its key and indented block", () => {
  assert.deepEqual(pubspecDependencyLines(flutterRoot, "meta"), ["  meta: ^1.18.0"]);
  assert.deepEqual(pubspecDependencyLines(flutterRoot, "flutter"), ["  flutter:", "    sdk: flutter"]);
  assert.deepEqual(pubspecDependencyLines(flutterRoot, "flutter_localizations"),
    ["  flutter_localizations:", "    sdk: flutter"]);
  assert.deepEqual(pubspecDependencyLines(flutterRoot, "flutter_test"), ["  flutter_test:", "    sdk: flutter"]);
  assert.equal(pubspecDependencyLines(flutterRoot, "uses-material-design"), null);
  assert.equal(pubspecDependencyLines(flutterRoot, "absent"), null);
});

test("a Flutter context's pubspec takes flutter: sdk first and flutter_test: sdk for its tests", () => {
  const pubspec = renderPubspec({
    id: "account",
    owns: "Sign-in.",
    imports: ["catch_kernel", "flutter", "meta", "riverpod_annotation"],
    workspacePackages: [{name: "catch_kernel", dir: "packages/kernel/", lib: "packages/kernel/lib/"}],
    rootPubspec: flutterRoot,
    codegen: {json: false, freezed: false, riverpod: true},
  });
  assert.match(pubspec, /\ndependencies:\n {2}flutter:\n {4}sdk: flutter\n {2}catch_kernel:\n {4}path: \.\.\/kernel\n {2}meta: \^1\.18\.0\n {2}riverpod_annotation: \^4\.0\.8\n/u);
  assert.match(pubspec, /\ndev_dependencies:\n {2}flutter_test:\n {4}sdk: flutter\n {2}build_runner: \^2\.16\.1\n {2}flutter_lints: \^6\.0\.0\n {2}riverpod_generator: \^4\.0\.10\n$/u);

  const pure = renderPubspec({id: "reviews", owns: "Reviews.", imports: ["meta"], workspacePackages: [],
    rootPubspec: flutterRoot, codegen: {json: false, freezed: false, riverpod: false}});
  assert.doesNotMatch(pure, /flutter_test|build_runner|sdk: flutter/u);

  // Material ships as material_ui, outside the SDK, and builds on it.
  const material = renderPubspec({id: "safety", owns: "Safety.", imports: ["material_ui"], workspacePackages: [],
    rootPubspec: flutterRoot.replace("  meta:", "  material_ui: ^1.14.0\n  meta:"), codegen: {json: false, freezed: false, riverpod: false}});
  assert.match(material, /\ndependencies:\n {2}flutter:\n {4}sdk: flutter\n {2}material_ui: \^1\.14\.0\n/u);
  assert.match(material, /\ndev_dependencies:\n {2}flutter_test:\n {4}sdk: flutter\n/u);
  assert.throws(() => renderPubspec({id: "x", owns: "X.", imports: ["absent"], workspacePackages: [],
    rootPubspec: flutterRoot, codegen: {json: false, freezed: false, riverpod: false}}),
  /no constraint for absent/u);
});

test("--apply regenerates contract Dart and resolves the workspace and Widgetbook unless told not to", () => {
  const owns = ["--owns", "Rooms."];
  assert.equal(parseArgs(["--apply", "--context", "rooms", ...owns]).bootstrap, true);
  assert.equal(parseArgs(["--apply", "--context", "rooms", ...owns, "--no-bootstrap"]).bootstrap, false);
  assert.deepEqual(bootstrapSteps.map((step) => `${step.cwd}: ${step.command} ${step.args.join(" ")}`), [
    ".: node tool/contracts/generate_schema_contracts.mjs",
    ".: flutter pub get",
    "widgetbook: flutter pub get",
  ]);
});

test("the command line runs after every module constant is initialized", () => {
  // --apply reads hostWorkflowPath and bootstrapSteps; a CLI call above their
  // declarations throws "Cannot access ... before initialization".
  const source = fs.readFileSync(new URL("./promote_context_package.mjs", import.meta.url), "utf8");
  const entry = source.indexOf("\nif (isCliEntrypoint) {");
  const declarations = [...source.matchAll(/^(?:export )?const [A-Za-z]+ =/gmu)]
    .filter((match) => !match[0].includes("isCliEntrypoint"));
  assert.ok(entry > 0);
  for (const match of declarations) assert.ok(match.index < entry, `${match[0]} is declared after the CLI runs`);
});

test("--apply adds the package to every nx input list that names the kernel's lib/", () => {
  const list = (extra = []) => [
    '                "inputs": [',
    '                  "{workspaceRoot}/lib/**/*",',
    ...extra,
    '                  "{workspaceRoot}/packages/kernel/lib/**/*",',
    '                  "{workspaceRoot}/packages/platform/lib/**/*",',
    '                  "{workspaceRoot}/contracts/**/*"',
    "                ]",
  ];
  const nx = [...list(), "", '                  "{workspaceRoot}/lib/**/*",', ...list()].join("\n");
  const added = withNxPackageInputs(nx, "packages/catch_account/");
  const entry = '                  "{workspaceRoot}/packages/catch_account/lib/**/*",';
  assert.equal(added, [...list([entry]), "", '                  "{workspaceRoot}/lib/**/*",', ...list([entry])].join("\n"));
  assert.equal(withNxPackageInputs(added, "packages/catch_account/"), added);
  assert.throws(() => withNxPackageInputs('"{workspaceRoot}/lib/**/*",', "packages/catch_account/"), /no packages\/kernel/u);
});

test("--apply adds the package to the lanes scan prefixes in order", () => {
  const lanes = 'const a = 1;\nexport const contractsConsumerScanPrefixes = ["lib/", "packages/kernel/lib/",\n  "tool/contracts/"];\n';
  assert.equal(withScanPrefix(lanes, "packages/catch_account/"),
    'const a = 1;\nexport const contractsConsumerScanPrefixes = ["lib/", "packages/catch_account/lib/", "packages/kernel/lib/",\n  "tool/contracts/"];\n');
  assert.equal(withScanPrefix(lanes, "zz/"),
    'const a = 1;\nexport const contractsConsumerScanPrefixes = ["lib/", "packages/kernel/lib/",\n  "tool/contracts/", "zz/lib/"];\n');
  assert.equal(withScanPrefix(lanes, "packages/kernel/"), lanes);
  assert.throws(() => withScanPrefix("export const other = [];", "packages/catch_account/"), /no contractsConsumerScanPrefixes/u);
});

test("--apply adds the package to Flutter CI's measured packages", () => {
  const workflow = "run: tool --coverage-package '^(catch_dating_app|catch_formats)$' x\n";
  const added = withCoveragePackage(workflow, "catch_account");
  assert.equal(added, "run: tool --coverage-package '^(catch_dating_app|catch_formats|catch_account)$' x\n");
  assert.equal(withCoveragePackage(added, "catch_account"), added);
  assert.throws(() => withCoveragePackage("run: tool\n", "catch_account"), /no --coverage-package/u);
});


test("a new context is declared last in the map, on one line like the others", () => {
  const source = [
    "{",
    '  "contexts": [',
    '    {"id": "account", "owns": "Accounts.", "package": "catch_account"}',
    "  ],",
    '  "legacy": []',
    "}",
  ].join("\n");
  const added = withContextEntry(source, {id: "rooms", owns: 'Rooms "a" host books.', package: "catch_rooms"});
  assert.equal(added, source.replace('"catch_account"}\n',
    '"catch_account"},\n    {"id": "rooms", "owns": "Rooms \\"a\\" host books.", "package": "catch_rooms"}\n'));
  assert.deepEqual(JSON.parse(added).contexts.map((context) => context.id), ["account", "rooms"]);
  assert.throws(() => withContextEntry("{}", {id: "rooms"}), /no contexts list/u);
});

test("the context table gains the new context's row after the last one", () => {
  const spec = "### Contexts\n\n| # | Context | Owns |\n|---|---|---|\n| 1 | `account` | Accounts. |\n\nThe order.\n";
  assert.equal(withSpecRow(spec, 2, "rooms", "Rooms."),
    "### Contexts\n\n| # | Context | Owns |\n|---|---|---|\n| 1 | `account` | Accounts. |\n| 2 | `rooms` | Rooms. |\n\nThe order.\n");
  assert.throws(() => withSpecRow("no table\n", 2, "rooms", "Rooms."), /no context table/u);
});

test("a starter policy follows the last context package's policy and allows only what the scaffold declares", () => {
  const source = [
    "export const packageGraphPolicy = Object.freeze({",
    "  catch_account: {",
    '    context: "account",',
    "  },",
    "  catch_ui: {",
    "  },",
    "});",
  ].join("\n");
  const policy = renderPolicy("rooms", "Rooms.");
  const added = withPackagePolicy(source, policy);
  assert.equal(added, source.replace('    context: "account",\n  },\n', `    context: "account",\n  },\n${policy}\n`));
  assert.match(policy, /^ {2}catch_rooms: \{$/mu);
  assert.match(policy, /projectRoot: "packages\/catch_rooms",/u);
  assert.match(policy, new RegExp(`allowedPackages: ${escapeRegExp(JSON.stringify(scaffoldDependencies()).replaceAll(",", ", "))},`, "u"));
  assert.throws(() => withPackagePolicy("export const p = {};", policy), /no context package policy/u);
});

// A checkout with one context package and every file --apply edits.
function scaffoldFixture() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-context-scaffold-"));
  const files = {
    "pubspec.yaml": "name: catch_dating_app\n\nworkspace:\n  - packages/catch_account\n  - packages/catch_test_support\n\n" +
      "dependencies:\n  catch_account:\n    path: packages/catch_account\n  freezed_annotation: ^3.0.0\n" +
      "  json_annotation: ^4.12.0\n  riverpod_annotation: ^4.0.8\n\ndev_dependencies:\n  build_runner: ^2.17.2\n" +
      "  flutter_lints: ^6.0.0\n  freezed: ^4.0.1\n  json_serializable: ^6.15.2\n  riverpod_generator: ^4.0.10\n",
    "build.yaml": "targets:\n  $default:\n",
    "packages/catch_account/pubspec.yaml": "name: catch_account\n",
    "packages/catch_test_support/pubspec.yaml": "name: catch_test_support\n\ndependencies:\n  catch_account:\n    path: ../catch_account\n",
    "packages/catch_pages/pubspec.yaml": "name: catch_pages\n\ndependencies:\n  catch_account:\n    path: ../catch_account\n",
    "apps/consumer/pubspec.yaml": "name: catch_consumer_app\n\ndependencies:\n  catch_account:\n    path: ../../packages/catch_account\n",
    "apps/host/pubspec.yaml": "name: catch_host_app\n\ndependencies:\n  catch_account:\n    path: ../../packages/catch_account\n",
    "widgetbook/pubspec.yaml": "name: widgetbook_workspace\n\ndependencies:\n  catch_account:\n    path: ../packages/catch_account\n",
    "nx.json": '"inputs": [\n  "{workspaceRoot}/packages/catch_account/lib/**/*",\n  "{workspaceRoot}/packages/kernel/lib/**/*",\n]\n',
    "tool/nx/lanes.mjs": 'export const contractsConsumerScanPrefixes = ["lib/", "packages/catch_account/lib/"];\n',
    ".github/workflows/flutter-ci.yml": "run: x --coverage-package '^(catch_dating_app|catch_account)$'\n",
    ".github/workflows/host-website.yml": 'on:\n  push:\n    paths:\n      - "packages/catch_account/**"\n',
    "tool/platform/check_app_package_graph.mjs": 'export const packageGraphPolicy = Object.freeze({\n  catch_account: {\n    context: "account",\n  },\n});\n',
    "docs/app_architecture.md": "### Contexts\n\n| # | Context | Owns |\n|---|---|---|\n| 1 | `account` | Accounts. |\n",
    "tool/architecture/context_map.json": `${JSON.stringify({
      roots: {pages: "lib/pages/", kernel: "packages/kernel/lib/", platform: "packages/platform/lib/"},
      contexts: [{id: "account", owns: "Accounts.", package: "catch_account"}],
      legacy: [],
    }, null, 2).replace(/\{\n\s+"id": "account",\n\s+"owns": "Accounts.",\n\s+"package": "catch_account"\n\s+\}/u,
      '{"id": "account", "owns": "Accounts.", "package": "catch_account"}')}\n`,
  };
  for (const [file, text] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  }
  return {root, files: Object.keys(files)};
}

test("--plan scaffolds the package and registers it everywhere packages are listed by hand", (context) => {
  const {root, files} = scaffoldFixture();
  context.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const map = loadContextMap(fs.readFileSync(path.join(root, "tool/architecture/context_map.json"), "utf8"));
  const plan = buildPlan({root, files, map, id: "rooms", owns: "Rooms a host books."});
  const writes = plan.writes;
  assert.deepEqual(Object.keys(writes).sort(), [
    ".github/workflows/flutter-ci.yml",
    ".github/workflows/host-website.yml",
    "apps/consumer/pubspec.yaml",
    "apps/host/pubspec.yaml",
    "docs/app_architecture.md",
    "nx.json",
    "packages/catch_pages/pubspec.yaml",
    "packages/catch_rooms/analysis_options.yaml",
    "packages/catch_rooms/build.yaml",
    "packages/catch_rooms/lib/README.md",
    "packages/catch_rooms/lib/rooms.dart",
    "packages/catch_rooms/pubspec.yaml",
    "packages/catch_test_support/pubspec.yaml",
    "packages/catch_ui_lints/lib/src/source_roots.g.dart",
    "pubspec.yaml",
    "tool/architecture/context_map.json",
    "tool/nx/lanes.mjs",
    "tool/platform/check_app_package_graph.mjs",
    "widgetbook/pubspec.yaml",
  ]);
  assert.deepEqual(dependents.map((dependent) => dependent.pubspec).filter((file) => !(file in writes)), []);
  assert.match(writes["pubspec.yaml"], /^ {2}- packages\/catch_rooms$/mu);
  assert.match(writes["pubspec.yaml"], /^ {2}catch_rooms:\n {4}path: packages\/catch_rooms$/mu);
  assert.match(writes["apps/host/pubspec.yaml"], /^ {2}catch_rooms:\n {4}path: \.\.\/\.\.\/packages\/catch_rooms$/mu);
  assert.match(writes["packages/catch_test_support/pubspec.yaml"], /^ {4}path: \.\.\/catch_rooms$/mu);
  assert.match(writes["packages/catch_pages/pubspec.yaml"], /^ {4}path: \.\.\/catch_rooms$/mu);
  assert.match(writes["widgetbook/pubspec.yaml"], /^ {4}path: \.\.\/packages\/catch_rooms$/mu);
  assert.match(writes["packages/catch_rooms/pubspec.yaml"], /^name: catch_rooms\n/u);
  for (const name of scaffoldDependencies()) {
    assert.match(writes["packages/catch_rooms/pubspec.yaml"], new RegExp(`^ {2}${name}: `, "mu"), name);
  }
  assert.match(writes["packages/catch_rooms/lib/rooms.dart"], /^\/\/ Public API of the rooms context/u);
  assert.match(writes["packages/catch_rooms/lib/README.md"], /^---\nstatus: active\n---\n\n# Rooms\n\nRooms a host books\.\n/u);
  assert.match(writes["nx.json"], /packages\/catch_rooms\/lib\/\*\*\/\*/u);
  assert.match(writes["tool/nx/lanes.mjs"], /"packages\/catch_rooms\/lib\/"/u);
  assert.match(writes[".github/workflows/flutter-ci.yml"], /catch_account\|catch_rooms\)\$/u);
  assert.match(writes[".github/workflows/host-website.yml"], /"packages\/catch_rooms\/\*\*"/u);
  assert.match(writes["tool/platform/check_app_package_graph.mjs"], /^ {2}catch_rooms: \{$/mu);
  assert.match(writes["docs/app_architecture.md"], /^\| 2 \| `rooms` \| Rooms a host books\. \|$/mu);
  const next = loadContextMap(writes["tool/architecture/context_map.json"]);
  assert.deepEqual(next.contexts.at(-1), {id: "rooms", owns: "Rooms a host books.", package: "catch_rooms"});
  assert.match(writes["packages/catch_ui_lints/lib/src/source_roots.g.dart"], /'rooms': 'catch_rooms'/u);

  assert.throws(() => buildPlan({root, files, map, id: "account", owns: "Again."}), /already a context/u);
  assert.throws(() => buildPlan({root, files: [...files, "packages/catch_rooms/x.dart"], map, id: "rooms", owns: "Rooms."}),
    /already holds tracked files/u);
});
