import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import ts from "typescript";

const SOURCE = path.resolve(__dirname, "../../../src");

/** Catches around awaited work that refuse without naming what they caught. */
function silentRefusals(file: string): string[] {
  const text = readFileSync(path.join(SOURCE, file), "utf8");
  const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, true);
  const found: string[] = [];
  const visit = (node: ts.Node): void => {
    if (ts.isCatchClause(node) && !node.variableDeclaration) {
      const refuses = /throw new HttpsError\(|\bfail\(/u
        .test(node.block.getText(source));
      const waits = /\bawait\b/u.test(node.parent.tryBlock.getText(source));
      if (refuses && waits) {
        const {line} = source.getLineAndCharacterOfPosition(
          node.getStart(source));
        found.push(`${file}:${line + 1}`);
      }
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return found;
}

test("no refusal hides what went wrong from us", () => {
  const files = (readdirSync(SOURCE, {recursive: true}) as string[])
    .filter((file) => file.endsWith(".ts") &&
      !/\.test\.ts$|generated/u.test(file));
  assert.ok(files.length > 500);
  assert.deepEqual(files.flatMap(silentRefusals), [],
    "Name what was caught and pass it to logHiddenCause before refusing.");
});
