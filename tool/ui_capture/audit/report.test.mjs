import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {diffReports, findingKeys} from "./lib/baseline.mjs";
import {computeCoverage} from "./lib/coverage.mjs";
import {embedJson, renderHtml} from "./lib/html.mjs";
import {buildReport} from "./lib/report.mjs";
import {comparePictures} from "./lib/pictures.mjs";
import {loadRules} from "./lib/rules.mjs";
import {parseCli, previousRun, probeEntrySource} from "./run.mjs";

const {rules, sha256} = loadRules();

function screen(id, score, findings = [], fit = {cut: [], broken: [], errors: []}) {
  return {id, score, variants: [{label: "390", findings, fit}], issues: [], kit: []};
}
const report = (runId, screens, extra = {}) => ({runId, options: {ids: null}, screens, kitWide: [], ...extra});

test("baseline diff reports improved, regressed, new and removed screens and checks", () => {
  const gap = {check: "gap", piece: "CatchSection", value: 16};
  const btn = {check: "btnH", piece: "CatchButton", value: 34};
  const base = report("a", [
    screen("better", 4, [gap, gap]),
    screen("worse", 0, [btn]),
    screen("gone", 2, [gap]),
    screen("same", 1, [btn]),
  ], {kitWide: [{key: "btnH|CatchButton|34", text: "Buttons are 34 tall", screens: ["worse", "same"]}]});
  const cur = report("b", [
    screen("better", 2, [gap]),
    screen("worse", 3, [btn, gap], {cut: [{kind: "cut", t: "Long title", r: [0, 0, 1, 1]}], broken: [], errors: []}),
    screen("same", 1, [btn]),
    screen("fresh", 5, [gap]),
  ], {kitWide: [{key: "btnH|CatchButton|34", text: "Buttons are 34 tall", screens: ["worse", "same", "fresh"]}]});
  const d = diffReports(base, cur);
  assert.equal(d.limited, false);
  assert.deepEqual(d.screens.improved.map(s => [s.id, s.fixed.length, s.added.length]), [["better", 1, 0]]);
  assert.deepEqual(d.screens.regressed.map(s => [s.id, s.added.length]), [["worse", 2]]);
  assert.deepEqual(d.screens.new.map(s => s.id), ["fresh"]);
  assert.deepEqual(d.screens.removed.map(s => s.id), ["gone"]);
  assert.equal(d.screens.unchanged, 1);
  assert.deepEqual(d.points, {before: 7, after: 11});
  const gapRow = d.checks.find(c => c.check === "gap");
  assert.deepEqual([gapRow.before.breaks, gapRow.after.breaks], [3, 3]);
  assert.equal(gapRow.before.screens, 2);
  assert.equal(gapRow.after.screens, 3);
  assert.equal(d.checks.find(c => c.check === "fit:cut").status, "regressed");
  assert.deepEqual(d.kit.map(k => [k.before, k.after, k.status]), [[2, 3, "regressed"]]);
});

test("a run limited by --ids compares only the screens both runs have", () => {
  const base = report("a", [screen("one", 2), screen("two", 2)]);
  const cur = report("b", [screen("one", 0)], {options: {ids: ["one"]}});
  const d = diffReports(base, cur);
  assert.equal(d.limited, true);
  assert.equal(d.comparedScreens, 1);
  assert.deepEqual(d.screens.removed, []);
  assert.deepEqual(d.points, {before: 2, after: 0});
});

test("finding keys leave positions out, so a moved finding is not new", () => {
  const a = screen("s", 0, [{check: "gap", piece: "CatchSection", value: 16, r: [0, 10, 1, 1]}]);
  const b = screen("s", 0, [{check: "gap", piece: "CatchSection", value: 16, r: [0, 90, 1, 1]}]);
  assert.deepEqual(findingKeys(a), findingKeys(b));
});

