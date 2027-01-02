import assert from "node:assert/strict";
import test from "node:test";
import {loadRules} from "./lib/rules.mjs";
import {findingKey, scoreMeasurement} from "./lib/score.mjs";

const {rules} = loadRules();
const INK = "ff141114";
const TILE = "fff3f3f1";

/** A 390 by 812 page built piece by piece; `add` returns the new piece's id. */
function page() {
  const m = {w: 390, h: 812, pieces: [], texts: [], boxes: []};
  const add = (n, p, r, more = {}) => {
    m.pieces.push({i: m.pieces.length, n, p, r, ...more});
    return m.pieces.length - 1;
  };
  const text = (o, r, s, w, t, more = {}) => m.texts.push({o, r, s, w, f: "SF Pro", c: INK, t, ...more});
  const box = (o, r, more = {}) => m.boxes.push({o, r, k: "bg", c: TILE, rad: 20, bw: 0, bs: 0, bc: "", sh: 0, ...more});
  add("CatchTopBar", -1, [0, 44, 390, 56], {variant: "tool"});
  return {m, add, text, box};
}

/** A boxed list whose rows are `{start, size, weight, taps, support, field}`. */
function list(rows) {
  const p = page();
  const section = p.add("CatchSection", -1, [20, 120, 350, rows.length * 68]);
  const surface = p.add("CatchSectionSurface", section, [20, 120, 350, rows.length * 68]);
  p.box(surface, [20, 120, 350, rows.length * 68]);
  const lines = p.add("CatchRowLinesLayout", surface, [36, 120, 318, rows.length * 68]);
  rows.forEach((row, i) => {
    const y = 120 + i * 68;
    const id = p.add(row.field ? "CatchField" : "CatchIndexRow", lines, [36, y, 318, 68], {
      title: `Row ${i}`, onTap: row.taps ? "on" : "off", ...(row.density ? {density: row.density} : {}),
    });
    if (row.boxed) p.add("CatchFieldBoxLayout", id, [36, y + 24, 318, 44]);
    if (row.start) p.add("CatchAvatar", id, [36, y + 12, 40, 40]);
    p.text(id, [36 + (row.start ?? 0), y + 12, 150, 22], row.size ?? 17, row.weight ?? 600, `Row ${i}`);
    if (row.support) p.text(id, [36 + (row.start ?? 0), y + 36, 200, 20], 15, 400, "More about it");
  });
  return p.m;
}

const found = (m, check) => scoreMeasurement(m, rules).findings[check];

test("a list of one row look passes, and a second look is found", () => {
  const person = {start: 52, support: true, taps: true};
  assert.equal(found(list([person, person, person]), "rowLook").length, 0);
  const mixed = found(list([person, person, {start: 0, support: true, taps: true}]), "rowLook");
  assert.equal(mixed.length, 1);
  assert.equal(mixed[0].value, 2);
  assert.deepEqual(mixed[0].looks.map(l => l.start), [52, 0]);
  assert.equal(findingKey(mixed[0]), "2 looks in one list");
});

test("a small label over its value beside a large title is a second look", () => {
  const rows = [{field: true, size: 14}, {field: true, size: 14}, {field: true, size: 17, support: true}];
  assert.equal(found(list(rows), "rowLook").length, 1);
});

test("two densities in one list are two looks", () => {
  const rows = [{density: "compact", support: true}, {density: "roomy", support: true}];
  assert.equal(found(list(rows), "rowLook").length, 1);
});

test("bold for unread and outlined inputs are not a second look", () => {
  assert.equal(found(list([{weight: 700}, {weight: 600}]), "rowLook").length, 0);
  assert.equal(found(list([{field: true, size: 15, boxed: true}, {size: 17}]), "rowLook").length, 0);
});

test("a list may close with one tappable line about the whole list", () => {
  const person = {start: 52, support: true};
  const all = {start: 0, taps: true};
  assert.equal(found(list([person, person, person, all]), "rowLook").length, 0);
  assert.equal(found(list([person, all]), "rowLook").length, 1, "one row is not a list to close");
  assert.equal(found(list([all, person, person, person]), "rowLook").length, 1, "only the last row closes it");
  assert.equal(found(list([person, person, {start: 0}]), "rowLook").length, 1, "it has to do something");
});

