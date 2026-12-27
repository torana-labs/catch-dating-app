import assert from "node:assert/strict";
import test from "node:test";
import {isMaintained, missingPaths} from "./check_doc_paths.mjs";

const files = new Set(["functions/src/domain/sales/errors.ts", "website/src/platform/fetcher.mjs", "packages/kernel/lib/clock.dart", "widgetbook/lib/main.dart"]);
const missing = (file, text) => missingPaths(file, text, (it) => files.has(it)).map(({line, named}) => `${line} ${named}`);

test("a path nobody can find is reported with its line", () => {
  assert.deepEqual(missing("docs/a.md", "One.\n\nSee `lib/old/clock.dart` and `packages/kernel/lib/clock.dart`.\n"), ["3 lib/old/clock.dart"]);
});

test("a path may be written from the document's own folder or a server's source folder", () => {
  assert.deepEqual(missing("widgetbook/README.md", "`lib/main.dart`"), []);
  assert.deepEqual(missing("functions/src/domain/programmes/README.md", "`domain/sales/errors.ts`"), []);
  assert.deepEqual(missing("docs/a.md", "`domain/sales/errors.ts`"), []);
  assert.deepEqual(missing("website/src/tools/README.md", "`platform/fetcher.mjs`"), []);
  assert.deepEqual(missing("docs/a.md", "`platform/fetcher.mjs`"), ["1 platform/fetcher.mjs"]);
  assert.deepEqual(missing("docs/a.md", "`domain/sales/gone.ts`"), ["1 domain/sales/gone.ts"]);
});

test("a retired file may be named where the same item says so, and only there", () => {
  assert.deepEqual(missing("docs/a.md", "The old\n`tool/x.mjs` was retired."), []);
  assert.deepEqual(missing("docs/a.md", "- `tool/x.mjs` is retired.\n- Run `tool/y.mjs`."), ["2 tool/y.mjs"]);
  assert.deepEqual(missing("docs/a.md", "It was retired.\n\nRun `tool/y.mjs`."), ["3 tool/y.mjs"]);
  assert.deepEqual(missing("docs/a.md", "Delete old rows with `tool/y.mjs`."), ["1 tool/y.mjs"]);
});

test("folders, globs and commands are not file names", () => {
  assert.deepEqual(missing("docs/a.md", "`functions/src/*/x.ts`, `lib/old/`, `node tool/y.mjs`"), []);
});

test("dated records keep the paths of their day", () => {
  assert.ok(isMaintained("docs/app_architecture.md"));
  for (const file of ["docs/plans/a.md", "docs/audits/a.md", "docs/profile_tracker.md", "lib/a.dart"]) assert.ok(!isMaintained(file));
});