test("coverage lists uncaptured routes and missing state captures", () => {
  const c = computeCoverage({
    routes: [
      {id: "hostTodayScreen", path: "/host/today", renderKind: "builder"},
      {id: "hostFormsScreen", path: "/host/forms", renderKind: "builder"},
      {id: "hostOldScreen", path: "/host/old", renderKind: "redirect"},
      {id: "hostOlderScreen", path: "/host/older", renderKind: "redirect"},
      {id: "hostOldFormsScreen", path: "/host/old-forms", renderKind: "redirect"},
      {id: "hostLoopScreen", path: "/host/loop", renderKind: "redirect"},
    ],
    policy: [
      {routeId: "hostTodayScreen", status: "captured", captureIds: ["host_today_phone"]},
      {routeId: "hostOldScreen", status: "alias", canonicalRouteId: "hostTodayScreen"},
      {routeId: "hostOlderScreen", status: "alias", canonicalRouteId: "hostOldScreen"},
      {routeId: "hostOldFormsScreen", status: "alias", canonicalRouteId: "hostFormsScreen"},
      {routeId: "hostLoopScreen", status: "alias", canonicalRouteId: "hostLoopScreen"},
    ],
    entries: [
      {id: "host_today_phone", catalog: "host", routeIds: ["hostTodayScreen"]},
      {id: "host_today_empty", catalog: "host", routeIds: ["hostTodayScreen"]},
      {id: "host_today_load_error", catalog: "guest", routeIds: ["hostTodayScreen"]},
    ],
    catalog: "host",
  });
  const today = c.routes.find(r => r.id === "hostTodayScreen");
  assert.deepEqual(today.captures, ["host_today_empty", "host_today_load_error", "host_today_phone"]);
  assert.deepEqual(today.otherCatalog, ["host_today_load_error"]);
  assert.deepEqual(today.missingStates, ["loading"]);
  const coveredBy = Object.fromEntries(c.routes.map(r => [r.id, r.coveredBy]));
  assert.equal(coveredBy.hostTodayScreen, null, "a captured route covers itself");
  assert.equal(coveredBy.hostOldScreen, "hostTodayScreen");
  assert.equal(coveredBy.hostOlderScreen, "hostTodayScreen", "alias chains are followed");
  assert.equal(coveredBy.hostOldFormsScreen, null, "an uncaptured target covers nothing");
  assert.equal(coveredBy.hostLoopScreen, null, "a loop ends");
  assert.equal(c.totals.covered, 2);
  assert.equal(c.totals.uncaptured, 3);
  assert.equal(c.totals.uncapturedScreens, 1, "redirects are not screens");
  assert.equal(c.totals.missingLoading, 1);
});

function writeRun(dir) {
  fs.mkdirSync(path.join(dir, "screens", "host_demo"), {recursive: true});
  fs.writeFileSync(path.join(dir, "catalog.json"), JSON.stringify({
    textScale: 1, pixelRatio: 1, fullPage: true, maxHeight: 10000, wideMinWidth: 600, phones: [[390, 812], [320, 568]],
    entries: [
      {id: "host_demo", kind: "phone", routeIds: ["hostTodayScreen"], device: {id: "d", w: 390, h: 812}, variants: ["390", "320"]},
      {id: "host_demo_fragment", kind: "fragment", routeIds: [], variants: []},
      {id: "host_missing", kind: "unknown", error: "Unknown screen capture id."},
    ],
  }));
  const m = {
    w: 390, h: 812, fold: 812, pageH: 1400, passes: [{height: 812, scrollLeft: 588}, {height: 1400, scrollLeft: 0}],
    pieces: [{i: 0, n: "CatchSection", p: -1, r: [20, 100, 350, 100]}, {i: 1, n: "CatchSection", p: -1, r: [20, 216, 350, 100]}],
    texts: [], boxes: [],
  };
  fs.writeFileSync(path.join(dir, "screens", "host_demo", "390.json"), JSON.stringify(m));
  fs.writeFileSync(path.join(dir, "screens", "host_demo", "390.fit.json"), JSON.stringify({cut: [{kind: "cut", lines: 1, r: [20, 900, 200, 18], t: "Below the fold"}], broken: [], errors: []}));
  fs.writeFileSync(path.join(dir, "screens", "host_demo", "390.png"), "png");
}

test("buildReport scores a run directory and the page opens from disk", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-"));
  writeRun(dir);
  const r = buildReport({runDir: dir, rules, rulesInfo: {path: "tool/ui_capture/audit/audit_rules.json", sha256, version: rules.version}, app: "host", runId: "t", options: {ids: null}, coverage: null});
  assert.equal(r.totals.screens, 1);
  assert.deepEqual(r.catalog.fragmentsSkipped, ["host_demo_fragment"]);
  assert.deepEqual(r.failures.map(f => [f.id, f.variant]), [["host_demo", "320"], ["host_missing", null]]);
  const s = r.screens[0];
  assert.equal(s.variants[0].png, "screens/host_demo/390.png");
  assert.equal(s.variants[0].pageH, 1400);
  assert.deepEqual(s.issues.map(i => [i.check, i.points]), [["gap", 2], ["fit", 2]]);
  assert.equal(r.summary.find(x => x.label === "390").checks.find(c => c.check === "gap").breaks, 1);

  const html = renderHtml({...r, coverage: null}, {baselineImages: {host_demo: {390: "../old/screens/host_demo/390.png"}}});
  assert.doesNotMatch(html, /https?:\/\//u, "nothing loads from the network");
  assert.doesNotMatch(html, /\bfetch\(/u, "the data is embedded, not fetched");
  assert.match(html, /"png":"screens\/host_demo\/390.png"/u);
  fs.rmSync(dir, {recursive: true, force: true});
});

test("captures with one picture are listed, and large text is judged on fit alone", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-same-"));
  const pictures = {page: "normal", page_booking_failure: "normal", page_reduced_motion: "normal", page_text_scale_2: "large"};
  fs.writeFileSync(path.join(dir, "catalog.json"), JSON.stringify({textScale: 1, pixelRatio: 1, fullPage: true, maxHeight: 10000, wideMinWidth: 600, phones: [[390, 812]],
    entries: Object.keys(pictures).map(id => ({id, kind: "phone", routeIds: [], variants: ["390"]}))}));
  for (const [id, bytes] of Object.entries(pictures)) {
    const at = path.join(dir, "screens", id);
    fs.mkdirSync(at, {recursive: true});
    fs.writeFileSync(path.join(at, "390.png"), bytes);
    // Two sections 16 apart: a wrong gap at normal text size.
    fs.writeFileSync(path.join(at, "390.json"), JSON.stringify({w: 390, h: 812, ...(id.endsWith("scale_2") ? {largeText: true} : {}), texts: [], boxes: [],
      pieces: [{i: 0, n: "CatchSection", p: -1, r: [20, 100, 350, 100]}, {i: 1, n: "CatchSection", p: -1, r: [20, 216, 350, 100]}]}));
    fs.writeFileSync(path.join(at, "390.fit.json"), JSON.stringify({cut: [{kind: "cut", lines: 1, r: [20, 200, 200, 18], t: "Long title"}], broken: [], errors: []}));
  }
  const r = buildReport({runDir: dir, rules, rulesInfo: {path: "", sha256, version: rules.version}, app: "host", runId: "t", options: {ids: null}, coverage: null});
  fs.rmSync(dir, {recursive: true, force: true});
  assert.deepEqual(r.samePictures, [{variant: "390", ids: ["page", "page_booking_failure"]}]);
  assert.deepEqual([r.summary[0].fit.cut, r.summary[0].largeTextFit.cut], [3, 1]);
  const checks = id => r.screens.find(s => s.id === id).issues.map(i => i.check);
  assert.deepEqual([checks("page"), checks("page_text_scale_2")], [["gap", "fit"], ["fit"]]);
});