/** Tabs on top, then chips or a second control, then a list. */
function switchers({second, label = null, section = null} = {}) {
  const p = page();
  p.add("CatchPageTabBar", -1, [20, 108, 350, 40]);
  if (label) p.text(p.add("CatchText", -1, [20, 160, 100, 18], {variant: label}), [20, 160, 100, 18], 14, 600, "Gender");
  const parent = section === null ? -1 : p.add("CatchSection", -1, [20, 160, 350, 80], {title: section});
  if (second === "tabs") p.add("CatchPageTabBar", parent, [20, 190, 350, 32]);
  if (second?.chips) {
    const row = p.add("CatchRail", parent, [20, 190, 350, 44]);
    second.chips.forEach((selected, i) => p.add("CatchChip", row, [20 + i * 80, 190, 72, 44], {selected: String(selected), onTap: "on", label: `C${i}`}));
  }
  p.add("CatchIndexRow", -1, [20, 300, 350, 68], {title: "Row"});
  return p.m;
}

test("one switcher above the content passes, and a second is found", () => {
  assert.equal(found(switchers(), "switchers").length, 0);
  assert.equal(found(switchers({second: "tabs"}), "switchers")[0].value, 2);
  assert.equal(found(switchers({second: {chips: [true, false, false]}}), "switchers").length, 1);
});

test("chips that pick several, and a form's questions, are not switchers", () => {
  assert.equal(found(switchers({second: {chips: [true, true, false]}}), "switchers").length, 0);
  assert.equal(found(switchers({second: {chips: [false, false]}}), "switchers").length, 0);
  const chips = [true, false];
  assert.equal(found(switchers({second: {chips}, label: "labelAction"}), "switchers").length, 0);
  assert.equal(found(switchers({second: {chips}, section: "When"}), "switchers").length, 0);
});

test("a switcher under the first row is not stacked on the others", () => {
  const m = switchers({second: "tabs"});
  m.pieces.find(p => p.n === "CatchIndexRow").r = [20, 156, 350, 30];
  assert.equal(found(m, "switchers").length, 0);
});

function styled(count, {y = 200, more = {}, owner = null} = {}) {
  const p = page();
  const id = owner ? p.add(owner, -1, [0, y, 390, 100]) : -1;
  const styles = [[28, 600], [20, 600], [17, 600], [17, 400], [15, 600], [15, 400], [13, 600], [13, 400], [12, 700]];
  styles.slice(0, count).forEach(([s, w], i) => p.text(i < 8 ? -1 : id, [20, i < 8 ? 120 + i * 30 : y, 200, 20], s, w, `T${i}`, i < 8 ? {} : more));
  return p.m;
}

test("eight text styles on the first screen pass, and a ninth is found", () => {
  assert.equal(found(styled(8), "styles").length, 0);
  const nine = found(styled(9), "styles");
  assert.equal(nine[0].value, 9);
  assert.equal(nine[0].label, "28/600 20/600 17/400 17/600 15/400 15/600 13/400 13/600 12/700");
  assert.equal(scoreMeasurement(styled(9), rules).stats.styles, 9, "the report shows the same count");
});

test("only what the first screen shows counts, dock and tab bar included", () => {
  assert.equal(found(styled(9, {y: 900}), "styles").length, 0, "below the fold");
  assert.equal(found(styled(9, {more: {hid: true}}), "styles").length, 0, "hidden");
  assert.equal(found(styled(9, {y: 900, owner: "CatchTabBar"}), "styles").length, 1, "floating");
  assert.equal(found(styled(9, {owner: "CatchSheet"}), "styles").length, 0, "a sheet is read on its own");
});

function boxed(start, {piece = "CatchSurface", width = 200, lead = null} = {}) {
  const p = page();
  const id = p.add(piece, -1, [20, 120, 350, 100]);
  p.box(id, [20, 120, 350, 100]);
  if (lead) p.add(lead, id, [36, 140, 40, 40]);
  p.text(id, [start, 140, width, 20], 15, 400, "Text");
  return p.m;
}

