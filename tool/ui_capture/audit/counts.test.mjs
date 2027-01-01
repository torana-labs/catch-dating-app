import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {COUNT_IDS, compareCounts, countReport, defaultCountsPath, loweredCounts, readCounts, whyNotCounted} from "./lib/counts.mjs";
import {APPS} from "./lib/coverage.mjs";
import {holdCounts, parseCli} from "./run.mjs";

const fit = (more = {}) => ({cut: [], broken: [], errors: [], ...more});
const variant = (label, checks, f = fit()) => ({label, findings: checks.map(check => ({check})), fit: f});

/** A full run with `gaps` gap findings on one screen and one outline on another. */
function report(gaps, {options = {}, failures = []} = {}) {
  return {
    options: {ids: null, textScale: 1, fullPage: true, phones: [[390, 812]], platform: "iOS", ...options},
    screens: [
      {id: "one", variants: [variant("390", Array(gaps).fill("gap")), variant("320", ["gap", "gap", "gap"])]},
      {id: "two", variants: [variant("wide", ["outline"], fit({cut: [{}], errors: [{kind: "overflow"}, {kind: "error"}]}))]},
    ],
    failures,
  };
}

const dir = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-counts-"));
test.after(() => fs.rmSync(dir, {recursive: true, force: true}));

/** Runs the command's own step against a counts file; the exit code and text. */
function hold(kept, run, mode = "check") {
  const file = path.join(dir, "counts.json");
  if (kept) fs.writeFileSync(file, JSON.stringify({consumer: {gap: 9}, host: kept}));
  let said = "";
  const code = holdCounts(run, {app: "host", mode, file, os: "linux", log: text => (said += `${text}\n`)});
  return {code, said, file: readCounts(file)};
}
const countsOf = run => countReport(run).counts;

test("what large text breaks, and captures with one picture, have numbers of their own", () => {
  const cut = (id, more) => ({id, variants: [{...variant("390", [], fit({cut: [{}, {}]})), ...more}]});
  const counts = countsOf({
    screens: [cut("page", {}), cut("page_text_scale_2", {largeText: true})],
    failures: [],
    samePictures: [{variant: "390", ids: ["page", "page_error"]}, {variant: "320", ids: ["page", "page_error"]}],
  });
  assert.deepEqual([counts.cut, counts.cutLargeText, counts.samePicture], [2, 2, 1]);
});

test("findings are counted at 390 and at a wide screen's own size", () => {
  const {counts, screens} = countReport(report(2, {failures: [{id: "three", variant: "390"}, {id: "three", variant: "320"}, {id: "four", variant: null}]}));
  assert.equal(counts.gap, 2, "320 wide is not counted");
  assert.deepEqual([counts.outline, counts.cut, counts.overflow, counts.failures], [1, 1, 1, 2]);
  assert.deepEqual(screens.gap, {one: 2});
});

test("a run with the same counts passes", () => {
  const {code, said} = hold(countsOf(report(2)), report(2));
  assert.equal(code, 0);
  assert.match(said, /Every count is what it was/u);
});

test("a count that goes up fails, and names the screens", () => {
  const {code, said, file} = hold(countsOf(report(2)), report(3));
  assert.equal(code, 1);
  assert.match(said, /gap: 2 -> 3\. This went up\. Screens with it now: one \(3\)/u);
  assert.equal(file.host.gap, 2);
});

test("a count that goes down passes with a line, and lower keeps it", () => {
  const down = hold(countsOf(report(2)), report(1));
  assert.equal(down.code, 0);
  assert.match(down.said, /gap: 2 -> 1\. This went down/u);
  assert.equal(down.file.host.gap, 2, "check writes nothing");

  const kept = hold(countsOf(report(2)), report(1), "lower");
  assert.equal(kept.code, 0);
  assert.equal(kept.file.host.gap, 1);
  assert.deepEqual(kept.file.consumer, {gap: 9}, "the other app's counts stay");
  assert.equal(hold(null, report(2)).code, 1, "and the old number is now a rise");
});

test("lower never writes a higher number", () => {
  const before = {...countsOf(report(2)), outline: 5};
  const {code, file} = hold(before, report(3), "lower");
  assert.equal(code, 1);
  assert.equal(file.host.gap, 2, "gap went up and keeps its number");
  assert.equal(file.host.outline, 1, "outline went down");
  assert.equal(loweredCounts({gap: 2}, countReport(report(3))).gap, 2);
});

test("a check without a number, and a number without a check, fail until written", () => {
  const {gap, ...kept} = countsOf(report(2));
  assert.equal(gap, 2);
  const missing = hold(kept, report(2));
  assert.equal(missing.code, 1);
  assert.match(missing.said, /gap: 2\. This check has no number yet/u);
  const old = compareCounts({...countsOf(report(2)), oldCheck: 4}, countReport(report(2)));
  assert.deepEqual([old.passed, old.gone], [false, ["oldCheck"]]);
  const written = hold({...kept, oldCheck: 4}, report(2), "lower");
  assert.deepEqual([written.code, written.file.host.gap, "oldCheck" in written.file.host], [0, 2, false]);
});

test("a run that measured something else is not compared", () => {
  assert.equal(whyNotCounted(report(1), {os: "linux"}), null);
  for (const options of [{ids: ["one"]}, {textScale: 1.3}, {fullPage: false}, {platform: "android"}, {phones: [[320, 568]]}]) {
    assert.ok(whyNotCounted(report(1, {options}), {os: "linux"}), JSON.stringify(options));
    assert.equal(hold(countsOf(report(1)), report(1, {options})).code, 1);
  }
  assert.ok(whyNotCounted(report(1), {os: "darwin"}));
});

test("the kept file has one whole number per check and app", () => {
  const all = readCounts(defaultCountsPath);
  assert.deepEqual(Object.keys(all).sort(), Object.keys(APPS).sort());
  for (const [app, counts] of Object.entries(all)) {
    assert.deepEqual(Object.keys(counts), COUNT_IDS, `${app} has every check, in report order`);
    for (const [id, n] of Object.entries(counts)) assert.ok(Number.isInteger(n) && n >= 0, `${app} ${id}`);
  }
});

test("--counts takes check or lower", () => {
  assert.equal(parseCli(["--counts", "check"]).counts, "check");
  assert.equal(parseCli([]).counts, null);
  assert.throws(() => parseCli(["--counts", "higher"]), /check or lower/u);
});
