import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {expectsError, unexpectedError} from "./lib/error_state.mjs";
import {buildReport} from "./lib/report.mjs";
import {loadRules} from "./lib/rules.mjs";

const {rules, sha256} = loadRules();
const text = (t, more = {}) => ({o: -1, r: [36, 200, 200, 20], s: 15, w: 400, f: "SF Pro", c: "ff141114", t, ...more});
const page = (more = {}) => ({w: 390, h: 812, fold: 812, pageH: 812, pieces: [], boxes: [], texts: [text("Tuesday Trivia Night")], ...more});
const broken = {widgets: ["CatchErrorState"], reads: ["watchEventProvider: no fixture"]};

test("a healthy picture passes, and one with an error state is named with its read", () => {
  assert.equal(unexpectedError("guest_book_sheet", page(), rules), null);
  const said = unexpectedError("guest_book_sheet", page({errorState: broken}), rules);
  assert.match(said, /error nobody expected \(CatchErrorState\): watchEventProvider: no fixture/u);
});

test("a failure a screen draws as a notice is found by its words", () => {
  const notice = page({texts: [text("Your numbers didn’t load")]});
  assert.match(unexpectedError("host_today_phone", notice, rules), /Your numbers didn’t load/u);
  notice.texts[0].hid = true;
  assert.equal(unexpectedError("host_today_phone", notice, rules), null, "a hidden text is not on the picture");
});

test("a capture named for an error, or listed with its reason, may show one", () => {
  assert.ok(expectsError("host_today_load_error", rules));
  assert.ok(expectsError("host_work_event_cancelled", rules));
  assert.ok(expectsError("event_detail_not_found", rules));
  assert.ok(!expectsError("host_terror_night", rules), "a word, not a part of one");
  assert.equal(unexpectedError("host_today_load_error", page({errorState: broken}), rules), null);
});

test("an unexpected error and a cut-off dialog are failures in the report", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-errors-"));
  const entries = ["host_demo", "host_demo_error", "host_fine", "host_cut_off", "host_no_layout"].map(id => ({id, kind: "phone", routeIds: [], variants: ["390"]}));
  fs.writeFileSync(path.join(dir, "catalog.json"), JSON.stringify({textScale: 1, pixelRatio: 1, fullPage: true, maxHeight: 10000, wideMinWidth: 600, phones: [[390, 812]], entries}));
  for (const {id} of entries) {
    fs.mkdirSync(path.join(dir, "screens", id), {recursive: true});
    fs.writeFileSync(path.join(dir, "screens", id, "390.json"), JSON.stringify(page({host_fine: {}, host_no_layout: {}, host_cut_off: {cutOff: true}}[id] ?? {errorState: broken})));
  }
  fs.writeFileSync(path.join(dir, "screens", "host_no_layout", "390.fit.json"), JSON.stringify({cut: [], broken: [], errors: [
    {kind: "overflow", t: "A RenderFlex overflowed by 4 pixels", r: null}, {kind: "error", t: "BoxConstraints forces an infinite height.", r: null}]}));
  const r = buildReport({runDir: dir, rules, rulesInfo: {path: "", sha256, version: rules.version}, app: "host", runId: "t", options: {ids: null}, coverage: null});
  fs.rmSync(dir, {recursive: true, force: true});
  assert.deepEqual(r.failures.map(f => f.id), ["host_demo", "host_cut_off", "host_no_layout"]);
  assert.match(r.failures[2].reason, /infinite height/u);
  assert.match(r.failures[1].reason, /its picture leaves out/u);
  assert.equal(r.totals.clean, 2);
});