test("text on the box's inner edge passes, and text off it is found", () => {
  assert.equal(found(boxed(36), "boxEdge").length, 0);
  assert.deepEqual(found(boxed(40), "boxEdge").map(x => [x.value, x.label]), [[40, "Text"]]);
  assert.equal(found(boxed(30), "boxEdge").length, 1);
});

test("a line led by an avatar or an icon, centered text and a chat bubble pass", () => {
  assert.equal(found(boxed(46, {lead: "CatchAvatar"}), "boxEdge").length, 0);
  assert.equal(found(boxed(66), "boxEdge").length, 0, "an icon the probe leaves out may lead");
  assert.equal(found(boxed(45, {width: 300}), "boxEdge").length, 0, "centered");
  assert.equal(found(boxed(34, {piece: "CatchChatBubble"}), "boxEdge").length, 0);
});

function buttons(heights, more = {}) {
  const p = page();
  heights.forEach(([variant, h, parent], i) => {
    const up = parent ? p.add(parent, -1, [20, 200 + i * 60, 350, 56]) : -1;
    const id = p.add("CatchButton", up, [20, 200 + i * 60, 120, Math.max(44, h)], {variant, label: `B${i}`, ...more});
    p.box(id, [20, 200 + i * 60, 120, h], {rad: 10});
  });
  return p.m;
}

test("one kind of button in two sizes is found; two kinds and a row's button are not", () => {
  assert.equal(found(buttons([["secondary", 48], ["secondary", 48]]), "controlSize").length, 0);
  const two = found(buttons([["secondary", 48], ["secondary", 40]]), "controlSize");
  assert.equal(two[0].value, "48 and 40");
  assert.equal(two[0].label, "B0 | B1");
  assert.equal(found(buttons([["primary", 48], ["quiet", 36]]), "controlSize").length, 0);
  assert.equal(found(buttons([["secondary", 48], ["secondary", 36, "CatchIndexRow"]]), "controlSize").length, 0);
});

test("a button that is words alone has no height to check", () => {
  const at = (height, more) => {
    const p = page();
    const id = p.add("CatchButton", -1, [20, 200, 120, height], {label: "Later"});
    p.box(id, [20, 200, 120, height], {rad: 12, ...more});
    return found(p.m, "btnH").map(f => f.value);
  };
  assert.deepEqual(at(34, {}), [34]);
  assert.deepEqual(at(34, {c: "00000000"}), []);
});

test("the layer the app draws its messages in does not make the page under it float", () => {
  const inside = (between) => {
    const p = page();
    const layer = p.add("CatchNoticeOverlay", -1, [0, 0, 390, 812]);
    const owner = between.reduce((parent, name) => p.add(name, parent, [0, 0, 390, 3000]), layer);
    [[28, 600], [20, 600], [17, 600], [17, 400], [15, 600], [15, 400], [13, 600], [13, 400], [12, 700]]
      .forEach(([s, w], i) => p.text(owner, [20, 900 + i * 30, 200, 20], s, w, `T${i}`));
    return found(p.m, "styles").length;
  };
  assert.equal(inside(["CatchBannerStatusScope", "CatchScreen"]), 0, "a page's text far below the first screen");
  assert.equal(inside(["CatchBannerStatusScope", "CatchScreen", "CatchNotice"]), 0, "a message in the page");
  assert.equal(inside(["CatchNotice"]), 1, "a message over the page");
});

test("a sheet drawn alone is titled by its own header, and a page is not", () => {
  const drawn = (...names) => scoreMeasurement({
    w: 390, h: 812, texts: [], boxes: [],
    pieces: names.map((n, i) => ({i, n, p: i - 1, r: [0, 0, 390, 300]})),
  }, rules).findings.header.length;
  assert.equal(drawn("CatchSheet", "CatchSheetHeader"), 0);
  assert.equal(drawn("CatchSheet"), 1, "a sheet without a title");
  assert.equal(drawn("CatchScreen", "CatchSheet", "CatchSheetHeader"), 1, "a page without a bar under a sheet");
});
