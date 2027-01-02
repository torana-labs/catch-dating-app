// The rule checks, ported from the design review prototype's score.py. Each
// check reads one screen's measurement (texts, boxes and kit pieces, as the
// probe writes them) and returns findings. Every threshold comes from the
// rules file (audit_rules.json); nothing here decides what is allowed.
import {firstScreenStyles, lookFindings} from "./looks.mjs";
import {repeatedFacts} from "./repeat.mjs";

/** Check ids in report order, with what each one asks. */
export const CHECKS = [
  ["size", "Text sizes come from the scale"],
  ["bar20", "The top bar title is the bar title size"],
  ["weight", "Text weights come from the allowed weights"],
  ["textPair", "A text's size and weight belong to one role"],
  ["corner", "Corners come from the allowed corner sizes (or a pill or circle)"],
  ["btnH", "Buttons are one of the allowed heights"],
  ["chipH", "Chips are the allowed height"],
  ["badgeH", "Badges are the allowed height"],
  ["outline", "Only controls carry an outline"],
  ["shadow", "Only floating pieces cast a shadow"],
  ["primary2", "One filled main button per block"],
  ["primaryScreen", "One filled main button on screen at once"],
  ["spot2", "One spotlight block on screen at once"],
  ["nest3", "Blocks nest at most once"],
  ["nestSame", "A tile does not sit in a tile of the same color"],
  ["nestBox", "Only the nested tile sits in a box"],
  ["header", "The page has a top bar"],
  ["brandFont", "The brand font appears only where the rules allow"],
  ["edge", "Sections start at the page edge inset"],
  ["gap", "Sections are the section gap apart"],
  ["badgeSentence", "Badges hold a short state, not a sentence"],
  ["looseRow", "Every row sits in a box"],
  ["repeat", "A name, date or place is shown once"],
  ["rowLook", "The rows of one list look alike"],
  ["switchers", "At most one switcher sits above the content"],
  ["styles", "The first screen uses few text styles"],
  ["boxEdge", "Text in a box starts on the box's inner edge"],
  ["controlSize", "A control has one size on a page"],
];
export const CHECK_IDS = CHECKS.map(([id]) => id);

/**
 * Indexes a measurement once: what someone can see, the pieces by id and their
 * children. What nothing paints, such as a copy that only keeps room free, is
 * left out.
 */
export function indexMeasurement(m) {
  const seen = list => (list ?? []).filter(x => !x.hid);
  const pieces = seen(m.pieces);
  const kids = new Map();
  for (const p of pieces) {
    if (!kids.has(p.p)) kids.set(p.p, []);
    kids.get(p.p).push(p);
  }
  return {...m, texts: seen(m.texts), boxes: seen(m.boxes), pieces, byId: new Map(pieces.map(p => [p.i, p])), kids};
}

/** The layer the app draws its messages in. It also wraps every page. */
const MESSAGE_LAYER = "CatchNoticeOverlay";

/**
 * Catch ancestors of piece `o`, innermost first (load.py chain). The message
 * layer is an ancestor only of the message right inside it: a page it wraps
 * lies under that layer and doesn't float.
 */
export function chain(d, o) {
  const out = [];
  while (o !== null && o !== undefined && o >= 0) {
    const p = d.byId.get(o);
    if (!p) break;
    if (p.n !== MESSAGE_LAYER || !out.length || out.at(-1).n === "CatchNotice") out.push(p);
    o = p.p;
  }
  return out;
}

/**
 * The sheet, dialog, menu or message that piece `o` stands in, or -1 on the
 * page itself. Each is read on its own, apart from what it covers.
 */
function layerOf(d, o, rules) {
  return chain(d, o).find(p => rules.pieces.layers.includes(p.n))?.i ?? -1;
}

/** Whether `o` is drawn as a gray bar while a page loads: nobody reads it. */
function isPlaceholder(d, o, rules) {
  return chain(d, o).some(p => rules.pieces.placeholders.includes(p.n));
}

function realChain(d, o, rules) {
  const skip = rules.pieces.ownerSkipSuffixes;
  return chain(d, o).filter(p => !skip.some(s => p.n.endsWith(s)));
}

/** The innermost `n` meaningful owners of piece `o`, joined (load.py owner). */
export function owner(d, o, rules, n = 1) {
  const names = realChain(d, o, rules).map(p => p.n);
  return names.length ? names.slice(0, n).join(" < ") : "(none)";
}

