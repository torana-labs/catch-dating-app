import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {loadRules, rulesSchemaPath, validateSchema} from "./lib/rules.mjs";
import {CHECK_IDS, findingKey, pyRound, scoreMeasurement} from "./lib/score.mjs";
import {dedupeFit, fitIssues, kitFindings, screenIssues} from "./lib/rank.mjs";

const {rules} = loadRules();
const clone = value => structuredClone(value);

/** A 390 by 812 page with one top bar, one section and nothing wrong. */
function cleanPage() {
  return {
    w: 390,
    h: 812,
    pieces: [
      {i: 0, n: "CatchTopBar", p: -1, r: [0, 44, 390, 56], variant: "tabHome"},
      {i: 1, n: "CatchSection", p: -1, r: [20, 120, 350, 200]},
      {i: 2, n: "CatchButton", p: 1, r: [20, 260, 350, 48], variant: "primary", size: "lg", label: "Save"},
    ],
    texts: [
      {o: 0, r: [20, 60, 200, 24], s: 17, w: 600, f: "SF Pro", c: "ff141114", t: "Today"},
      {o: 1, r: [36, 130, 300, 20], s: 15, w: 400, f: "SF Pro", c: "ff141114", t: "Body"},
    ],
    boxes: [
      {o: 2, r: [20, 260, 350, 48], k: "bg", c: "ff141114", rad: 9999, bw: 0, bs: 0, bc: "", sh: 0},
      {o: 1, r: [20, 120, 350, 200], k: "bg", c: "fff3f3f1", rad: 16, bw: 0, bs: 0, bc: "", sh: 0},
    ],
  };
}

const count = (m, r = rules, app = "host") => {
  const {findings} = scoreMeasurement(m, r, {app});
  return Object.fromEntries(CHECK_IDS.map(k => [k, findings[k].length]));
};

test("a clean page has no findings", () => {
  const c = count(cleanPage());
  assert.deepEqual(Object.entries(c).filter(([, n]) => n), []);
});

test("what nothing paints is not counted", () => {
  const withBadge = more => {
    const m = cleanPage();
    m.pieces.push({i: 3, n: "CatchBadge", p: 1, r: [36, 160, 160, 30], label: "Sat 6 Jun at 6:00 PM", ...more});
    m.boxes.push({o: 3, r: [36, 160, 160, 30], k: "bg", c: "fff3f3f1", rad: 9999, bw: 0, bs: 0, bc: "", sh: 0, ...more});
    return count(m);
  };
  const shown = withBadge({});
  assert.deepEqual([shown.badgeSentence, shown.badgeH], [1, 1]);
  const unseen = withBadge({hid: true});
  assert.deepEqual([unseen.badgeSentence, unseen.badgeH], [0, 0], "a copy that only keeps room free");
});

test("a section in a box starts on the box's inner edge", () => {
  const inBox = x => {
    const m = cleanPage();
    m.pieces.push({i: 3, n: "CatchSurface", p: -1, r: [20, 340, 350, 200]});
    m.pieces.push({i: 4, n: "CatchSection", p: 3, r: [x, 360, 318, 60]});
    return count(m).edge;
  };
  assert.equal(inBox(36), 0);
  assert.equal(inBox(28), 1);
});

test("a page without a top bar is found, but for a message that stands where no page is", () => {
  const m = cleanPage();
  m.pieces = m.pieces.filter(p => p.n !== "CatchTopBar");
  const header = id => scoreMeasurement(m, rules, {id}).findings.header.length;
  assert.equal(header("host_people"), 1);
  for (const id of Object.keys(rules.header.expected)) assert.equal(header(id), 0, id);
});

test("text sizes and weights outside the rules are found, bar titles apart", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchText", p: 0, r: [20, 60, 200, 24], variant: "titleTopBar"});
  m.texts.push({o: 3, r: [20, 60, 200, 24], s: 17, w: 600, f: "SF Pro", c: "", t: "Title"});
  m.texts.push({o: 1, r: [20, 160, 200, 20], s: 19, w: 300, f: "SF Pro", c: "", t: "Lead"});
  const c = count(m);
  assert.equal(c.bar20, 1);
  assert.equal(c.size, 1);
  assert.equal(c.weight, 1);
});

