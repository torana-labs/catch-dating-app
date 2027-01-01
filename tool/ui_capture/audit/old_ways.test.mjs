import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {catchCalls, checkLimits, countWays, defaultWaysPath, expandFolders, readFolders, table} from "./lib/old_ways.mjs";

const config = JSON.parse(fs.readFileSync(defaultWaysPath, "utf8"));
const count = (source, id) => countWays(source, config.ways)[id].old;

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

test("a failure said in a message that leaves counts, a success does not", () => {
  assert.equal(count("showCatchNoticeError(context, error);", "leavingErrors"), 1);
  assert.equal(count("listenToCatchMutationErrors(context, ref, mutations: [save]);", "leavingErrors"), 1);
  assert.equal(count("showCatchNotice(context, failed, tone: CatchNoticeTone.danger);", "leavingErrors"), 1);
  assert.equal(count("showCatchNotice(context, copied, tone: CatchNoticeTone.success); f(CatchNoticeTone.danger);", "leavingErrors"), 0);
});

test("a control switched off by hand while something saves counts, one that waits for an answer does not", () => {
  assert.equal(count("CatchButton(onPressed: state.busy ? null : save);", "handBusy"), 1);
  assert.equal(count("row(onTap: saving || locked ? null : () => open(x));", "handBusy"), 1);
  assert.equal(count("CatchField.input(enabled: !state.isPending);", "handBusy"), 1);
  assert.equal(count("CatchButton(onPressed: name.isEmpty ? null : save);", "handBusy"), 0);
  assert.equal(count("CatchButton(onPressed: save, status: busy ? a : b);", "handBusy"), 0);
});

test("a date in an order of its own counts, one the shared helper writes does not", () => {
  assert.equal(count("final day = DateFormat.yMMMd(locale).format(at);", "handDate"), 1);
  assert.equal(count("final day = DateFormat(pattern, locale).format(at);", "handDate"), 1);
  assert.equal(count("static final DateFormat _day = DateFormat('d MMM');", "handDate"), 0);
  assert.equal(count("final month = DateFormat.yMMMM(locale).format(at); AppTimeFormatters.monthDay(at);", "handDate"), 0);
});

test("a way with a limit fails above it and asks to lower it below", () => {
  const way = {id: "x", what: "Old", instead: "Use new", most: 2};
  const at = old => checkLimits([{counts: {x: {old, new: 0}}}], [way, {id: "free", what: "No limit"}]);
  assert.deepEqual([at(1).ok, at(2).ok, at(3).ok], [true, true, false]);
  assert.match(at(3).lines[0], /3, and the limit is 2.*Use new/u);
  assert.match(at(1).lines[0], /Lower `most`.*to 1/u);
});

test("a state handed straight to CatchData is at home, one a screen places is not", () => {
  const states = body => count(body, "states");
  assert.equal(states("x => CatchData.empty(CatchEmptyState(icon: a, title: b));"), 0);
  assert.equal(states("x => CatchData.failed(const CatchLocalizedErrorState(error, onRetry: r));"), 0);
  assert.equal(states("x => CatchPageBody(child: CatchEmptyState(title: b));"), 1);
  assert.equal(states("x => CatchData.ready(CatchErrorState(title: b));"), 1);
  assert.equal(states("x => CatchData.failed(build(CatchErrorState(title: b)));"), 1, "another call is in between");
  assert.equal(states("x => [CatchData.empty(nothing), CatchEmptyState(title: b)];"), 1);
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

test("a folder inside a listed one is read by itself", () => {
  const ways = [{id: "rows", what: "Rows", old: ["CatchIndexRow"], new: []}];
  const one = readFolders({folders: ["app/lib/*"], ways}, {root, only: "app/lib/people/deep"});
  assert.deepEqual(one.map(r => r.perFile.map(f => f.file)), [["app/lib/people/deep/more.dart"]]);
});

test("a way with folders of its own counts there and nowhere else", () => {
  write("app/test/shots/page.dart", "final a = CatchTopBar(back: CatchTopBarBack());");
  write("app/test/clean/page.dart", "final a = CatchIndexRow(title: 'a');");
  write("app/lib/bar/bar.dart", "final a = CatchTopBar(title: 'a');");
  const ways = [
    {id: "rows", what: "Rows", old: ["CatchIndexRow"], new: []},
    {id: "drawn", what: "Drawn", old: ["CatchTopBar*"], new: [], folders: ["app/test/*"], most: 0, instead: "Open the page"},
  ];
  const rows = readFolders({folders: ["app/lib/bar"], ways}, {root});
  assert.deepEqual(rows.map(r => [r.folder, r.counts]), [
    ["app/lib/bar", {rows: {old: 0, new: 0}, drawn: {old: 0, new: 0}}],
    ["app/test/shots", {rows: {old: 0, new: 0}, drawn: {old: 1, new: 0}}],
  ]);
  assert.match(checkLimits(rows, ways).lines[0], /1, and the limit is 0.*Open the page/u);
});

test("the kept list names folders that exist and ways that are whole", () => {
  assert.ok(expandFolders(config.folders).length > config.folders.length);
  for (const folder of [...config.folders, ...config.ways.flatMap(w => w.folders ?? [])]) assert.ok(expandFolders([folder]).length, folder);
  assert.equal(new Set(config.ways.map(w => w.id)).size, config.ways.length);
  for (const way of config.ways) assert.ok(way.what && (way.old.length || way.text?.length) && Array.isArray(way.new), way.id);
});

test("a way can ask what a call passes: a label's look, or one answer instead of several", () => {
  assert.equal(count("final a = CatchText('Pace', variant: CatchTextVariant.labelAction);", "handLabel"), 1);
  assert.equal(count("final a = CatchText('Pace', variant: CatchTextVariant.bodySmall);", "handLabel"), 0);
  assert.equal(count("final a = CatchChip.choice(label: 'x', mode: CatchChipMode.single);", "pickOneChip"), 1);
  assert.equal(count("final a = CatchChip.choice(label: 'x', mode: CatchChipMode.multiple);", "pickOneChip"), 0);
  assert.equal(count("final a = CatchChoiceInput<int>.form(mode: CatchChipMode.single);", "pickOneChip"), 1);
  assert.equal(count("final a = CatchField<int>.choices(values: v);", "pickOneChip"), 1, "one is what it picks unless told");
  assert.equal(count("final a = CatchField<int>.choices(values: v, mode: CatchChipMode.multiple);", "pickOneChip"), 0);
});

test("a stack set to the page's section gap sets no gap of its own", () => {
  assert.equal(count("final a = CatchStack(gap: CatchStackGap.section, children: [x]);", "gap"), 0);
  assert.equal(count("final a = CatchStack(key: ValueKey('a'), children: [x], gap: CatchStackGap.section);", "gap"), 0);
  assert.equal(count("final a = CatchStack(gap: CatchStackGap.g8, children: [x]);", "gap"), 1);
  assert.equal(count("final a = CatchStack(gap: CatchStackGap.g8, children: [CatchStack(gap: CatchStackGap.section, children: [])]);", "gap"), 1);
});