/** Where the sections of a page this wide start: `pageEdge` lists [from this width, this edge]. */
export const pageEdgeAt = (width, rules) => rules.sections.pageEdge.findLast(([from]) => width >= from)[1];

/** Python's round(x, digits): ties to even, so 29.5 and 30.5 both give 30. */
export function pyRound(x, digits = 0) {
  const f = 10 ** digits;
  const v = x * f;
  const r = Math.round(v);
  const tie = Math.abs(v - Math.trunc(v)) === 0.5;
  const out = tie ? (Math.trunc(v) % 2 === 0 ? Math.trunc(v) : Math.trunc(v) + Math.sign(v)) : r;
  return out / f;
}

function inside(a, b, t) {
  return a[0] >= b[0] - t && a[1] >= b[1] - t && a[0] + a[2] <= b[0] + b[2] + t && a[1] + a[3] <= b[1] + b[3] + t;
}

/**
 * Whether a rect shows on the first screen: it overlaps the viewport (the
 * fold), or it belongs to a floating piece such as a dock or tab bar, which
 * the app keeps on screen while the page scrolls. Full-page renders put those
 * at the bottom of the tall page.
 */
function onFirstScreen(d, r, ownerId, rules, {horizontal = false} = {}) {
  const floating = rules.pieces.floating;
  const floats = chain(d, ownerId).some(p => floating.includes(p.n));
  // The dock covers the foot of the page under it.
  const dock = floats ? null : d.pieces.find(p => p.n === rules.pieces.dock && p.r && p.r[2] === d.w && p.r[3] > 0);
  const vertical = r[1] < d.h - (dock?.r[3] ?? 0) && r[1] + r[3] > 0;
  const across = !horizontal || (r[0] < d.w && r[0] + r[2] > 0);
  if (vertical && across) return true;
  if (!across) return false;
  return floats;
}

const visible = color => Boolean(color) && !color.startsWith("00");

/** Whether a box paints something: a fill, a picture or an outline. */
const painted = b => visible(b.c) || (b.bs > 0 && visible(b.bc)) || Boolean(b.img) || Boolean(b.g);

/** Whether piece `p` floats: always, or in the form the rules name. */
function floats(p, rules) {
  return rules.pieces.floating.includes(p.n) ||
    rules.pieces.floatingWhen.some(w => w.piece === p.n && p[w.option] === w.is);
}

function counter(values) {
  const c = new Map();
  for (const v of values) c.set(v, (c.get(v) ?? 0) + 1);
  return c;
}

const f = (check, fields) => ({check, ...fields});

/**
 * Every check on one measurement of `app`. `copy` is the app's own wording,
 * from loadCopy(). Returns {findings, stats}.
 */
