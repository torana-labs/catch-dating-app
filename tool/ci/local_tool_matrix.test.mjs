import assert from "node:assert/strict";
import test from "node:test";
import {loadToolsManifest} from "../lib/tools_manifest.mjs";
import {failedTools, planLocalMatrix} from "./local_tool_matrix.mjs";
import {fullMatrixTools, readTimings} from "./tool_buckets.mjs";

test("every tool of GitHub's full matrix runs exactly once, and Flutter ones run alone", () => {
  const tools = fullMatrixTools(loadToolsManifest());
  const {together, alone} = planLocalMatrix({tools, timings: readTimings()});
  assert.equal(together.length, 3);
  assert.deepEqual([...together.flat(), ...alone].sort(), tools.map(({id}) => id).sort());
  const flutter = new Set(tools.filter(({ciRequirements}) => ciRequirements?.setup?.includes("flutter")).map(({id}) => id));
  assert.ok(alone.length > 0 && alone.every((id) => flutter.has(id)));
  assert.ok(together.flat().every((id) => !flutter.has(id)));
});

test("a group's output names each failed check once", () => {
  assert.deepEqual(failedTools("==> a: x\nFAILED: a (exit 1)\nnoise FAILED: no\nFAILED: b (exit 2)\nFAILED: a (exit 1)\n"), ["a", "b"]);
});