test("pictures of two runs are the same or changed, byte for byte", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-pictures-"));
  const run = (name, pictures) => {
    const screens = Object.entries(pictures).map(([id, bytes]) => {
      fs.mkdirSync(path.join(root, name, id), {recursive: true});
      if (bytes) fs.writeFileSync(path.join(root, name, id, "390.png"), bytes);
      return {id, variants: [{label: "390", png: bytes ? `${id}/390.png` : null}]};
    });
    return [{screens}, path.join(root, name)];
  };
  const before = run("a", {clock: "9:41", door: "door", gone: "x", blank: null});
  const after = run("b", {clock: "9:42", door: "door", fresh: "y", blank: "z"});
  assert.deepEqual(comparePictures(...before, ...after), {same: 1, changed: ["clock @390"]});
  fs.rmSync(root, {recursive: true, force: true});
});

test("embedded JSON cannot close its script element", () => {
  assert.equal(embedJson({t: "</script><b>"}), '{"t":"\\u003c/script>\\u003cb>"}');
});

test("the CLI parses its options and refuses bad ones", () => {
  const o = parseCli(["--app", "host", "--ids", "a, b", "--text-scale", "1.3", "--baseline", "previous", "--strict"]);
  assert.deepEqual([o.app, o.ids, o.textScale, o.baseline, o.strict, o.fullPage], ["host", ["a", "b"], 1.3, "previous", true, true]);
  assert.equal(parseCli(["--no-full-page"]).fullPage, false);
  assert.deepEqual([parseCli(["--app", "consumer"]).app, parseCli(["--app", "consumer"]).out], ["consumer", path.join("build", "ui_audit", "consumer")]);
  assert.throws(() => parseCli(["--app", "guest"]), /--app must be one of host, consumer/u);
  assert.throws(() => parseCli(["--text-scale", "big"]), /positive number/u);
  assert.throws(() => parseCli(["--phones", "390"]), /--phones/u);
  assert.deepEqual([parseCli([]).platform, parseCli(["--platform", "android"]).platform], ["ios", "android"]);
  assert.throws(() => parseCli(["--platform", "windows"]), /--platform must be ios or android/u);
  assert.throws(() => parseCli(["--unknown"]));
});

test("the probe entry imports the catalog by file URL", () => {
  const src = probeEntrySource("/repo/apps/host/test/ui_captures/host_capture_catalog.dart");
  assert.match(src, /import 'file:\/\/\/repo\/apps\/host\/test\/ui_captures\/host_capture_catalog.dart' as catalog;/u);
  assert.match(src, /runUiAuditProbe\(/u);
});

test("--baseline previous picks the newest other run with a report", () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), "ui-audit-runs-"));
  for (const name of ["r1", "r2"]) {
    fs.mkdirSync(path.join(out, name));
    fs.writeFileSync(path.join(out, name, "report.json"), "{}");
  }
  fs.mkdirSync(path.join(out, "r3"));
  const later = new Date(Date.now() + 5000);
  fs.utimesSync(path.join(out, "r2"), later, later);
  assert.equal(previousRun(out, path.join(out, "r3")), path.join(out, "r2"));
  assert.equal(previousRun(out, path.join(out, "r2")), path.join(out, "r1"));
  fs.rmSync(out, {recursive: true, force: true});
});