test("19 is a person's own words, and off the scale in any other role", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchText", p: 0, r: [20, 60, 200, 24], variant: "bodyLead"}, {i: 4, n: "CatchText", p: 0, r: [20, 90, 200, 24], variant: "body"});
  m.texts.push({o: 3, r: [20, 60, 200, 24], s: 19, w: 400, f: "SF Pro", c: "", t: "Quiz captain"});
  assert.deepEqual([count(m).size, count(m).textPair], [0, 0]);
  m.texts.push({o: 4, r: [20, 90, 200, 24], s: 19, w: 400, f: "SF Pro", c: "", t: "A sentence"});
  assert.equal(count(m).size, 1);
});

test("a size and a weight that no role has together are found", () => {
  const set = (s, w) => {
    const m = cleanPage();
    m.pieces.push({i: 3, n: "CatchChip", p: 1, r: [20, 160, 80, 36]});
    m.texts.push({o: 3, r: [36, 170, 48, 18], s, w, f: "SF Pro", c: "", t: "Runs"});
    return scoreMeasurement(m, rules).findings;
  };
  const chip = set(15, 700);
  assert.deepEqual(chip.textPair.map(findingKey), ["15/700 · CatchChip"]);
  assert.deepEqual([chip.size.length, chip.weight.length], [0, 0], "each is on its own scale");
  assert.equal(set(14, 600).textPair.length, 0, "the chip's own role");
  assert.equal(set(12, 600).textPair.length, 1);
  const off = set(19, 400);
  assert.deepEqual([off.size.length, off.textPair.length], [1, 0], "a size off the scale is one finding, not two");
  assert.equal(kitFindings(chip, rules)[0].text, "CatchChip is set in 15/700; no text role has that size with that weight.");
});

test("a bar title at the bar title size passes, and that size is on the scale elsewhere", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchText", p: 0, r: [20, 60, 200, 24], variant: "titleTopBar"});
  m.texts.push({o: 3, r: [20, 60, 200, 24], s: 20, w: 600, f: "SF Pro", c: "", t: "Title"});
  assert.equal(count(m).bar20, 0);
  assert.equal(count(m).size, 0);
  m.texts.push({o: 1, r: [20, 160, 200, 20], s: 20, w: 600, f: "SF Pro", c: "", t: "Heading"});
  assert.equal(count(m).size, 0);
});

test("avatar text is skipped", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchAvatar", p: 1, r: [20, 200, 32, 32]});
  m.texts.push({o: 3, r: [20, 200, 32, 32], s: 11, w: 700, f: "SF Pro", c: "", t: "AB"});
  assert.equal(count(m).size, 0);
});

test("the brand font is found outside the allowed bars and pieces", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchText", p: 1, r: [20, 130, 300, 36], variant: "displayTitle"});
  m.pieces.push({i: 4, n: "CatchMetricTile", p: 1, r: [20, 200, 160, 80]});
  m.texts.push({o: 3, r: [20, 130, 300, 36], s: 38, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "1,204"});
  m.texts.push({o: 4, r: [20, 210, 140, 30], s: 30, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "₹998"});
  const {findings} = scoreMeasurement(m, rules);
  assert.deepEqual(findings.brandFont.map(x => [x.value, x.piece]), [[38, "displayTitle"], [30, "CatchMetricTile"]], "keyed by the text variant, else the owner piece");
  assert.deepEqual(findings.brandFont.map(x => findingKey(x)), ["38 · displayTitle", "30 · CatchMetricTile"]);
  assert.equal(count(m).size, 0, "brand-font text at scale sizes adds no size finding");

  const moment = clone(m);
  moment.pieces[0].variant = "moment";
  assert.equal(count(moment).brandFont, 0, "a moment screen may use the brand font");

  const r2 = clone(rules);
  r2.brandFont.allowedOwners.push("CatchMetricTile");
  assert.deepEqual(scoreMeasurement(m, r2).findings.brandFont.map(x => x.piece), ["displayTitle"], "a listed piece anywhere in the owner chain allows it");
  m.pieces[3].p = 4;
  assert.equal(count(m, r2).brandFont, 0, "a text nested inside a listed piece is allowed too");

  const a = cleanPage();
  a.pieces.push({i: 3, n: "CatchAvatar", p: 1, r: [20, 200, 40, 40]});
  a.texts.push({o: 3, r: [20, 200, 40, 40], s: 24, w: 600, f: "packages/catch_ui/Archivo", c: "", t: "AB"});
  assert.equal(count(a).brandFont, 0, "avatar initials are skipped");
});

