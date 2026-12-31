import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {catchCalls, countWays, defaultWaysPath, expandFolders, readFolders, table} from "./lib/old_ways.mjs";

const config = JSON.parse(fs.readFileSync(defaultWaysPath, "utf8"));
const count = (source, id) => countWays(catchCalls(source), config.ways)[id].old;

test("a call is read with its own options, not those of what it holds", () => {
  const calls = catchCalls(`
    Widget body() => CatchStack(
      gap: CatchStackGap.g8,
      children: [CatchButton(label: wide ? a : b, size: CatchButtonSize.sm)],
    );
  `);
  assert.deepEqual(calls.map(c => [c.name, c.options]), [["CatchStack", ["gap", "children"]], ["CatchButton", ["label", "size"]]]);
  assert.equal(calls[1].line, 4);
});

test("comments, strings, classes and lookups are not calls", () => {
  assert.deepEqual(catchCalls(`
    // CatchIndexRow(title: 'x')
    /// [CatchIndexRow(end: none)]
    const note = 'CatchIndexRow(title: 1)';
    final t = CatchTokens.of(context);
  `), []);
});

test("typed and named constructors count", () => {
  assert.equal(count("final a = CatchField<String>.read(title: 'x', copy: c);", "fieldRows"), 1);
  assert.equal(count("final a = CatchField.read(title: 'x', copy: c);", "copy"), 1);
  assert.equal(count("final a = CatchField.input(copy: c, contract: d);", "fieldRows"), 0, "an input is not a row");
  assert.equal(count("final a = CatchField.input(copy: c, contract: d);", "contract"), 1);
});

test("a way with an option counts only the calls that pass it", () => {
  assert.equal(count("final a = CatchButton(label: 'x');", "buttonSize"), 0);
  assert.equal(count("final a = CatchButton.command(label: 'x', size: s);", "buttonSize"), 1);
  assert.equal(count("final a = CatchButtonRow(size: s);", "buttonSize"), 0, "a longer name is another piece");
});

const root = fs.mkdtempSync(path.join(os.tmpdir(), "old-ways-"));
test.after(() => fs.rmSync(root, {recursive: true, force: true}));
const write = (file, text) => {
  fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
  fs.writeFileSync(path.join(root, file), text);
};

test("folders are counted apart, and a new piece shows beside the old", () => {
  write("app/lib/people/list.dart", "final a = [CatchIndexRow(title: 'a'), CatchPersonRow(name: 'b')];");
  write("app/lib/people/deep/more.dart", "final a = CatchIndexRow(title: 'a');");
  write("app/lib/people/list.g.dart", "final a = CatchIndexRow(title: 'a');");
  write("app/lib/today/today.dart", "final a = 1;");
  write("app/lib/main.dart", "final a = CatchIndexRow(title: 'a');");
  const ways = [{id: "rows", what: "Rows", old: ["CatchIndexRow"], new: ["CatchPersonRow"]}];
  const rows = readFolders({folders: ["app/lib/*"], ways}, {root});
  assert.deepEqual(rows.map(r => [r.folder, r.files, r.counts.rows]), [
    ["app/lib/people", 2, {old: 2, new: 1}],
    ["app/lib/today", 1, {old: 0, new: 0}],
    ["app/lib", 1, {old: 1, new: 0}],
  ]);
  assert.match(table(rows, ways), /app\/lib\/people +2 \(1 new\) +2\n/u);
  assert.match(table(rows, ways), /Total +3 \(1 new\) +3$/u);
  const one = readFolders({folders: ["app/lib/*"], ways}, {root, only: "app/lib/people/"});
  assert.deepEqual(one.map(r => r.folder), ["app/lib/people"]);
  assert.deepEqual(one[0].perFile.map(f => f.file), ["app/lib/people/deep/more.dart", "app/lib/people/list.dart"]);
});

test("the kept list names folders that exist and ways that are whole", () => {
  assert.ok(expandFolders(config.folders).length > config.folders.length);
  for (const folder of config.folders) assert.ok(expandFolders([folder]).length, folder);
  assert.equal(new Set(config.ways.map(w => w.id)).size, config.ways.length);
  for (const way of config.ways) assert.ok(way.what && way.old.length && Array.isArray(way.new), way.id);
});
