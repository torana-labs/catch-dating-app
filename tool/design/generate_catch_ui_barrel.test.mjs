import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  barrelExports,
  barrelPath,
  barrelProblem,
  barrelStub,
  exportsPath,
  formatExport,
  isPart,
  libraryMarker,
  packageLib,
  packageSource,
  renderExports,
  runBarrel,
} from "./generate_catch_ui_barrel.mjs";
import {repoRoot} from "../lib/repo_paths.mjs";

function tree(files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-ui-barrel-"));
  for (const [relative, text] of Object.entries(files)) {
    const file = path.join(root, packageLib, relative);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, text);
  }
  return root;
}

test("the tracked barrel is the stub, and every library's marker parses", () => {
  // The export list is not committed, so this test reads only tracked files.
  assert.equal(fs.readFileSync(path.join(repoRoot, barrelPath), "utf8"), barrelStub);
  assert.ok(barrelExports().length > 100);
});

test("the stub names the command that writes the file it exports", () => {
  assert.match(barrelStub, /^\/\/\/ {3}node tool\/design\/generate_catch_ui_barrel\.mjs$/mu);
  assert.match(barrelStub, /^export 'src\/generated\/catch_ui_exports\.dart';$/mu);
  assert.equal(`${packageLib}/src/generated/catch_ui_exports.dart`, exportsPath);
});

test("a marker in the leading comment block decides the export", () => {
  assert.deepEqual(libraryMarker("import 'a.dart';\n"), {});
  assert.deepEqual(libraryMarker("// catch_ui: internal\nimport 'a.dart';\n"), {internal: true});
  assert.deepEqual(
    libraryMarker("// Generated. Do not edit.\n// catch_ui: export show A,B ,  C\n\nimport 'a.dart';\n"),
    {clause: "show A, B, C"});
  assert.deepEqual(libraryMarker("// catch_ui: export hide _a, b\n"), {clause: "hide _a, b"});
});

test("a marker after the first directive is not a marker", () => {
  assert.deepEqual(libraryMarker("import 'a.dart';\n// catch_ui: internal\n"), {});
  assert.deepEqual(libraryMarker("/// Doc.\nclass A {}\n// catch_ui: internal\n"), {});
});

test("an unknown or doubled marker names the file instead of dropping the library", () => {
  assert.throws(() => libraryMarker("// catch_ui: private\n", "x.dart"), /x\.dart: unknown catch_ui marker "private"/u);
  assert.throws(() => libraryMarker("// catch_ui: export show\n", "x.dart"), /unknown catch_ui marker/u);
  assert.throws(() => libraryMarker("// catch_ui: internal\n// catch_ui: internal\n", "x.dart"),
    /x\.dart: one catch_ui marker per library/u);
});

test("part files are found by their part-of directive", () => {
  assert.equal(isPart("part of 'catch_a.dart';\n"), true);
  assert.equal(isPart("// Comment.\npart of 'catch_a.dart';\n"), true);
  assert.equal(isPart("part 'catch_a_part.dart';\n"), false);
});

test("an export is laid out as dart format lays it out", () => {
  assert.equal(formatExport({uri: "src/a.dart", clause: null}), "export 'src/a.dart';");
  assert.equal(formatExport({uri: "src/a.dart", clause: "show A"}), "export 'src/a.dart' show A;");
  assert.equal(
    formatExport({uri: "src/foundations/catch_root.dart", clause: "show CatchRoot, CatchRootScope, CatchRootScopeData"}),
    "export 'src/foundations/catch_root.dart'\n    show CatchRoot, CatchRootScope, CatchRootScopeData;");
  const names = Array.from({length: 6}, (_, index) => `CatchExampleSymbolNumber${index}`);
  assert.equal(
    formatExport({uri: "src/a.dart", clause: `show ${names.join(", ")}`}),
    ["export 'src/a.dart'", "    show", ...names.map((name, index) => `        ${name}${index === 5 ? ";" : ","}`)].join("\n"));
});

