// The checks for what used to be left to the eye: rows of one list that look
// different, switchers stacked above the content, too many text styles on the
// first screen, a box whose text starts off the box edge, and one control in
// two sizes on a page (points 1, 3, 4 and 10 of a finished screen in
// docs/ui_rules.md). They read the same measurement as score.mjs, and every
// limit and piece name comes from the rules file.

const shows = p => p.r && p.r[2] > 0 && p.r[3] > 0;
const middle = r => r[0] + r[2] / 2;

/**
 * Findings of the look checks on an indexed measurement, by check id.
 * `helpers` are score.mjs's own readers: chain, layerOf, onFirstScreen,
 * painted and pyRound.
 */
export function lookFindings(d, rules, helpers) {
  return {
    rowLook: rowLooks(d, rules, helpers),
    switchers: stackedSwitchers(d, rules, helpers),
    styles: tooManyStyles(d, rules, helpers),
    boxEdge: boxEdges(d, rules, helpers),
    controlSize: controlSizes(d, rules, helpers),
  };
}

const named = (list, names) => list.some(p => names.includes(p.n));

/** A text someone can see, outside avatars. */
function visibleTexts(d, rules, {chain}) {
  return d.texts.filter(t => t.s !== null && t.s !== undefined && t.r[2] > 0 && t.r[3] > 0 &&
    !chain(d, t.o).some(p => rules.text.skipOwnersContaining.some(s => p.n.includes(s))));
}

/**
 * One list, one row look. A row's look is where its title starts, the title's
 * size and the row's density. Weight is left out: bold marks unread or current.
 * An outlined input is a field, not a row. The list may close with one
 * one-line row that acts on the whole list, such as "See all" or "Add a step".
 */
function rowLooks(d, rules, helpers) {
  const R = rules.rowLook;
  const {chain} = helpers;
  const lists = new Map();
  for (const row of d.pieces.filter(p => R.rows.includes(p.n) && shows(p))) {
    const above = chain(d, row.p);
    if (named(above, R.rows)) continue;
    const list = above.find(p => R.lists.includes(p.n));
    if (!list) continue;
    if (!lists.has(list.i)) lists.set(list.i, []);
    lists.get(list.i).push({row, texts: [], boxed: false});
  }
  const byRow = new Map([...lists.values()].flat().map(x => [x.row.i, x]));
  const owner = o => chain(d, o).map(p => byRow.get(p.i)).find(Boolean);
  for (const t of visibleTexts(d, rules, helpers)) owner(t.o)?.texts.push(t);
  for (const p of d.pieces) if (R.boxed.includes(p.n) && shows(p)) (owner(p.i) ?? {}).boxed = true;

  const out = [];
  for (const [id, all] of lists) {
    const rows = all.filter(x => !x.boxed && x.texts.length).map(x => {
      const title = (x.row.title ?? "").toLowerCase();
      const first = [...x.texts].sort((a, b) => a.r[1] - b.r[1] || a.r[0] - b.r[0])[0];
      const t = (title && x.texts.find(y => y.t.toLowerCase().startsWith(title.slice(0, 50)))) || first;
      return {
        r: x.row.r,
        lines: new Set(x.texts.filter(y => Math.abs(y.r[0] - t.r[0]) <= R.startTolerance).map(y => y.r[1])).size,
        taps: x.row.onTap === "on",
        start: t.r[0] - x.row.r[0],
        size: helpers.pyRound(t.s, 1),
        density: x.row.density ?? null,
        label: t.t,
      };
    }).sort((a, b) => a.r[1] - b.r[1]);
    let looks = groupLooks(rows, R.startTolerance);
    const last = rows.at(-1);
    if (looks.length === 2 && rows.length > R.closingRowAfter && last.taps && last.lines === 1 &&
        looks.some(g => g.length === 1 && g[0] === last)) looks = [rows.slice(0, -1)];
    if (looks.length < 2) continue;
    out.push({
      check: "rowLook",
      piece: d.byId.get(id).n,
      value: looks.length,
      label: looks.map(g => g[0].label).join(" | "),
      looks: looks.map(([g]) => ({start: g.start, size: g.size, density: g.density})),
      r: d.byId.get(id).r,
      rects: looks.map(g => g[0].r),
    });
  }
  return out;
}

