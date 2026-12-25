import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {rawCallableProblem} from "./check_callable_policy.mjs";

const problem = (...lines) => rawCallableProblem("functions/src/x/a.ts", lines.join("\n"));

test("onCall is refused however it is reached", () => {
  for (const line of [
    "export const listThings = onCall(options, (request) => run(request));",
    "const read = (action: string) => onCall(options, run(action));",
    "import {onCall} from \"firebase-functions/v2/https\";",
    "import {onCall as build} from \"firebase-functions/v2/https\";",
    "export const getThing = https.onCall(run);",
  ]) {
    assert.match(problem("", line), /^functions\/src\/x\/a\.ts:2 uses onCall; build the callable with callable\(\)/u, line);
  }
});

test("callable() and its siblings pass, and comments don't count", () => {
  assert.equal(problem(
    "// Was a raw onCall until #2532.",
    "/** Wraps onCall. */",
    "export const getThing = callable({name: \"getThing\", policy: signedIn, input, handler: run});",
    "export const listThings = callableWithLimits(limits, read(\"listThings\"));"), null);
});

test("every callable in the repository passes", () => {
  const script = fileURLToPath(new URL("./check_callable_policy.mjs", import.meta.url));
  const out = execFileSync(process.execPath, [script], {encoding: "utf8"});
  assert.match(out, /every callable names who may call it, except \d+ waiting/u);
});