test("every library is exported, sorted, except parts, generated code and internal libraries", () => {
  const root = tree({
    "src/primitives/catch_b.dart": "class CatchB {}\n",
    "src/components/catch_a.dart": "part 'catch_a_part.dart';\nclass CatchA {}\n",
    "src/components/catch_a_part.dart": "part of 'catch_a.dart';\n",
    "src/components/catch_c.dart": "// catch_ui: internal\nclass CatchC {}\n",
    "src/components/catch_d.dart": "// catch_ui: export show CatchD\nclass CatchD {}\nclass Other {}\n",
    "src/foundations/catch_icons.g.dart": "class CatchIcons {}\n",
    "src/generated/catch_ui_exports.dart": "export '../a.dart';\n",
    "src/notes.md": "not Dart\n",
  });
  assert.deepEqual(barrelExports({root}), [
    {uri: "../components/catch_a.dart", clause: null},
    {uri: "../components/catch_d.dart", clause: "show CatchD"},
    {uri: "../primitives/catch_b.dart", clause: null},
  ]);
  assert.equal(renderExports(barrelExports({root})), [
    "// Written by node tool/design/generate_catch_ui_barrel.mjs from the libraries",
    "// under packages/catch_ui/lib/src. Not committed; do not edit.",
    "",
    "export '../components/catch_a.dart';",
    "export '../components/catch_d.dart' show CatchD;",
    "export '../primitives/catch_b.dart';",
    "",
  ].join("\n"));
  // Readers get the list rendered fresh, whatever is on disk.
  assert.equal(packageSource(root, exportsPath), renderExports(barrelExports({root})));
  assert.equal(packageSource(root, `${packageLib}/src/primitives/catch_b.dart`), "class CatchB {}\n");
  assert.equal(packageSource(root, `${packageLib}/src/missing.dart`), null);
});

test("--check reports a missing or stale export list, and a write makes it current", () => {
  const root = tree({"src/catch_a.dart": "class CatchA {}\n", "catch_ui.dart": barrelStub});
  const missing = runBarrel({root, check: true});
  assert.equal(missing.ok, false);
  assert.match(missing.message, /catch_ui_exports\.dart is missing; run node tool\/design\/generate_catch_ui_barrel\.mjs/u);
  assert.doesNotMatch(missing.message, /is not the stub/u);
  assert.equal(runBarrel({root}).message, `Wrote ${exportsPath}.`);
  assert.equal(runBarrel({root, check: true}).ok, true);
  fs.writeFileSync(path.join(root, packageLib, "src/catch_b.dart"), "class CatchB {}\n");
  const stale = runBarrel({root, check: true});
  assert.equal(stale.ok, false);
  assert.match(stale.message, /is stale/u);
  assert.match(stale.message, /^ {2}\+ export '\.\.\/catch_b\.dart';$/mu);
  assert.match(stale.message, /starts with `\/\/ catch_ui: internal`/u);
  assert.equal(runBarrel({root}).ok, true);
  assert.match(fs.readFileSync(path.join(root, exportsPath), "utf8"), /export '\.\.\/catch_b\.dart';/u);
});

test("an export added to the stub by hand fails both modes, and no run rewrites the stub", () => {
  const edited = `${barrelStub}export 'src/catch_a.dart';\n`;
  const root = tree({"src/catch_a.dart": "class CatchA {}\n", "catch_ui.dart": edited});
  const written = runBarrel({root});
  assert.equal(written.ok, false);
  assert.match(written.message, /^Wrote .*catch_ui_exports\.dart\.$/mu);
  assert.equal(fs.readFileSync(path.join(root, barrelPath), "utf8"), edited);
  const checked = runBarrel({root, check: true});
  assert.equal(checked.ok, false);
  assert.match(checked.message, /catch_ui\.dart is not the stub/u);
  assert.match(checked.message, /^ {2}- export 'src\/catch_a\.dart';$/mu);
  assert.match(checked.message, /git checkout origin\/main -- packages\/catch_ui\/lib\/catch_ui\.dart/u);
  assert.doesNotMatch(checked.message, /catch_ui_exports\.dart is/u);
});

test("entry points get one message naming the command, and nothing without catch_ui", () => {
  assert.equal(barrelProblem({root: tree({"src/catch_a.dart": "class CatchA {}\n"})}), null);
  const root = tree({"src/catch_a.dart": "class CatchA {}\n", "catch_ui.dart": barrelStub});
  const missing = barrelProblem({root});
  assert.match(missing, /catch_ui_exports\.dart is missing; run node tool\/design\/generate_catch_ui_barrel\.mjs\./u);
  assert.doesNotMatch(missing, /catch_ui: internal/u);
  runBarrel({root});
  assert.equal(barrelProblem({root}), null);
});
