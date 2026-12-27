import assert from "node:assert/strict";
import test from "node:test";
import {compiledPaths, withoutSource} from "./check_compiled_paths.mjs";

const modules = (file, text) => compiledPaths(file, text).map(({module}) => module);
const files = new Set(["functions/src/domain/events/plans.ts", "functions/src/entries/index.ts"]);
const missing = (module, generated = []) =>
  withoutSource([{file: "a.cjs", line: 1, module}], files, (it) => generated.includes(it)).length === 1;

test("a path is read from the repository root and from the file's own folder", () => {
  assert.deepEqual(modules("tool/data/a.mjs", `import("functions/lib/domain/events/plans.js")`), ["domain/events/plans"]);
  assert.deepEqual(modules("functions/scripts/a.cjs", `require("../lib/domain/events/plans")`), ["domain/events/plans"]);
});

test("the story tests' short names are read too", () => {
  assert.deepEqual(modules("functions/test/sweep/a.cjs", `lib("events/plans.js"); path.join(LIB, "entries/a.js")`), ["events/plans", "entries/a"]);
  assert.deepEqual(modules("functions/test/sweep/a.cjs", "lib(`events/stores/${file}.js`)"), ["events/stores"]);
  assert.deepEqual(modules("functions/test/sweep/a.cjs", "require(`${libRoot}/platform/rateLimit.js`)"), ["platform/rateLimit"]);
  assert.deepEqual(modules("tool/data/a.mjs", `lib("events/plans.js")`), []);
});

test("another package's lib folder is not the server", () => {
  assert.deepEqual(modules("tool/data/a.mjs", `import "../lib/cli_args.mjs"; "packages/kernel/lib/clock.dart"`), []);
});

test("a path with no source is reported; a file, an index, a folder and generated code are not", () => {
  assert.ok(missing("events/plans"));
  assert.ok(!missing("domain/events/plans"));
  assert.ok(!missing("entries"));
  assert.ok(!missing("domain/events"));
  assert.ok(!missing("platform/generated/brand", ["functions/src/platform/generated/brand.ts"]));
});