function groupLooks(rows, tolerance) {
  const groups = [];
  for (const x of rows) {
    const g = groups.find(([y]) => Math.abs(y.start - x.start) <= tolerance && y.size === x.size && (y.density === x.density || !y.density || !x.density));
    if (g) g.push(x);
    else groups.push([x]);
  }
  return groups;
}

/**
 * Tabs, a segmented control or pick-one chips, more than one of them above the
 * first row of content. One that answers a question on a form, in a field, under
 * its own heading or right under a field label, is not a switcher.
 */
function stackedSwitchers(d, rules, {chain, layerOf, onFirstScreen}) {
  const R = rules.switchers;
  const answers = o => chain(d, o).some(p => R.fields.includes(p.n) || (p.n === R.section && p.title));
  const found = [];
  for (const p of d.pieces) if (R.pieces.includes(p.n) && shows(p) && !answers(p.p)) found.push({r: p.r, i: p.i});
  const groups = new Map();
  for (const p of d.pieces) {
    if (p.n !== R.chip || !shows(p) || p.onTap !== "on" || p.selected === undefined || answers(p.p)) continue;
    if (!groups.has(p.p)) groups.set(p.p, []);
    groups.get(p.p).push(p);
  }
  for (const chips of groups.values()) {
    if (chips.length < 2 || chips.filter(p => p.selected === "true").length !== 1) continue;
    const x = Math.min(...chips.map(p => p.r[0]));
    const y = Math.min(...chips.map(p => p.r[1]));
    found.push({i: chips[0].i, r: [x, y, Math.max(...chips.map(p => p.r[0] + p.r[2])) - x, Math.max(...chips.map(p => p.r[1] + p.r[3])) - y]});
  }
  const labels = d.pieces.filter(p => p.n === "CatchText" && R.labels.includes(p.variant) && shows(p)).map(p => p.r);
  const asked = r => labels.some(l => Math.abs(l[0] - r[0]) <= 1 && r[1] >= l[1] + l[3] && r[1] - l[1] - l[3] <= R.labelGap);
  const out = [];
  for (const layer of new Set(found.map(x => layerOf(d, x.i, rules)))) {
    const top = Math.min(Infinity, ...d.pieces
      .filter(p => R.content.includes(p.n) && shows(p) && layerOf(d, p.i, rules) === layer).map(p => p.r[1]));
    const above = found.filter(x => layerOf(d, x.i, rules) === layer && x.r[1] < top && !asked(x.r) && onFirstScreen(d, x.r, x.i, rules))
      .sort((a, b) => a.r[1] - b.r[1]);
    if (above.length > R.max) out.push({check: "switchers", piece: "(switcher)", value: above.length, rects: above.map(x => x.r)});
  }
  return out;
}

/** The text styles (size and weight) on the first screen, dock and tab bar too. */
export function firstScreenStyles(d, rules, helpers) {
  const {layerOf, onFirstScreen, pyRound} = helpers;
  const texts = visibleTexts(d, rules, helpers).filter(t => onFirstScreen(d, t.r, t.o, rules, {horizontal: true}));
  // A sheet or dialog is read on its own, apart from the page it covers.
  const layered = texts.filter(t => layerOf(d, t.o, rules) !== -1);
  const styles = new Map();
  for (const t of layered.length ? layered : texts) {
    const key = `${pyRound(t.s, 1)}/${t.w}`;
    if (!styles.has(key)) styles.set(key, t);
  }
  return styles;
}

function tooManyStyles(d, rules, helpers) {
  const styles = firstScreenStyles(d, rules, helpers);
  if (styles.size <= rules.styles.max) return [];
  return [{
    check: "styles",
    piece: "(first screen)",
    value: styles.size,
    label: [...styles.keys()].sort((a, b) => parseFloat(b) - parseFloat(a) || a.localeCompare(b)).join(" "),
    rects: [...styles.values()].map(t => t.r),
  }];
}

