import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {CHECKS, failureText, runChecks} from "./full_run_checks.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

test("every check names a script that exists and says what to do", () => {
  assert.equal(new Set(CHECKS.map(check => check.id)).size, CHECKS.length);
  for (const check of CHECKS) {
    const script = check.command.match(/\btool\/\S+/u)?.[0];
    if (script) assert.ok(fs.existsSync(path.join(repoRoot, script)), script);
    assert.ok(check.what && check.fix.endsWith("."), check.id);
  }
});

test("one failing check does not stop the others, and no more than asked run at once", async () => {
  let running = 0;
  let most = 0;
  const ran = [];
  const checks = ["a", "b", "c", "d"].map(id => ({id, what: id}));
  const failed = await runChecks(checks, {atOnce: 2, log: () => {}, exec: async check => {
    most = Math.max(most, ++running);
    await new Promise(resolve => setImmediate(resolve));
    running -= 1;
    ran.push(check.id);
    return {status: check.id === "a" ? 1 : 0, output: "why"};
  }});
  assert.deepEqual([ran.sort(), most, failed.map(f => f.check.id)], [["a", "b", "c", "d"], 2, ["a"]]);

  const order = [];
  await runChecks([{id: "heavy", alone: true}, ...checks], {atOnce: 2, log: () => {}, exec: async ({id}) => {
    assert.ok(id !== "heavy" || running === 0, "nothing runs beside a heavy one");
    running += 1;
    await new Promise(resolve => setImmediate(resolve));
    running -= 1;
    order.push(id);
    return {status: 0, output: ""};
  }});
  assert.equal(order.at(-1), "heavy");
});

test("a failure shows its last lines and then what to do", () => {
  const output = Array.from({length: 60}, (_, i) => `line ${i}`).join("\n");
  const text = failureText({check: {id: "a", what: "All is well", command: "check", folder: "web", fix: "Mend it."}, output});
  assert.match(text, /cd web && check/u);
  assert.match(text, /last 40 of 60/u);
  assert.match(text, /line 59\nWhat to do: Mend it\.$/u);
  assert.doesNotMatch(text, /line 19\n/u);
});