export function scoreMeasurement(measurement, rules, {id, app = "host", copy = new Set()} = {}) {
  const all = measurement.byId ? measurement : indexMeasurement(measurement);
  // While a page loads, its sample words and colors are drawn as gray bars.
  const read = list => list.filter(x => !isPlaceholder(all, x.o, rules));
  const d = {...all, texts: read(all.texts), boxes: read(all.boxes)};
  const W = d.w;
  const H = d.h;
  const out = Object.fromEntries(CHECK_IDS.map(id => [id, []]));
  const stats = {};

  // Rule 5: text sizes and weights.
  const sizes = rules.text.sizes;
  const weights = rules.text.weights;
  const pairs = new Set(rules.text.pairs);
  for (const t of d.texts) {
    if (t.s === null || t.s === undefined) continue;
    const ch = realChain(d, t.o, rules);
    const own = ch[0]?.n ?? "";
    if (rules.text.skipOwnersContaining.some(s => own.includes(s))) continue;
    const s = pyRound(t.s, 1);
    const v = ch[0]?.variant ?? null;
    // The bar title has its own size, which is not on the body scale.
    const bar = v === rules.text.barTitleVariant;
    const allowed = bar ? rules.text.barTitleSizes : rules.text.variantSizes[v] ?? sizes;
    if (!allowed.includes(s)) {
      const key = bar ? "bar20" : "size";
      out[key].push(f(key, {value: s, piece: own, variant: v, label: t.t, r: t.r}));
    }
    if (!weights.includes(t.w)) out.weight.push(f("weight", {value: t.w, piece: own, variant: v, label: t.t, r: t.r}));
    // Each is on its own scale, but no role has the two together.
    else if (allowed.includes(s) && !pairs.has(`${s}/${t.w}`)) {
      out.textPair.push(f("textPair", {value: `${s}/${t.w}`, piece: own, variant: v, label: t.t, r: t.r}));
    }
  }

  // Rule 9: corners.
  const corners = rules.corners;
  for (const b of d.boxes) {
    const r = b.rad;
    const side = Math.min(b.r[2], b.r[3]);
    if (r === null || r === undefined || r === -1 || side < corners.minSide) continue;
    if (r >= side / 2 - corners.pillTolerance) continue;
    const {small} = corners;
    if (side <= small.maxSide && pyRound(r, 1) === small.radius) continue;
    if (!corners.allowed.includes(pyRound(r, 1))) {
      out.corner.push(f("corner", {value: r, piece: owner(d, b.o, rules), r: b.r}));
    }
  }

  // Rule 7: button, chip and badge heights.
  const {button, chip, badge} = rules.heights;
  const chipSeen = new Set();
  for (const b of d.boxes) {
    if (b.k !== "bg") continue;
    const ch = realChain(d, b.o, rules);
    if (!ch.length) continue;
    const p = ch[0];
    const h = b.r[3];
    const w = b.r[2];
    // Words without a box have only a tap target, which nobody sees.
    if (p.n === button.piece && painted(b) && w >= button.minWidth && h >= button.minHeight && !button.allowed.includes(h)) {
      out.btnH.push(f("btnH", {value: h, piece: p.n, size: p.size ?? null, label: p.label ?? null, r: b.r}));
    }
    if (p.n === chip.piece && h >= chip.minHeight && w >= chip.minWidth &&
        (b.bs === 4 || (b.c ?? "").slice(0, 2) === "ff") && !chip.allowed.includes(h)) {
      // score.py keeps one chip finding per (height, size, label).
      const key = JSON.stringify([h, p.size ?? null, p.label ?? null]);
      if (!chipSeen.has(key)) {
        chipSeen.add(key);
        out.chipH.push(f("chipH", {value: h, piece: p.n, size: p.size ?? null, label: p.label ?? null, r: b.r}));
      }
    }
    if (p.n === badge.piece && h >= badge.minHeight && w >= badge.minWidth && !badge.allowed.includes(h)) {
      out.badgeH.push(f("badgeH", {value: h, piece: p.n, size: p.size ?? null, label: p.label ?? null, r: b.r}));
    }
  }

  // Rule 3: outlines on things that are not controls.
  const controls = rules.pieces.controls;
  for (const b of d.boxes) {
    if (b.bs === 4 && b.bw >= rules.outline.minBorderWidth && !["", "00"].includes((b.bc ?? "").slice(0, 2))) {
      const ns = realChain(d, b.o, rules).map(p => p.n);
      const drawn = [ns[0], chain(d, b.o)[0]?.n].some(n => rules.outline.drawn.includes(n));
      if (!drawn && !ns.slice(0, rules.outline.ancestorDepth).some(n => controls.includes(n))) {
        out.outline.push(f("outline", {piece: ns[0] ?? "(none)", value: b.bw, r: b.r}));
      }
    }
  }

  // Rule 1: shadows on things that do not float.
  for (const b of d.boxes) {
    if (!b.sh) continue;
    const up = realChain(d, b.o, rules);
    const ns = up.map(p => p.n);
    if (up.some(p => floats(p, rules))) continue;
    out.shadow.push(f("shadow", {piece: ns[0] ?? "(none)", r: b.r}));
  }

  // Rule 7: one primary per block, and per screen.
  const prim = rules.primary;
  const blocks = new Map();
  for (const p of d.pieces) {
    if (p.n === prim.piece && p.variant === prim.variant && p.r && p.r[3] > 0 && !isPlaceholder(d, p.p, rules)) {
      let blk = -1;
      for (const a of chain(d, p.p)) {
        if (prim.blocks.includes(a.n)) {
          blk = a.i;
          break;
        }
      }
      if (!blocks.has(blk)) blocks.set(blk, []);
      blocks.get(blk).push(p);
    }
  }
  const allp = [...blocks.values()].flat();
  stats.primaries = allp.length;
  stats.primVisible = allp.filter(p => onFirstScreen(d, p.r, p.i, rules)).length;
  for (const [blk, v] of blocks) {
    if (v.length > 1) {
      out.primary2.push(f("primary2", {
        piece: blk >= 0 ? d.byId.get(blk).n : "page",
        value: v.length,
        label: v.map(p => p.label ?? null).join(" | "),
        r: blk >= 0 ? d.byId.get(blk).r : null,
      }));
    }
  }
  const vis = allp.filter(p => onFirstScreen(d, p.r, p.i, rules, {horizontal: true}));
  const layerOfPrimary = new Map(vis.map(p => [p, layerOf(d, p.i, rules)]));
  for (const layer of out.primary2.length ? [] : new Set(layerOfPrimary.values())) {
    const beside = vis.filter(p => layerOfPrimary.get(p) === layer);
    if (beside.length < 2) continue;
    out.primaryScreen.push(f("primaryScreen", {piece: prim.piece, value: beside.length, label: beside.map(p => p.label ?? null).join(" | "), rects: beside.map(p => p.r)}));
  }

  // Rule 1: one spotlight per screen.
  const sp = rules.spotlight;
  let spots = d.boxes.filter(b => b.k === "bg" && (sp.formatColors.includes(b.c) || sp.inkColors.includes(b.c)) &&
    b.r[2] >= sp.minWidth && b.r[3] >= sp.minHeight && (b.rad ?? 0) >= sp.minRadius && b.r[2] < W - 2);
  spots = spots.filter(b => !chain(d, b.o).map(p => p.n).slice(0, sp.ancestorDepth).some(n => sp.excludeAncestors.includes(n)));
  stats.spots = spots.length;
  const visS = spots.filter(b => onFirstScreen(d, b.r, b.o, rules, {horizontal: true}));
  stats.spotsVisible = visS.length;
  if (visS.length > 1) {
    out.spot2.push(f("spot2", {piece: "(spotlight)", value: visS.length, label: visS.map(b => b.c).join(" "), rects: visS.map(b => b.r)}));
  }

  // Rule 2: nesting.
  const ne = rules.nesting;
  const tiles = d.boxes.filter(b => b.k === "bg" && (b.c ?? "").slice(0, 2) === "ff" && !ne.ignoreColors.includes(b.c) &&
    (b.rad ?? 0) >= ne.minRadius && b.r[2] >= ne.minWidth && b.r[3] >= ne.minHeight && b.r[2] < W - 2);
  for (const b of tiles) {
    const layer = layerOf(d, b.o, rules);
    const par = tiles.filter(a => a !== b && inside(b.r, a.r, ne.insideTolerance) && a.r[2] * a.r[3] > b.r[2] * b.r[3] &&
      layerOf(d, a.o, rules) === layer);
    if (par.length >= 2) out.nest3.push(f("nest3", {piece: owner(d, b.o, rules), value: b.c, r: b.r}));
    else if (par.length === 1 && par[0].c === b.c) out.nestSame.push(f("nestSame", {piece: owner(d, b.o, rules), value: b.c, r: b.r}));
    else if (par.length === 1 && !ne.nested.includes(b.c) && !chain(d, b.o).some(p => ne.controls.includes(p.n) ||
      ne.notices.includes(p.n) && !ne.tiles.includes(par[0].c))) {
      out.nestBox.push(f("nestBox", {piece: owner(d, b.o, rules), value: b.c, at: b.at ?? null, r: b.r}));
    }
  }

  // Rule 4: every page has a top bar, but for the messages the rule names.
  const hd = rules.header;
  const tb = d.pieces.filter(p => p.n === hd.topBar && p.r && p.r[3] > 0);
  const drawn = n => d.pieces.some(p => p.n === n && p.r && p.r[3] > 0);
  const bar = tb.length ? (tb[0].variant ?? null) : !drawn(hd.page) && drawn(hd.sheetTitle) ? "sheet" : "none";
  stats.bar = bar;
  if (bar === "none" && !(id in hd.expected)) out.header.push(f("header", {piece: "none", label: "none"}));

  // In the apps the rule names, the brand font only where the rules allow: on a screen whose top bar kind
  // is listed, or inside a listed piece (a preview of what guests see).
  const bf = rules.brandFont;
  if (bf.apps.includes(app) && !bf.allowedBars.includes(bar)) {
    for (const t of d.texts) {
      if (t.s === null || t.s === undefined || !(t.f ?? "").includes(bf.family)) continue;
      const ch = realChain(d, t.o, rules);
      const own = ch[0]?.n ?? "";
      if (rules.text.skipOwnersContaining.some(s => own.includes(s))) continue;
      if (chain(d, t.o).some(p => bf.allowedOwners.includes(p.n))) continue;
      const v = ch[0]?.variant ?? null;
      out.brandFont.push(f("brandFont", {value: pyRound(t.s, 1), piece: v ?? (own || "(none)"), owner: own, variant: v, label: t.t, r: t.r}));
    }
  }

  // Rule 9: page edge and section gaps.
  const se = rules.sections;
  const secs = d.pieces.filter(p => p.n === se.piece && p.r && p.r[3] > 0 && p.r[2] > W * se.minWidthShare);
  stats.edge = mostCommon(counter(secs.map(p => p.r[0])));
  // In a box a section starts on the box's inner edge.
  const inBox = p => {
    const box = chain(d, p.p).find(q => q.n === se.box && q.r);
    return Boolean(box) && p.r[0] === box.r[0] + se.boxPadding;
  };
  const pageEdge = pageEdgeAt(W, rules);
  for (const [x, n] of counter(secs.filter(p => p.r[0] !== pageEdge && !inBox(p)).map(p => p.r[0]))) {
    out.edge.push(f("edge", {piece: se.piece, value: x, count: n, r: secs.find(p => p.r[0] === x).r}));
  }
  const byParent = new Map();
  for (const p of secs) {
    // A scope around a section draws nothing: the section stands where it does.
    let parent = p.p;
    while (se.through.includes(d.byId.get(parent)?.n)) parent = d.byId.get(parent).p;
    if (!byParent.has(parent)) byParent.set(parent, []);
    byParent.get(parent).push(p);
  }
  const gaps = [];
  // A page also has parts that are no section, such as a photo, a line of text
  // or a button. The space is then measured to that part. What a section holds
  // may reach over its edge, as the room around a small button does.
  const shown = [
    ...all.texts,
    // The fade at the save bar runs from side to side over the page under it.
    ...all.boxes.filter(b => painted(b) && b.r[2] < W),
    ...d.pieces.filter(p => p.r && !rules.pieces.ownerSkipSuffixes.some(s => p.n.endsWith(s))).map(p => ({r: p.r, o: p.i, piece: true})),
  ].filter(x => x.r[2] > 0 && x.r[3] > 0 && !chain(d, x.o).some(p => floats(p, rules) && !rules.pieces.layers.includes(p.n)));
  for (const [parent, v] of byParent) {
    // Boxes that belong together stand closer: in a stack, or as the parts of
    // one section.
    const around = chain(d, parent);
    const grouped = around.find(p => !rules.pieces.ownerSkipSuffixes.some(s => p.n.endsWith(s)))?.n === se.group || around.some(p => p.n === se.piece);
    const right = [se.gap, ...(W >= se.wideFrom ? [se.wideGap] : []), ...(grouped ? [se.groupGap] : [])];
    const held = (o, piece) => chain(d, o).slice(piece ? 1 : 0).some(p => p.n === se.piece && !around.includes(p));
    v.sort((a, b) => a.r[1] - b.r[1]);
    for (let i = 0; i + 1 < v.length; i++) {
      const end = v[i].r[1] + v[i].r[3];
      const [x, start, w] = v[i + 1].r;
      const layer = layerOf(d, v[i].i, rules);
      const between = shown.filter(({r, o, piece}) => r[1] >= end && r[1] + r[3] <= start && r[0] < x + w && r[0] + r[2] > x &&
        layerOf(d, o, rules) === layer && !held(o, piece)).map(({r}) => r);
      const top = Math.min(start, ...between.map(r => r[1]));
      const bottom = Math.max(end, ...between.map(r => r[1] + r[3]));
      const spaces = between.length ? [[end, top - end], [bottom, start - bottom]] : [[end, start - end]];
      gaps.push(...spaces.map(([, g]) => g));
      const wrong = spaces.find(([, g]) => !right.some(r => Math.abs(g - r) <= se.tolerance));
      if (wrong) out.gap.push(f("gap", {piece: se.piece, value: wrong[1], r: [x, wrong[0], w, Math.max(1, wrong[1])]}));
    }
  }
  stats.gaps = gaps;

  // Rule 11: badges holding sentences, and lists inside tiles.
  const bs = rules.badgeSentence;
  for (const p of d.pieces) {
    if (p.n === bs.piece && p.label && p.label.split(/\s+/u).filter(Boolean).length >= bs.minWords && p.r && p.r[3] > 0 &&
        !isPlaceholder(d, p.i, rules)) {
      out.badgeSentence.push(f("badgeSentence", {piece: p.n, label: p.label, r: p.r}));
    }
  }
  const has = (p, names) => {
    const stack = [p];
    while (stack.length) {
      const q = stack.pop();
      if (names.includes(q.n)) return true;
      stack.push(...(d.kids.get(q.i) ?? []));
    }
    return false;
  };
  // Every group of rows sits in a box; a row on its own boxes itself.
  const lr = rules.looseRow;
  for (const row of d.pieces.filter(p => p.n === lr.row && p.r && p.r[3] > 0)) {
    if (chain(d, row.p).some(a => lr.boxes.includes(a.n)) || has(row, lr.boxes)) continue;
    out.looseRow.push(f("looseRow", {piece: lr.row, label: row.title ?? null, r: row.r}));
  }
  stats.metricTiles = d.pieces.filter(p => p.n === rules.textMix.metricTile && p.r && p.r[3] > 0).length;

  // Rule 2: a name, date or place once, in the apps the rule names.
  if (rules.repeat.apps.includes(app)) out.repeat.push(...repeatedFacts(d, rules, copy).map(x => f("repeat", x)));

  // The looks: rows of a list, switchers, text styles, box edges, control sizes.
  const helpers = {chain, layerOf, onFirstScreen, painted, pyRound};
  Object.assign(out, lookFindings(d, rules, helpers));

  // Text mix on the first screen.
  const tm = rules.textMix;
  const tx = d.texts.filter(t => t.r[1] < H && t.r[1] + t.r[3] > 0 && t.s !== null && t.s !== undefined &&
    !rules.text.skipOwnersContaining.some(s => owner(d, t.o, rules).includes(s)));
  stats.styles = firstScreenStyles(d, rules, helpers).size;
  stats.runs = tx.length;
  stats.smallGrey = tx.filter(t => tm.greyColors.includes(t.c) && t.s <= tm.smallMaxSize).length;
  stats.grey = tx.filter(t => tm.greyColors.includes(t.c)).length;
  stats.small = tx.filter(t => t.s <= tm.smallMaxSize).length;
  const skip = rules.pieces.ownerSkipSuffixes;
  stats.pieces = Object.fromEntries(counter(d.pieces.map(p => p.n).filter(n => !skip.some(s => n.endsWith(s)))));
  return {findings: out, stats};
}

