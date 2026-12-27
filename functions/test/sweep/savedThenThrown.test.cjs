"use strict";

// Inside a transaction, a throw undoes every write before it. Writing and then
// throwing in the same breath therefore saves nothing, and reads as if it did.

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const ts = require("typescript");

const SRC = path.resolve(__dirname, "../../src");
const WRITES = new Set(["set", "update", "create", "delete"]);

/** Whether a statement is a transaction write: `tx.set(...)`. */
function writesInTransaction(statement) {
  if (!ts.isExpressionStatement(statement) || !ts.isCallExpression(statement.expression)) return false;
  const target = statement.expression.expression;
  return ts.isPropertyAccessExpression(target) && WRITES.has(target.name.text) &&
    /^(?:tx|transaction)$/u.test(target.expression.getText());
}

function savedThenThrown(name, text) {
  const source = ts.createSourceFile(name, text, ts.ScriptTarget.Latest, true);
  const found = [];
  const visit = (node) => {
    if (ts.isBlock(node)) {
      const write = node.statements.findIndex(writesInTransaction);
      const thrown = write < 0 ? null : node.statements.slice(write).find(ts.isThrowStatement);
      if (thrown) found.push(`${name}:${source.getLineAndCharacterOfPosition(thrown.getStart()).line + 1}`);
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return found;
}

test("the check sees a write that a throw undoes", () => {
  assert.deepEqual(savedThenThrown("a.ts", "async (tx) => { if (late) { tx.set(ref, {}); throw new Error('x'); } }"), ["a.ts:1"]);
  assert.deepEqual(savedThenThrown("a.ts", "async (tx) => { if (late) { throw new Error('x'); } tx.set(ref, {}); }"), []);
});

test("no transaction writes and then throws the write away", () => {
  const files = fs.globSync("**/*.ts", {cwd: SRC}).filter((file) => !/\.test\.ts$|^platform\/generated\//u.test(file));
  assert.ok(files.length > 500);
  assert.deepEqual(files.flatMap((file) => savedThenThrown(file, fs.readFileSync(path.join(SRC, file), "utf8"))), []);
});
