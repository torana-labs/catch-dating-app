import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {configPath, findingKeys, main, noteProblems, shippedFindings, workspaceOf} from "./check_unused_code.mjs";

const report = {issues: [
  {file: "website/src/a.ts", files: [{name: "website/src/a.ts"}], exports: [{name: "A"}], types: [],
    unlisted: [{name: "vite"}], unresolved: [], dependencies: [], devDependencies: [], duplicates: []},
  {file: "functions/package.json", files: [], exports: [], dependencies: [], devDependencies: [{name: "x"}]},
  {file: "tool/x.mjs", files: [], exports: [], duplicates: [[{name: "b"}, {name: "a"}]]},
]};

/** main() with a repository of no notes and no scripts. */
const bare = {noted: () => [], scripts: () => [], files: {read: () => "", exists: () => false}};
const onlyAll = (all, shipped = {issues: []}) => (scope, options) => options?.shipped ? shipped : all;

function quietly(t) {
  for (const method of ["log", "error"]) t.mock.method(console, method, () => {});
}

test("Knip's JSON report becomes stable, sorted finding keys", () => {
  assert.deepEqual(findingKeys(report), ["devDependency functions/package.json x", "duplicate tool/x.mjs a|b",
    "export website/src/a.ts A", "file website/src/a.ts", "unlisted website/src/a.ts vite"]);
  assert.equal(workspaceOf("packages/web-ui/src/x.ts"), "packages/web-ui");
  assert.equal(workspaceOf("package.json"), ".");
  assert.equal(workspaceOf("tool/x.mjs"), ".");
});

test("any unused code fails the workspaces that own it, and no list can allow it", (t) => {
  quietly(t);
  const check = (workspace) => main(["--check", "--workspace", workspace], {...bare, knip: onlyAll(report)});
  assert.equal(check("website"), 1);
  assert.equal(check("admin"), 0);
  assert.throws(() => main(["--update"], {...bare, knip: onlyAll(report)}), /Unknown option '--update'/u);
});

test("a part only its story and test draw is unused: neither counts as shipping it", () => {
  const config = fs.readFileSync(configPath, "utf8");
  for (const workspace of ["admin", "website", "packages/web-ui"]) {
    const section = config.slice(config.indexOf(`"${workspace}": {`));
    const project = section.slice(section.indexOf("\"project\": ["));
    assert.match(project.slice(0, project.indexOf("]")), /"!src\/\*\*\/\*\.\{test,stories[^}]*\}\.\*!"/u, workspace);
  }
});

const shippedReport = {issues: [
  {file: "functions/src/money/old.ts", files: [], exports: [{name: "oldTotal"}, {name: "splitBill"}]},
  {file: "functions/src/money/legacy.ts", files: [{name: "functions/src/money/legacy.ts"}], exports: []},
]};

test("code only a test uses fails", (t) => {
  quietly(t);
  const check = (workspace) => main(["--check", "--workspace", workspace],
    {...bare, knip: onlyAll({issues: []}, shippedReport)});
  assert.equal(check("functions"), 1);
  // A lane answers for its own workspaces only.
  assert.equal(check("website"), 0);
});

test("a script that loads the compiled module keeps what it names, and only that", () => {
  const read = () => "";
  assert.deepEqual(shippedFindings(shippedReport, {read, scripts: [
    "const {splitBill} = require('../lib/money/old.js');"]}),
  ["export functions/src/money/old.ts oldTotal", "file functions/src/money/legacy.ts"]);
  assert.deepEqual(shippedFindings(shippedReport, {read, scripts: [
    "const {splitBill, oldTotal} = require(\"../lib/money/old\"); require(\"../lib/money/legacy\");"]}), []);
});

test("a whole file stays only with a reason at its top", () => {
  const legacy = "file functions/src/money/legacy.ts";
  const found = (text) => shippedFindings(shippedReport, {read: () => text}).includes(legacy);
  assert.equal(found("// @feature plan-limits"), false);
  assert.equal(found("// @internal"), true);
  assert.equal(found("// Older totals."), true);
});

test("a kept note must be true", () => {
  const texts = {
    "d.ts": "/** @public tool/x.mjs loads it. */", "e.ts": "/** @public tool/gone.mjs loads it. */",
    "f.ts": "/** @internal */", "g.ts": "/** @internal Its tests call the deployed path. */", "tool/x.mjs": "import './other.js'",
  };
  const problems = noteProblems(Object.keys(texts).filter((file) => file.endsWith(".ts")), {
    read: (file) => texts[file], exists: (file) => file in texts,
  });
  assert.deepEqual(problems, [
    "d.ts: @public names tool/x.mjs, which no longer loads it",
    "e.ts: @public names tool/gone.mjs, which does not exist",
    "f.ts: @internal must say why its tests need it",
  ]);
});
