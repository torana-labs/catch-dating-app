import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {manualSourceRootReaders} from "../lib/catch_source_roots.mjs";
import {
  codegenOf,
  contextLayers,
  escapeRegExp,
  importedPackages,
  promotionMoves,
  promotionProblems,
  readerCoverageProblems,
  pubspecDependencyLines,
  readerSeesPackage,
  renderPubspec,
} from "./lib/context_promotion.mjs";
import {
  bootstrapSteps,
  parseArgs,
  publicApiOf,
  withCoveragePackage,
  withNxContextFolder,
  withNxPackageInputs,
  withScanPrefix,
  withContextPackage,
  withHostTrigger,
  withPathDependency,
  withWorkspaceMember,
} from "./promote_context_package.mjs";

const map = {
  roots: {contexts: "lib/contexts/"},
  contexts: [
    {id: "account", owns: "Accounts."},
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

function assertEachSkippedReaderFails(files, expectedCount) {
  const layers = contextLayers(map, "formats", files);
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
  assert.ok(!contextLayers(map, "formats", promotedFiles).has("data/generated"));
  assert.ok(!contextLayers(map, "formats", promotedFiles, generator("lib/contexts/events/data/generated")).has("data/generated"));
  for (const target of ["lib/contexts/formats/data/generated", "packages/catch_formats/lib/data/generated"]) {
    assert.ok(contextLayers(map, "formats", promotedFiles, generator(target)).has("data/generated"), target);
  }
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

test("verify reports what the move left behind", () => {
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

test("the plan moves the context folder into the package's lib/", () => {
  const files = ["lib/contexts/formats/formats.dart", "lib/contexts/formats/domain/a.dart",
    "lib/contexts/formatsx/b.dart"];
  assert.deepEqual([...promotionMoves(map, "formats", files)], [
    ["lib/contexts/formats/formats.dart", "packages/catch_formats/lib/formats.dart"],
    ["lib/contexts/formats/domain/a.dart", "packages/catch_formats/lib/domain/a.dart"],
  ]);
  assert.deepEqual(importedPackages([
    "import 'package:catch_kernel/a.dart';\nimport 'package:catch_dating_app/contexts/formats/b.dart';\n",
    "export 'package:meta/meta.dart';\nimport 'dart:io';\n",
  ], ["catch_formats", "catch_dating_app"]), ["catch_kernel", "meta"]);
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
  assert.equal(withContextPackage('    {"id": "formats", "owns": "A \\"b\\" c."},\n', "formats", "catch_formats"),
    '    {"id": "formats", "owns": "A \\"b\\" c.", "package": "catch_formats"},\n');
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
  assert.equal(parseArgs(["--plan", "--context", "formats"]).context, "formats");
  assert.throws(() => parseArgs(["--plan", "--context", "../formats"]), /context id/u);
  assert.throws(() => parseArgs(["--plan", "--context", "a.b"]), /context id/u);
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

test("codegen is read from the generator sections build_runner writes", () => {
  const sources = {
    "a.g.dart": "// GENERATED CODE - DO NOT MODIFY BY HAND\n\n// RiverpodGenerator\n",
    "b.g.dart": "part of 'b.dart';\n\n// JsonSerializableGenerator\n",
    "c.freezed.dart": "",
  };
  const read = (file) => sources[file];
  assert.deepEqual(codegenOf(["a.g.dart"], read), {json: false, freezed: false, riverpod: true});
  assert.deepEqual(codegenOf(["b.g.dart", "c.freezed.dart"], read), {json: true, freezed: true, riverpod: false});
  assert.deepEqual(codegenOf(["d.dart"], read), {json: false, freezed: false, riverpod: false});
});

test("--apply regenerates contract Dart, resolves the workspace and rebuilds Widgetbook's catalog unless told not to", () => {
  assert.equal(parseArgs(["--apply", "--context", "account"]).bootstrap, true);
  assert.equal(parseArgs(["--apply", "--context", "account", "--no-bootstrap"]).bootstrap, false);
  assert.deepEqual(bootstrapSteps.map((step) => `${step.cwd}: ${step.command} ${step.args.join(" ")}`), [
    ".: node tool/contracts/generate_schema_contracts.mjs",
    ".: flutter pub get",
    "widgetbook: dart run build_runner build --delete-conflicting-outputs",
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

test("--apply points nx inputs rooted at the context's folder at the package", () => {
  const nx = '"inputs": [\n  "{workspaceRoot}/lib/contexts/events/parts/**/*",\n  "{workspaceRoot}/lib/contexts/eventsx/a",\n  "{workspaceRoot}/lib/**/*"\n]';
  assert.equal(withNxContextFolder(nx, "lib/contexts/events/", "packages/catch_events/"),
    '"inputs": [\n  "{workspaceRoot}/packages/catch_events/lib/parts/**/*",\n  "{workspaceRoot}/lib/contexts/eventsx/a",\n  "{workspaceRoot}/lib/**/*"\n]');
  const left = promotionProblems({map, id: "formats", files: promotedFiles,
    read: (file) => file === "nx.json" ? '"{workspaceRoot}/lib/contexts/formats/domain/**/*"' : reading()(file)});
  assert.ok(left.includes("nx.json still has an input under {workspaceRoot}/lib/contexts/formats/."), left.join("\n"));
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

test("the plan names a missing public API and what code outside the context imports", () => {
  const sources = {
    "lib/contexts/safety/data/safety_repository.dart": "import 'package:catch_dating_app/contexts/safety/domain/blocked_user.dart';\n",
    "lib/contexts/safety/domain/blocked_user.dart": "class BlockedUser {}\n",
    "lib/pages/report.dart": "import 'package:catch_dating_app/contexts/safety/data/safety_repository.dart';\n",
    "apps/host/lib/guests.dart": "import \"package:catch_dating_app/contexts/safety/domain/blocked_user.dart\";\n" +
      "import 'package:catch_dating_app/contexts/safetynet/x.dart';\n",
    "lib/pages/report.g.dart": "import 'package:catch_dating_app/contexts/safety/domain/hidden.dart';\n",
  };
  const files = Object.keys(sources);
  const api = publicApiOf({files, read: (file) => sources[file], id: "safety", from: "lib/contexts/safety/"});
  assert.deepEqual(api, {barrel: "safety.dart", missing: true,
    imported: ["data/safety_repository.dart", "domain/blocked_user.dart"]});
  const withBarrel = publicApiOf({files: [...files, "lib/contexts/safety/safety.dart"],
    read: (file) => sources[file] ?? "", id: "safety", from: "lib/contexts/safety/"});
  assert.equal(withBarrel.missing, false);
});