/**
 * Everything in a box as wide as the page starts on the box's inner edge. What
 * starts it is the leftmost text, fill, outline or listed piece: a line that
 * leads with an avatar starts where the avatar does. The probe leaves icons
 * out, so a box that leads with one shows its text further in: `iconFrom` is
 * the nearest that can be, and from there on nothing is judged. A box is read
 * with what stands in its own sheet or page, never with what lies behind it.
 */
function boxEdges(d, rules, {chain, layerOf, painted}) {
  const R = rules.boxEdge;
  // A phone's margin: what stands inside a wide page's boxes is not judged.
  const page = rules.sections.pageEdge[0][1];
  const skip = [...R.skipPieces, ...rules.pieces.controls];
  const over = [...rules.pieces.floating.filter(n => !rules.pieces.layers.includes(n)), ...R.skipPieces];
  // A tag laid over a card's picture is part of the picture.
  const tag = o => named(chain(d, o), R.tags.pieces) && named(chain(d, o), R.tags.inside);
  const boxes = d.boxes.filter(b => b.k === "bg" && (b.c ?? "").startsWith("ff") && b.c !== R.pageColor &&
    b.r[0] === page && b.r[2] === d.w - 2 * page && b.r[3] >= R.minHeight && b.rad >= R.minRadius &&
    !named(chain(d, b.o), skip));
  const parts = [
    ...d.texts.map(t => ({r: t.r, o: t.o, label: t.t})),
    ...d.boxes.filter(painted).map(b => ({r: b.r, o: b.o, label: d.byId.get(b.o)?.n ?? "a box"})),
    ...d.pieces.filter(p => R.leads.includes(p.n)).map(p => ({r: p.r, o: p.i, label: p.n})),
  ].filter(x => x.r && x.r[2] > 0 && x.r[3] > 0 && !named(chain(d, x.o), over) && !tag(x.o));
  const out = [];
  for (const b of boxes) {
    const [x, y, w, h] = b.r;
    const layer = layerOf(d, b.o, rules);
    const inner = parts.filter(({r, o}) => r[0] >= x && r[0] + r[2] <= x + w && r[1] >= y && r[1] + r[3] <= y + h &&
      r[2] < w - 2 && (Math.abs(r[0] - R.edge) <= R.tolerance || Math.abs(middle(r) - middle(b.r)) > R.tolerance) &&
      layerOf(d, o, rules) === layer);
    if (!inner.length) continue;
    const first = inner.reduce((a, q) => (q.r[0] < a.r[0] ? q : a));
    const start = first.r[0];
    if (Math.abs(start - R.edge) <= R.tolerance || start >= R.iconFrom) continue;
    out.push({check: "boxEdge", piece: d.byId.get(b.o)?.n ?? "(none)", value: start, label: first.label, r: b.r});
  }
  return out;
}

/**
 * One size per control on a page: the painted heights of each listed piece. A
 * main and a quiet button are different controls, so `by` names the option
 * that tells them apart.
 */
function controlSizes(d, rules, {chain, painted}) {
  const out = [];
  for (const control of rules.controlSize) {
    const kinds = new Map();
    for (const p of d.pieces) {
      if (p.n !== control.piece || !shows(p) || named(chain(d, p.p), control.notInside)) continue;
      const drawn = d.boxes.filter(b => b.o === p.i && b.k === "bg" && b.r[3] >= control.minHeight && painted(b)).map(b => b.r[3]);
      if (!drawn.length) continue;
      const kind = p[control.by] ?? "";
      if (!kinds.has(kind)) kinds.set(kind, new Map());
      const heights = kinds.get(kind);
      const h = Math.max(...drawn);
      if (!heights.has(h)) heights.set(h, p);
    }
    for (const [kind, heights] of kinds) {
      if (heights.size < 2) continue;
      const shown = [...heights].sort((a, b) => b[0] - a[0]);
      out.push({
        check: "controlSize",
        piece: control.piece,
        variant: kind || null,
        value: shown.map(([h]) => h).join(" and "),
        label: shown.map(([, p]) => p.label ?? "").filter(Boolean).join(" | ") || null,
        rects: shown.map(([, p]) => p.r),
      });
    }
  }
  return out;
}