/** Counter.most_common(1)[0][0]: the first value seen among the most common. */
function mostCommon(c) {
  let best = null;
  let n = 0;
  for (const [k, v] of c) {
    if (v > n) {
      best = k;
      n = v;
    }
  }
  return best;
}

/** The short key the summary groups a finding by (score.py's x[:2]). */
export function findingKey(x) {
  switch (x.check) {
    case "size":
    case "bar20":
    case "weight":
    case "textPair":
    case "corner":
      return `${x.value} · ${x.piece}`;
    case "btnH":
    case "chipH":
    case "badgeH":
      return `${x.value} · ${x.size ?? "default"} size`;
    case "outline":
    case "shadow":
    case "nest3":
    case "nestSame":
      return x.piece;
    case "nestBox":
      return x.at ?? x.piece;
    case "header":
      return "no top bar";
    case "brandFont":
      return `${x.value} · ${x.piece}`;
    case "edge":
    case "gap":
      return String(x.value);
    case "primary2":
      return x.piece;
    case "rowLook":
      return `${x.value} looks in one list`;
    case "switchers":
      return `${x.value} above the content`;
    case "styles":
      return `${x.value} styles`;
    case "boxEdge":
    case "controlSize":
      return `${x.value} · ${x.piece}`;
    default:
      return x.label ?? String(x.value ?? x.piece);
  }
}