test("28 is on the text scale", () => {
  const m = cleanPage();
  m.texts.push({o: 1, r: [20, 160, 200, 30], s: 28, w: 600, f: "SF Pro", c: "", t: "₹998"});
  assert.equal(count(m).size, 0);
});

test("corner sizes come from the rules, pills and circles pass", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchFieldInput", p: 1, r: [20, 200, 350, 48]});
  m.boxes.push({o: 3, r: [20, 200, 350, 48], k: "bg", c: "ffffffff", rad: 12, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  m.boxes.push({o: 1, r: [20, 300, 40, 40], k: "bg", c: "ffffffff", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
  m.boxes.push({o: 1, r: [20, 300, 40, 40], k: "bg", c: "ffffffff", rad: -1, bw: 0, bs: 0, bc: "", sh: 0});
  assert.equal(count(m).corner, 1);
  const r2 = clone(rules);
  r2.corners.allowed.push(12);
  assert.equal(count(m, r2).corner, 0, "a value added to the rules file is allowed");
});

test("the small corner is for small pieces only", () => {
  const {radius, maxSide} = rules.corners.small;
  const box = (side) => {
    const m = cleanPage();
    m.boxes.push({o: 1, r: [20, 300, 200, side], k: "bg", c: "ffffffff", rad: radius, bw: 0, bs: 0, bc: "", sh: 0});
    return count(m).corner;
  };
  assert.equal(box(maxSide), 0);
  assert.equal(box(maxSide + 1), 1);
});

test("button, chip and badge heights are read from the rules", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchButton", p: 1, r: [20, 330, 80, 34], variant: "secondary", size: "sm", label: "Edit"});
  m.boxes.push({o: 3, r: [20, 330, 80, 34], k: "bg", c: "ffffffff", rad: 9999, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  m.pieces.push({i: 4, n: "CatchChip", p: 1, r: [120, 330, 80, 42], size: "md", label: "All"});
  m.boxes.push({o: 4, r: [120, 330, 80, 42], k: "bg", c: "ffffffff", rad: 9999, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  m.boxes.push({o: 4, r: [120, 330, 80, 42], k: "bg", c: "ffffffff", rad: 9999, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  m.pieces.push({i: 5, n: "CatchBadge", p: 1, r: [220, 330, 40, 24], size: "sm", label: "New"});
  m.boxes.push({o: 5, r: [220, 330, 40, 24], k: "bg", c: "fff5c451", rad: 9999, bw: 0, bs: 0, bc: "", sh: 0});
  const c = count(m);
  assert.equal(c.btnH, 1);
  assert.equal(c.chipH, 1, "one chip finding per height, size and label");
  assert.equal(c.badgeH, 1);
  const r2 = clone(rules);
  r2.heights.button.allowed.push(34);
  assert.equal(count(m, r2).btnH, 0);
});

test("outlines on non-controls and shadows on non-floating pieces are found", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchBadge", p: 1, r: [20, 330, 60, 22], label: "Open"});
  m.boxes.push({o: 3, r: [20, 330, 60, 22], k: "bg", c: "ffffffff", rad: 9999, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  m.pieces.push({i: 4, n: "CatchChip", p: 1, r: [100, 330, 60, 36]});
  m.boxes.push({o: 4, r: [100, 330, 60, 36], k: "bg", c: "ff141114", rad: 9999, bw: 0, bs: 0, bc: "", sh: 1});
  m.pieces.push({i: 5, n: "CatchDock", p: -1, r: [0, 700, 390, 112]});
  m.boxes.push({o: 5, r: [0, 700, 390, 112], k: "bg", c: "ffffffff", rad: 0, bw: 0, bs: 0, bc: "", sh: 1});
  const c = count(m);
  assert.equal(c.outline, 1);
  assert.equal(c.shadow, 1, "the dock floats");
});

test("a surface or icon action that floats casts a shadow, and one that does not is found", () => {
  const cast = (n, more) => {
    const m = cleanPage();
    m.pieces.push({i: 3, n, p: 1, r: [20, 330, 350, 60], ...more}, {i: 4, n: "CatchPaintSurface", p: 3, r: [20, 330, 350, 60]});
    m.boxes.push({o: 4, r: [20, 330, 350, 60], k: "bg", c: "ffffffff", rad: 24, bw: 0, bs: 0, bc: "", sh: 1});
    return scoreMeasurement(m, rules).findings.shadow.map(x => x.piece);
  };
  assert.deepEqual(cast("CatchSurface", {block: "floating"}), []);
  assert.deepEqual(cast("CatchSurface", {block: "tile"}), ["CatchSurface"], "named by the piece, not by what paints it");
  assert.deepEqual(cast("CatchIconAction", {variant: "float"}), []);
  assert.deepEqual(cast("CatchFloatingAction", {}), []);
  assert.deepEqual(cast("CatchPolaroid", {}), ["CatchPolaroid"]);
});

test("a line that is the drawing itself is not an outline", () => {
  const lined = n => {
    const m = cleanPage();
    m.pieces.push({i: 3, n, p: 1, r: [36, 330, 40, 40]});
    m.boxes.push({o: 3, r: [36, 330, 40, 40], k: "bg", c: "ffffffff", rad: -1, bw: 2, bs: 4, bc: "ff141114", sh: 0});
    return count(m).outline;
  };
  for (const n of ["CatchAvatar", "CatchMarker", "CatchTimelineList", "CatchDistanceOverlay", "CatchPickerField"]) assert.equal(lined(n), 0, n);
  for (const n of ["CatchBadge", "CatchIconTile", "CatchPhotoGridTile"]) assert.equal(lined(n), 1, n);
});

test("primary buttons: two in one block, and two on the first screen", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchButton", p: 1, r: [20, 200, 350, 48], variant: "primary", label: "Also"});
  assert.equal(count(m).primary2, 1);
  const n = cleanPage();
  n.pieces.push({i: 3, n: "CatchSection", p: -1, r: [20, 400, 350, 200]});
  n.pieces.push({i: 4, n: "CatchButton", p: 3, r: [20, 500, 350, 48], variant: "primary", label: "Other"});
  assert.equal(count(n).primaryScreen, 1);
  // Below the fold it no longer shows at once.
  n.pieces[4].r = [20, 1500, 350, 48];
  assert.equal(count(n).primaryScreen, 0);
  // While the page loads it is a gray bar.
  const gray = cleanPage();
  gray.pieces.push({i: 3, n: "CatchSkeleton", p: -1, r: [20, 400, 350, 200]});
  for (const i of [4, 5]) gray.pieces.push({i, n: "CatchButton", p: 3, r: [20, 300 + i * 60, 350, 48], variant: "primary", label: "Allow"});
  assert.deepEqual([count(gray).primary2, count(gray).primaryScreen], [0, 0]);
  // Nor does it under the dock, which covers the foot of the page.
  const under = clone(n);
  under.pieces[4].r = [20, 760, 350, 48];
  assert.equal(count(under).primaryScreen, 1);
  under.pieces.push({i: 5, n: "CatchDock", p: -1, r: [0, 1450, 390, 120]});
  assert.equal(count(under).primaryScreen, 0);
  // Inside a dock it shows on the first screen wherever the tall page puts it.
  n.pieces.push({i: 5, n: "CatchDock", p: -1, r: [0, 1450, 390, 120]});
  n.pieces[4].p = 5;
  assert.equal(count(n).primaryScreen, 1);
});

test("spotlights, nesting, header, edge and gap", () => {
  const m = cleanPage();
  m.boxes.push({o: 1, r: [20, 120, 300, 100], k: "bg", c: "fff5c451", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
  m.boxes.push({o: 1, r: [20, 240, 300, 100], k: "bg", c: "ff5ccb9f", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
  assert.equal(count(m).spot2, 1);

  const n = cleanPage();
  n.boxes.push({o: 1, r: [30, 130, 200, 80], k: "bg", c: "fff3f3f1", rad: 16, bw: 0, bs: 0, bc: "", sh: 0});
  assert.equal(count(n).nestSame, 1);
  const other = clone(n);
  Object.assign(other.boxes.at(-1), {c: "fff5e9d0", at: "apps/host/lib/today/today_body.dart:12"});
  const [nested] = scoreMeasurement(other, rules).findings.nestBox;
  assert.equal(findingKey(nested), "apps/host/lib/today/today_body.dart:12", "a box of another color in a box, by its place in the code");
  other.boxes.at(-1).c = "ffffffff";
  assert.equal(count(other).nestBox, 0, "the nested tile may");
  other.boxes.at(-1).c = "fff5e9d0";
  other.pieces.push({i: 3, n: "CatchButton", p: 1, r: [30, 130, 200, 80]});
  other.boxes.at(-1).o = 3;
  assert.equal(count(other).nestBox, 0, "a button may sit in a box");
  other.pieces.at(-1).n = "CatchNotice";
  assert.equal(count(other).nestBox, 1, "a notice takes its tint off in a tile");
  other.boxes.find(b => b.c === "fff3f3f1").c = "ff5ccb9f";
  assert.equal(count(other).nestBox, 0, "and keeps it on a format's color");

  const h = cleanPage();
  h.texts.push({o: 1, r: [20, 130, 300, 36], s: 38, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "1,204"});
  assert.equal(count(h).header, 0, "a display headline is no longer asked for, nor its size checked");
  h.pieces[0].r = [0, 44, 390, 0];
  assert.equal(count(h).header, 1, "a page with no top bar is found");

  const e = cleanPage();
  e.pieces.push({i: 3, n: "CatchSection", p: -1, r: [32, 336, 326, 100]});
  const c = count(e);
  assert.equal(c.edge, 1);
  e.w = 1024;
  e.pieces.at(-1).r = [48, 336, 928, 100];
  assert.equal(count(e).edge, 0, "a wide page starts at 48");
  e.pieces.at(-1).r = [20, 336, 984, 100];
  assert.equal(count(e).edge, 1);
  assert.equal(c.gap, 1, "16 between the sections instead of 28");
  const held = cleanPage();
  const top = held.pieces.find(p => p.n === "CatchSection").r;
  held.pieces.push({i: 3, n: "CatchSection", p: -1, r: [20, top[1] + top[3] + 28, 350, 100]});
  held.pieces.push({i: 4, n: "CatchButton", p: 3, r: [300, top[1] + top[3] + 17, 60, 10], label: "Hide"});
  assert.equal(count(held).gap, 0, "a section's own button may reach over its edge");
  const faded = cleanPage();
  const before = count(faded).gap;
  const first = faded.pieces.find(p => p.n === "CatchSection").r;
  faded.pieces.push({i: 3, n: "CatchSection", p: -1, r: [20, first[1] + first[3] + 28, 350, 100]});
  faded.boxes.push({o: 0, r: [0, first[1] + first[3] + 4, 390, 20], k: "bg", c: "ffffffff", g: true, rad: 0, bw: 0, bs: 0, bc: "", sh: 0});
  assert.equal(count(faded).gap, before, "the fade at the save bar is no part of the page");
});

/** A page whose sheet, as tall as a real one, covers its lower half. */
function pageUnderSheet() {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchSheet", p: -1, r: [0, 400, 390, 412]});
  m.pieces.push({i: 4, n: "CatchButton", p: 3, r: [20, 700, 350, 48], variant: "primary", label: "Copy link"});
  return m;
}

test("a sheet is read on its own, apart from the page it covers", () => {
  const m = pageUnderSheet();
  assert.equal(count(m).primaryScreen, 0, "one main button on the page, one in the sheet");
  m.pieces.push({i: 5, n: "CatchButton", p: 3, r: [20, 640, 350, 48], variant: "primary", label: "Share"});
  assert.equal(count(m).primaryScreen + count(m).primary2, 1, "two in the sheet");

  const n = pageUnderSheet();
  n.pieces.push({i: 5, n: "CatchSurface", p: 3, r: [20, 440, 350, 240]});
  n.boxes.push({o: 5, r: [20, 440, 350, 240], k: "bg", c: "fff3f3f1", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
  // A tile and a label of the page, right behind the sheet's box.
  n.boxes.push({o: 1, r: [20, 460, 350, 100], k: "bg", c: "fff3f3f1", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
  n.texts.push({o: 1, r: [20, 580, 60, 20], s: 15, w: 400, f: "SF Pro", c: "ff141114", t: "Area"});
  assert.equal(count(n).nestSame, 0);
  assert.equal(count(n).boxEdge, 0);
  n.texts.push({o: 5, r: [32, 470, 60, 20], s: 15, w: 400, f: "SF Pro", c: "ff141114", t: "City"});
  assert.equal(count(n).boxEdge, 1, "what stands in the sheet's own box is read");
});

test("nobody reads the sample words and colors of a page that loads", () => {
  const sample = piece => {
    const m = cleanPage();
    m.pieces.push({i: 3, n: piece, p: 1, r: [20, 130, 350, 100]});
    m.pieces.push({i: 4, n: "CatchBadge", p: 3, r: [36, 140, 160, 22], label: "Fri 2 Jan at 7"});
    for (const [s, w] of [[48, 760], [38, 760], [30, 760], [24, 760], [20, 760], [17, 700], [16, 600], [13, 400], [12, 700]]) {
      m.texts.push({o: 4, r: [36, 140, 60, 14], s, w, f: "SF Pro", c: "", t: "Sample"});
    }
    for (const y of [130, 180]) m.boxes.push({o: 3, r: [20, y, 300, 90], k: "bg", c: "fff07a55", rad: 20, bw: 0, bs: 0, bc: "", sh: 0});
    const c = count(m);
    return [c.badgeSentence, c.styles, c.spot2];
  };
  assert.deepEqual(sample("CatchSurface"), [1, 1, 1]);
  assert.deepEqual(sample("CatchSkeleton"), [0, 0, 0]);
});

test("the space between two sections ends at whatever stands between them", () => {
  const between = (add, {w = 390, y = 348, parent = -1} = {}) => {
    const m = cleanPage();
    m.w = w;
    m.pieces[1].r[2] = w - 40;
    if (parent !== -1) m.pieces.push({i: parent, n: "CatchStack", p: -1, r: [20, 120, w - 40, 800]});
    m.pieces[1].p = parent;
    m.pieces.push({i: 8, n: "CatchSection", p: parent, r: [20, y, w - 40, 100]});
    add(m);
    return scoreMeasurement(m, rules).findings.gap.map(g => g.value);
  };
  const photo = y => m => m.pieces.push({i: 9, n: "CatchNetworkImage", p: -1, r: [20, y, 350, 400]});
  assert.deepEqual(between(photo(348), {y: 776}), []);
  assert.deepEqual(between(photo(336), {y: 776}), [16], "the photo stands 16 under the section, 40 over the next");
  assert.deepEqual(between(() => {}, {y: 347}), [], "places are rounded, so 27 may be 28");
  assert.deepEqual(between(() => {}, {y: 332}), [12]);
  assert.deepEqual(between(() => {}, {y: 332, parent: 7}), [], "boxes that belong together stand 12 apart");
  assert.deepEqual(between(() => {}, {y: 360}), [40]);
  assert.deepEqual(between(() => {}, {y: 360, w: 1024}), [], "sections stand 40 apart on a wide window");
});

test("a section in a form's scope is measured like one without", () => {
  const scoped = y => {
    const m = cleanPage();
    m.pieces.push({i: 7, n: "CatchFormScope", p: -1, r: [20, y, 350, 100]});
    m.pieces.push({i: 8, n: "CatchSection", p: 7, r: [20, y, 350, 100]});
    m.pieces.push({i: 9, n: "CatchSection", p: -1, r: [20, y + 128, 350, 100]});
    return scoreMeasurement(m, rules).findings.gap.map(g => g.value);
  };
  assert.deepEqual(scoped(348), []);
  assert.deepEqual(scoped(332), [12]);
});

test("the parts of one section may stand 12 apart", () => {
  const nested = between => {
    const m = cleanPage();
    m.pieces.push({i: 7, n: "CatchSection", p: -1, r: [20, 348, 350, 200 + between]});
    m.pieces.push({i: 8, n: "CatchSection", p: 7, r: [20, 348, 350, 100]});
    m.pieces.push({i: 9, n: "CatchSection", p: 7, r: [20, 448 + between, 350, 100]});
    return scoreMeasurement(m, rules).findings.gap.map(g => g.value);
  };
  assert.deepEqual(nested(12), []);
  assert.deepEqual(nested(20), [20]);
});

test("badge sentences are found, and a list inside a tile is fine", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchBadge", p: 1, r: [20, 200, 200, 22], label: "Opens on Friday at six"});
  m.pieces.push({i: 4, n: "CatchSurface", p: 1, r: [20, 230, 350, 120]});
  m.pieces.push({i: 5, n: "CatchIndexRow", p: 4, r: [20, 230, 350, 56], title: "Ada"});
  m.pieces.push({i: 6, n: "CatchIndexRow", p: 4, r: [20, 290, 350, 56], title: "Bea"});
  const c = count(m, rules, "consumer");
  assert.equal(c.badgeSentence, 1);
  assert.equal(c.looseRow, 0);
});

test("a row outside a box is found in either app, and one in a box is not", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchSectionSurface", p: 1, r: [20, 130, 350, 60]});
  m.pieces.push({i: 4, n: "CatchIndexRow", p: 3, r: [36, 130, 318, 56], title: "Ada"});
  assert.equal(count(m).looseRow, 0);
  m.pieces.push({i: 5, n: "CatchIndexRow", p: 1, r: [20, 200, 350, 56], title: "Bea"});
  assert.equal(count(m).looseRow, 1);
  assert.equal(count(m, rules, "consumer").looseRow, 1);
});

test("pyRound rounds ties to even, as Python does", () => {
  assert.equal(pyRound(29.5), 30);
  assert.equal(pyRound(30.5), 30);
  assert.equal(pyRound(16.25, 1), 16.2);
  assert.equal(pyRound(17.04, 1), 17);
});

test("ranking splits a screen's own problems from kit-wide ones", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchSection", p: -1, r: [20, 336, 350, 100]});
  m.pieces.push({i: 4, n: "CatchButton", p: 1, r: [20, 200, 80, 34], variant: "secondary", size: "sm"});
  m.boxes.push({o: 4, r: [20, 200, 80, 34], k: "bg", c: "ffffffff", rad: 9999, bw: 1, bs: 4, bc: "ff141114", sh: 0});
  const {findings} = scoreMeasurement(m, rules);
  const own = screenIssues(findings, 390, rules);
  assert.deepEqual(own.map(i => [i.check, i.points]), [["gap", 2]]);
  assert.deepEqual(screenIssues(findings, 1024, rules), [], "gap and edge count only on phone widths");
  const kit = kitFindings(findings, rules);
  assert.deepEqual(kit.map(k => k.key), ["btnH|CatchButton|34"]);
  assert.match(kit[0].text, /34 tall; the rules allow 48, 36/u);
});

test("the brand font rule holds only in the apps it names", () => {
  const m = cleanPage();
  m.texts.push({o: 1, r: [20, 130, 300, 36], s: 38, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "Sunday Walk"});
  assert.equal(scoreMeasurement(m, rules).findings.brandFont.length, 1);
  assert.equal(scoreMeasurement(m, rules, {app: "consumer"}).findings.brandFont.length, 0);
});

test("each repeated fact is one problem on its screen", () => {
  const m = cleanPage();
  for (const [t, y] of [["Sunday Walk", 130], ["Sunday Walk", 160], ["Sun 7 Jun", 190], ["7 June", 220]]) {
    m.texts.push({o: 1, r: [20, y, 300, 20], s: 15, w: 400, f: "", c: "", t});
  }
  assert.equal(scoreMeasurement(m, rules).findings.repeat.length, 0, "Host tables and boards repeat values on purpose");
  const {findings} = scoreMeasurement(m, rules, {app: "consumer"});
  assert.deepEqual(screenIssues(findings, 390, rules).map(i => [i.check, i.points, i.text, i.rects.length]), [
    ["repeat", 3, "“Sunday Walk” is shown 2 times; a name or place is shown once.", 2],
    ["repeat", 3, "“7 Jun” is shown 2 times; a date is shown once.", 2],
  ]);
  assert.deepEqual(findings.repeat.map(findingKey), ["Sunday Walk", "7 Jun"]);
});

test("brand-font findings are kit-wide work and carry no screen points", () => {
  const m = cleanPage();
  m.pieces.push({i: 3, n: "CatchText", p: 1, r: [20, 130, 300, 36], variant: "displayTitle"});
  m.texts.push({o: 3, r: [20, 130, 300, 36], s: 38, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "1,204"});
  m.texts.push({o: 3, r: [20, 170, 300, 36], s: 38, w: 760, f: "packages/catch_ui/Archivo", c: "", t: "19 of 26 in"});
  const {findings} = scoreMeasurement(m, rules);
  assert.deepEqual(screenIssues(findings, 390, rules), []);
  const kit = kitFindings(findings, rules);
  assert.deepEqual(kit.map(k => [k.key, k.count]), [["brandFont|displayTitle|38", 2]]);
  assert.match(kit[0].text, /displayTitle text at 38 pt is in the brand font; the brand font is for moment screens only\./u);
});

test("fit points follow rank.py: the primary width first, else the narrow one", () => {
  const cut = n => ({cut: Array.from({length: n}, (_, i) => ({kind: "cut", r: [0, i * 20, 100, 18], t: `t${i}`})), broken: [], errors: []});
  const a = fitIssues({primary: cut(2), primaryLabel: "390", narrow: cut(5), narrowLabel: "320"}, rules);
  assert.deepEqual(a.map(i => [i.variant, i.points]), [["390", 3]]);
  const b = fitIssues({primary: cut(0), primaryLabel: "390", narrow: cut(5), narrowLabel: "320"}, rules);
  assert.deepEqual(b.map(i => [i.variant, i.points]), [["320", 3]]);
  const c = fitIssues({primary: cut(9), primaryLabel: "390", narrow: null, narrowLabel: null}, rules);
  assert.equal(c[0].points, 4, "capped");
  const over = {cut: [], broken: [], errors: [{kind: "overflow", t: "A RenderFlex overflowed by 4 pixels on the right.", r: [0, 0, 10, 10]}]};
  const d = fitIssues({primary: cut(0), primaryLabel: "390", narrow: over, narrowLabel: "320"}, rules);
  assert.deepEqual(d.map(i => [i.check, i.points]), [["overflow", 2]]);
});

test("identical fit findings at the same place count once", () => {
  const x = {kind: "cut", r: [1, 2, 3, 4], t: "same"};
  assert.equal(dedupeFit({cut: [x, {...x}], broken: [], errors: []}).cut.length, 1);
});

test("the rules file matches its schema and the schema catches mistakes", () => {
  const {rules: r} = loadRules();
  assert.match(r.comment, /rulebook owns/u);
  const schema = rulesSchema();
  const bad = clone(r);
  bad.heights.button.allowed = "32";
  bad.spotlight.formatColors.push("#fff");
  bad.extra = true;
  delete bad.sections.gap;
  const errors = validateSchema(bad, schema);
  assert.ok(errors.some(e => e.includes("$.heights.button.allowed must be array")), errors.join("\n"));
  assert.ok(errors.some(e => e.includes("formatColors[6] must match")));
  assert.ok(errors.some(e => e.includes("$.extra is not allowed")));
  assert.ok(errors.some(e => e.includes("$.sections.gap is required")));
  assert.deepEqual(validateSchema(r, schema), []);
});

function rulesSchema() {
  return JSON.parse(fs.readFileSync(rulesSchemaPath, "utf8"));
}
