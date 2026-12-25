import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {compare, findingKeys, main, noteProblems, shippedFindings, shrinkBaseline, workspaceOf} from "./check_unused_code.mjs";

const report = {issues: [
  {file: "website/src/a.ts", files: [{name: "website/src/a.ts"}], exports: [{name: "A"}], types: [],
    unlisted: [{name: "vite"}], unresolved: [], dependencies: [], devDependencies: [], duplicates: []},
  {file: "functions/package.json", files: [], exports: [], dependencies: [], devDependencies: [{name: "x"}]},
  {file: "tool/x.mjs", files: [], exports: [], duplicates: [[{name: "b"}, {name: "a"}]]},
]};

function withBaseline(t, findings) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "unused-code-"));
  t.after(() => fs.rmSync(dir, {recursive: true, force: true}));
  const baselinePath = path.join(dir, "baseline.json");
  fs.writeFileSync(baselinePath, JSON.stringify({owner: "repository_tooling", version: 1, findings}));
  return baselinePath;
}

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

test("a lane compares only the workspaces it checks", () => {
  const baseline = ["export website/src/a.ts A", "file website/src/old.ts", "file tool/y.mjs"];
  assert.deepEqual(compare({found: findingKeys(report), baseline, scope: ["website"]}), {
    added: ["file website/src/a.ts", "unlisted website/src/a.ts vite"],
    fixed: ["file website/src/old.ts"],
  });
  assert.deepEqual(compare({found: [], baseline, scope: ["."]}), {added: [], fixed: ["file tool/y.mjs"]});
});

test("known-bad new unused export fails the check", (t) => {
  quietly(t);
  const baselinePath = withBaseline(t, ["unlisted website/src/a.ts vite", "file website/src/a.ts"]);
  const code = main(["--check", "--workspace", "website"], {...bare, baselinePath, knip: onlyAll(report)});
  assert.equal(code, 1);
});

test("a fixed finding still in the baseline fails until --update removes it", (t) => {
  quietly(t);
  const baselinePath = withBaseline(t, ["file website/src/old.ts", "file tool/y.mjs"]);
  const empty = () => ({issues: []});
  assert.equal(main(["--check", "--workspace", "website"], {...bare, baselinePath, knip: empty}), 1);
  assert.equal(main(["--update", "--workspace", "website"], {...bare, baselinePath, knip: empty}), 0);
  assert.deepEqual(JSON.parse(fs.readFileSync(baselinePath, "utf8")),
    {owner: "repository_tooling", version: 1, findings: ["file tool/y.mjs"]});
  assert.equal(main(["--check", "--workspace", "website"], {...bare, baselinePath, knip: empty}), 0);
});

test("--update refuses to add findings to the baseline", () => {
  assert.throws(() => shrinkBaseline({baseline: [], added: ["file website/src/a.ts"], fixed: []}),
    /baseline only shrinks/);
});

const shippedReport = {issues: [
  {file: "functions/src/money/old.ts", files: [], exports: [{name: "oldTotal"}, {name: "splitBill"}]},
  {file: "functions/src/money/legacy.ts", files: [{name: "functions/src/money/legacy.ts"}], exports: []},
]};

test("code only a test uses fails, even with an empty baseline", (t) => {
  quietly(t);
  const baselinePath = withBaseline(t, []);
  const check = (workspace) => main(["--check", "--workspace", workspace],
    {...bare, baselinePath, knip: onlyAll({issues: []}, shippedReport)});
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
    "a.ts": "/** @feature plan-limits */", "b.ts": "/** @feature gone */", "c.ts": "/** @feature live */",
    "d.ts": "/** @public tool/x.mjs loads it. */", "e.ts": "/** @public tool/gone.mjs loads it. */",
    "f.ts": "/** @internal */", "g.ts": "/** @internal Its tests call the deployed path. */", "tool/x.mjs": "import './other.js'",
  };
  const problems = noteProblems(Object.keys(texts).filter((file) => file.endsWith(".ts")), {
    read: (file) => texts[file], exists: (file) => file in texts,
    features: new Map([["plan-limits", "parked"], ["live", "on"]]),
  });
  assert.deepEqual(problems, [
    "d.ts: @public names tool/x.mjs, which no longer loads it",
    "e.ts: @public names tool/gone.mjs, which does not exist",
    "f.ts: @internal must say why its tests need it",
    "b.ts: @feature gone is not in tool/firebase/feature_states.json",
    "c.ts: \"live\" is on, so remove @feature and use the code or delete it",
  ]);
});
