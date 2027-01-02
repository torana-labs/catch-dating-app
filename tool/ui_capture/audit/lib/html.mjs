// The static report page. Everything it needs is in the one file: the report
// data is embedded, images are relative paths inside the run directory, and
// nothing loads from the network, so it opens straight from disk.

/** JSON that is safe inside a <script> element. */
export function embedJson(value) {
  return JSON.stringify(value).replace(/</gu, "\\u003c").replace(/[\u2028\u2029]/gu, c => (c === "\u2028" ? "\\u2028" : "\\u2029"));
}

const escapeHtml = s => String(s).replace(/[&<>"]/gu, c => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"})[c]);

/** The report page for `report`. `baselineImages` maps a screen to its earlier PNGs. */
export function renderHtml(report, {baselineImages = {}} = {}) {
  const title = `${report.appName ?? report.app} UI audit · ${report.runId}`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHtml(title)}</title>
<style>
:root{--bg:#FFFFFF;--ink:#141114;--muted:#5A5450;--tile:#F3F3F1;--line:rgba(20,17,20,.12);--ok-bg:#DDF3E6;--ok-ink:#17603C;--bad-bg:#FBDDE6;--bad-ink:#8A1F45;--wait-bg:#FBEDC2;--wait-ink:#6B4A00;--fit:#E0245E;--rule:#2F6BD8;
--body:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif;--mono:ui-monospace,SFMono-Regular,Menlo,monospace}
@media (prefers-color-scheme:dark){:root{color-scheme:dark;--bg:#141114;--ink:#F5F3F0;--muted:#A9A19C;--tile:#231E23;--line:rgba(255,255,255,.16);--ok-bg:#173A29;--ok-ink:#9FE0BC;--bad-bg:#47182A;--bad-ink:#F5A9C2;--wait-bg:#40330C;--wait-ink:#F2D27A}}
*{box-sizing:border-box}
html,body{margin:0}
body{background:var(--bg);color:var(--ink);font-family:var(--body);font-size:15px;line-height:22px;overflow-wrap:anywhere}
.wrap{max-width:1500px;margin:0 auto;padding:32px 20px 80px;display:flex;flex-direction:column;gap:32px}
h1,h2{margin:0;font-weight:760;letter-spacing:-.02em;text-wrap:balance}
h1{font-size:36px;line-height:40px}
h2{font-size:24px;line-height:30px}
h3{margin:0 0 8px;font-size:15px;line-height:20px}
p{margin:0}
.lead{max-width:72ch;color:var(--muted)}
header{display:flex;flex-direction:column;gap:10px}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,160px),1fr));gap:12px}
.stat{background:var(--tile);border-radius:20px;padding:16px;display:flex;flex-direction:column;gap:4px}
.stat b{font-size:32px;line-height:36px;font-variant-numeric:tabular-nums}
.stat span{color:var(--muted);font-size:13px;line-height:18px}
section{display:flex;flex-direction:column;gap:14px;min-width:0}
.cols{display:grid;gap:20px;grid-template-columns:repeat(auto-fit,minmax(min(100%,440px),1fr))}
.cols>*{min-width:0}
table{border-collapse:collapse;width:100%;font-size:14px;line-height:20px;table-layout:auto}
th,td{text-align:left;padding:8px 10px;border-bottom:1px solid var(--line);vertical-align:top;overflow-wrap:anywhere}
th{color:var(--muted);font-weight:600;font-size:13px}
td.n,th.n{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}
code{font:12px/18px var(--mono)}
.bar{position:sticky;top:0;z-index:5;background:var(--bg);padding:10px 0;border-bottom:1px solid var(--line);display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.chip{min-height:36px;padding:0 14px;border-radius:999px;border:1px solid var(--line);background:transparent;color:var(--ink);font:600 14px var(--body);cursor:pointer}
.chip[aria-pressed="true"]{background:var(--ink);color:var(--bg);border-color:var(--ink)}
.bar input{min-height:36px;border-radius:10px;border:1px solid var(--line);background:transparent;color:var(--ink);font:400 15px var(--body);padding:0 12px;flex:1 1 180px;min-width:0;max-width:320px}
.bar .label{font:600 13px var(--body);color:var(--muted)}
:focus-visible{outline:2px solid var(--ink);outline-offset:2px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,340px),1fr));gap:16px}
.card{background:var(--tile);border-radius:20px;padding:14px;display:flex;flex-direction:column;gap:10px;min-width:0}
.card h3{margin:0;font:700 15px/20px var(--body)}
.card-head{display:flex;flex-direction:column;gap:6px}
.badges{display:flex;gap:6px;flex-wrap:wrap}
.badge{min-height:22px;padding:0 9px;border-radius:999px;font:700 12px/22px var(--body);background:var(--bg);color:var(--muted)}
.badge.bad{background:var(--bad-bg);color:var(--bad-ink)}.badge.ok{background:var(--ok-bg);color:var(--ok-ink)}.badge.wait{background:var(--wait-bg);color:var(--wait-ink)}.badge.pts{background:var(--ink);color:var(--bg)}
.scroll{max-height:560px;overflow-y:auto;border-radius:14px}
.shot{position:relative;display:block;width:100%;border:0;padding:0;background:var(--bg);border-radius:14px;overflow:hidden;cursor:zoom-in;color:inherit}
.shot img{display:block;width:100%;height:auto}
.fold{position:absolute;left:0;right:0;border-top:2px dashed #E0457B;pointer-events:none}
.fold i{position:absolute;right:6px;top:3px;font:700 11px/16px var(--body);font-style:normal;color:#fff;background:#E0457B;border-radius:999px;padding:0 7px}
.mark{position:absolute;border:2px solid var(--rule);border-radius:3px;background:rgba(47,107,216,.10);pointer-events:none}
.mark.fit{border-color:var(--fit);background:rgba(224,36,94,.12)}
.issues{margin:0;padding-left:18px;font-size:13px;line-height:19px;display:grid;gap:3px}
.issues .quiet{color:var(--muted)}
.none{border-radius:14px;background:var(--bg);color:var(--muted);padding:20px 16px;font-size:14px;min-height:120px;display:flex;align-items:center;justify-content:center;text-align:center}
.legend{display:flex;gap:14px;flex-wrap:wrap;font-size:13px;color:var(--muted)}
.legend span::before{content:"";display:inline-block;width:12px;height:12px;border:2px solid var(--rule);border-radius:3px;margin-right:6px;vertical-align:-2px}
.legend span.fit::before{border-color:var(--fit)}
.legend span.lfold::before{border:0;border-top:2px dashed #E0457B;height:0;width:16px;vertical-align:3px}
details summary{cursor:pointer;color:var(--muted)}
.linkish{all:unset;cursor:pointer;text-decoration:underline;text-underline-offset:2px}
.linkish:focus-visible{outline:2px solid currentColor;outline-offset:2px}
.up{color:var(--ok-ink)}.down{color:var(--bad-ink)}
dialog{border:0;padding:0;background:var(--bg);color:var(--ink);width:min(96vw,1600px);max-width:none;height:94vh;max-height:none;border-radius:20px}
dialog::backdrop{background:rgba(20,17,20,.6)}
.dlg{display:flex;flex-direction:column;height:100%}
.dlg-head{display:flex;gap:10px;align-items:center;justify-content:space-between;flex-wrap:wrap;padding:12px 16px;border-bottom:1px solid var(--line)}
.dlg-head h3{margin:0;font:700 16px/22px var(--body)}
.dlg-head div{display:flex;gap:8px;flex-wrap:wrap}
.btn{min-height:40px;padding:0 14px;border-radius:10px;border:1px solid var(--line);background:transparent;color:var(--ink);font:600 14px var(--body);cursor:pointer}
.dlg-body{flex:1;overflow:auto;padding:16px;display:flex;gap:20px;flex-wrap:wrap;align-items:flex-start;justify-content:safe center;align-content:flex-start}
.dlg-body figure{margin:0;display:flex;flex-direction:column;gap:8px;max-width:100%;min-width:0}
.dlg-body figcaption{font:600 13px/18px var(--body);color:var(--muted)}
.dlg-body .shot{cursor:default}
.panel{flex:1 1 100%;display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,260px),1fr));gap:14px 28px;font-size:13px;line-height:19px;padding-bottom:10px;border-bottom:1px solid var(--line)}
.panel h4{margin:0 0 4px;font-size:13px}
.panel ul{margin:0;padding-left:18px;display:grid;gap:3px}
@media (max-width:560px){h1{font-size:28px;line-height:32px}.wrap{padding:20px 14px 60px}th,td{padding:6px 6px}}
</style>
</head>
<body>
<div class="wrap">
<header>
<h1 id="title"></h1>
<p class="lead" id="lead"></p>
</header>
<div class="stats" id="stats"></div>
<section id="baseline" hidden></section>
<section id="checks" aria-labelledby="checks-h"></section>
<section id="kit" aria-labelledby="kit-h"></section>
<section id="top" aria-labelledby="top-h"></section>
<section id="screens-sec" aria-labelledby="screens-h">
<h2 id="screens-h">Screens</h2>
<div class="legend"><span class="fit">Text cut off, a word broken, or a layout overflow</span><span>A rule finding with a position</span><span class="lfold">Where the first screen ends</span></div>
<div class="bar" id="bar" role="group" aria-label="Filters"></div>
<div class="grid" id="grid"></div>
</section>
<section id="coverage" aria-labelledby="coverage-h"></section>
<section id="failures" aria-labelledby="failures-h"></section>
<section id="method" aria-labelledby="method-h"></section>
</div>
<dialog id="dlg" aria-labelledby="dlg-title">
<div class="dlg">
<div class="dlg-head"><h3 id="dlg-title"></h3><div><button class="btn" id="prev" type="button">Previous</button><button class="btn" id="next" type="button">Next</button><button class="btn" id="close" type="button">Close</button></div></div>
<div class="dlg-body" id="dlg-body"></div>
</div>
</dialog>
<script type="application/json" id="report-data">${embedJson(report)}</script>
<script type="application/json" id="baseline-images">${embedJson(baselineImages)}</script>
<script>
${CLIENT_SCRIPT}
</script>
</body>
</html>
`;
}

const CLIENT_SCRIPT = String.raw`
const R = JSON.parse(document.getElementById("report-data").textContent);
const BASE_IMG = JSON.parse(document.getElementById("baseline-images").textContent);
const el = (tag, attrs = {}, ...kids) => {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (v === undefined || v === null) continue;
    if (k === "class") n.className = v; else if (k === "text") n.textContent = v; else n.setAttribute(k, v);
  }
  for (const k of kids) if (k !== null && k !== undefined && k !== false) n.append(k);
  return n;
};
const labels = R.summary.map(s => s.label);
const summaryOf = label => R.summary.find(s => s.label === label);
const primaryLabel = labels.includes("390") ? "390" : labels[0];
const state = {width: primaryLabel, sort: "worst", q: "", only: false, label: primaryLabel};
let visible = [];
let openIndex = -1;
const byId = new Map(R.screens.map(s => [s.id, s]));
const plural = (n, one, many) => n + " " + (n === 1 ? one : many);

document.getElementById("title").textContent = (R.appName || R.app) + " UI audit";
document.getElementById("lead").textContent = "Run " + R.runId + ", " + new Date(R.createdAt).toLocaleString() + ". Every capture in the catalog rendered with the measuring probe, light theme, text scale " + R.options.textScale + ", phones at " + (R.options.phones || []).map(p => p[0] + "×" + p[1]).join(" and ") + ", wide entries at their own size" + (R.options.fullPage ? ", full page" : "") + ". Rules file " + R.rules.path + " (version " + R.rules.version + ", " + R.rules.sha256.slice(0, 10) + ").";

function stats() {
  const t = R.totals, c = R.coverage ? R.coverage.totals : null;
  const box = document.getElementById("stats");
  const add = (v, s) => box.append(el("div", {class: "stat"}, el("b", {text: String(v)}), el("span", {text: s})));
  add(t.screens, "screens rendered, " + t.renders + " renders in all");
  add(t.failures, "renders failed");
  add(t.screensWithOwnProblems, "screens break a layout rule of their own");
  add(t.screensWithFitProblems, "screens have text that does not fit, or overflow");
  add(R.kitWide.length, "kit-wide findings, each listed once");
  add(t.clean + " of " + t.screens, "screens have no problem of their own");
  if (c) add(c.uncapturedScreens, (R.appName || R.app) + " routes with no capture (not counting redirects and aliases)");
  if (R.baseline) {
    const d = R.baseline.points.after - R.baseline.points.before;
    add((d > 0 ? "+" : "") + d, "points since run " + R.baseline.baseRunId + " (" + R.baseline.points.before + " to " + R.baseline.points.after + ")");
  }
}

function table(heads, rows, numeric = []) {
  const t = el("table"), tr = el("tr");
  heads.forEach((h, i) => tr.append(el("th", {scope: "col", class: numeric.includes(i) ? "n" : null, text: h})));
  t.append(el("thead", {}, tr));
  const tb = el("tbody");
  for (const r of rows) {
    const row = el("tr");
    r.forEach((v, i) => row.append(el("td", {class: numeric.includes(i) ? "n" : null}, v instanceof Node ? v : document.createTextNode(v === null || v === undefined ? "" : String(v)))));
    tb.append(row);
  }
  t.append(tb);
  return t;
}
const screenLink = id => { const b = el("button", {class: "linkish", type: "button", text: id}); b.onclick = () => openById(id); return b; };

function renderBaseline() {
  const b = R.baseline;
  if (!b) return;
  const sec = document.getElementById("baseline");
  sec.hidden = false;
  sec.append(el("h2", {text: "Since run " + b.baseRunId}));
  sec.append(el("p", {class: "lead", text: (b.limited ? "Both runs share " + b.comparedScreens + " screens; only those are compared. " : "") + "Points went from " + b.points.before + " to " + b.points.after + ". " + plural(b.screens.improved.length, "screen improved", "screens improved") + ", " + plural(b.screens.regressed.length, "regressed", "regressed") + ", " + b.screens.new.length + " new, " + b.screens.removed.length + " removed, " + b.screens.unchanged + " unchanged."}));
  const cols = el("div", {class: "cols"});
  const fmt = x => x ? x.breaks + " on " + plural(x.screens, "screen", "screens") : "none";
  cols.append(el("div", {}, el("h3", {text: "Checks that changed"}), b.checks.length ? table(["Width", "Check", "Before", "After", ""], b.checks.map(c => [c.variant, c.check, fmt(c.before), fmt(c.after), el("span", {class: c.status === "improved" || c.status === "gone" ? "up" : "down", text: c.status})])) : el("p", {class: "lead", text: "No check changed."})));
  const list = (title, rows) => el("div", {}, el("h3", {text: title + " (" + rows.length + ")"}), rows.length ? table(["Screen", "Points", "Fixed", "New findings"], rows.map(r => [byId.has(r.id) ? screenLink(r.id) : r.id, r.before + " to " + r.after, r.fixed.length, r.added.length]), [1, 2, 3]) : el("p", {class: "lead", text: "None."}));
  cols.append(list("Screens that improved", b.screens.improved));
  cols.append(list("Screens that regressed", b.screens.regressed));
  if (b.screens.changed.length) cols.append(list("Same points, different findings", b.screens.changed));
  if (b.screens.new.length || b.screens.removed.length) cols.append(el("div", {}, el("h3", {text: "New and removed screens"}), table(["Screen", "Change", "Points"], [...b.screens.new.map(r => [screenLink(r.id), "new", r.score]), ...b.screens.removed.map(r => [r.id, "removed", r.score])])));
  if (b.kit.length) cols.append(el("div", {}, el("h3", {text: "Kit-wide findings that changed"}), table(["Finding", "Screens before", "Screens after"], b.kit.map(k => [k.text, k.before ?? 0, k.after ?? 0]), [1, 2])));
  sec.append(cols);
}

function renderChecks() {
  const sec = document.getElementById("checks");
  sec.append(el("h2", {id: "checks-h", text: "Checks"}));
  sec.append(el("p", {class: "lead", text: "Breaks are single findings; screens are how many screens have at least one. Mostly lists the commonest values or pieces. Choose the width the table counts."}));
  const chips = el("div", {class: "bar", role: "group", "aria-label": "Width for the check table"});
  const holder = el("div");
  const draw = () => {
    holder.replaceChildren();
    const s = summaryOf(state.label);
    const rows = s.checks.map(c => [el("code", {text: c.check}), c.title, c.breaks, c.screens, c.mostly.map(m => m[0] + " (" + m[1] + ")").join("; ")]);
    for (const [name, title, fit] of [
      ["fit", "Text is not cut off, no word breaks across lines, no layout overflow", s.fit],
      ["fitLargeText", "The same, on the captures that draw large text", s.largeTextFit],
    ]) rows.push([el("code", {text: name}), title, fit.cut + fit.broken + fit.overflow, fit.screens, "cut off " + fit.cut + "; broken words " + fit.broken + "; overflows " + fit.overflow + "; other errors " + fit.errors]);
    holder.append(el("p", {class: "lead", text: plural(s.screens, "screen", "screens") + " at " + (s.label === "wide" ? "their own wide size" : s.label + " wide") + ". " + plural(s.stats.fullPage.taller, "page was", "pages were") + " taller than one screen and rendered in full."}));
    holder.append(table(["Check", "What it asks", "Breaks", "Screens", "Mostly"], rows, [2, 3]));
    const st = s.stats;
    const line = (name, pairs) => el("p", {class: "lead"}, el("b", {text: name + ": "}), document.createTextNode(pairs.slice(0, 12).map(p => p[0] + " (" + p[1] + ")").join(", ") || "none"));
    holder.append(el("details", {}, el("summary", {text: "Measurements behind the checks"}), line("Top bar kinds", st.bars), line("Section edge", st.edges), line("Section gaps", st.gaps), line("Spotlights on the first screen", st.spotsVisible), line("Filled main buttons on the first screen", st.primVisible), line("Full page stopped early", st.fullPage.stopped)));
  };
  for (const l of labels) {
    const c = el("button", {class: "chip", type: "button", "aria-pressed": String(state.label === l), text: l === "wide" ? "Wide" : l + " wide"});
    c.onclick = () => { state.label = l; for (const x of chips.children) x.setAttribute("aria-pressed", String(x === c)); draw(); };
    chips.append(c);
  }
  sec.append(chips, holder);
  draw();
}

function renderKit() {
  const sec = document.getElementById("kit");
  sec.append(el("h2", {id: "kit-h", text: "Kit-wide findings"}));
  sec.append(el("p", {class: "lead", text: "The same kit piece does the same thing wherever it is used, so each is listed once with the screens it shows on. One kit fix clears it everywhere; these carry no points."}));
  if (!R.kitWide.length) { sec.append(el("p", {class: "lead", text: "None."})); return; }
  sec.append(table(["Finding", "Check", "Screens"], R.kitWide.map(k => {
    const d = el("details", {}, el("summary", {text: String(k.screens.length)}));
    const ul = el("ul", {class: "issues"});
    k.screens.forEach(id => ul.append(el("li", {}, screenLink(id))));
    d.append(ul);
    return [k.text, el("code", {text: k.check}), d];
  })));
}

function renderTop() {
  const sec = document.getElementById("top");
  sec.append(el("h2", {id: "top-h", text: "Most problems"}));
  sec.append(el("p", {class: "lead", text: "Points add up a screen's own rule breaks, its text that does not fit and its layout overflows. Kit-wide findings are left out. Use the points to sort, not as a grade."}));
  const ol = el("ol", {class: "issues"});
  for (const t of R.top) ol.append(el("li", {}, screenLink(t.id), document.createTextNode(" · " + plural(t.score, "point", "points") + " · " + plural(t.issues, "problem", "problems"))));
  sec.append(R.top.length ? ol : el("p", {class: "lead", text: "No screen has a problem of its own."}));
}

function bar() {
  const b = document.getElementById("bar");
  b.append(el("span", {class: "label", text: "Image at"}));
  for (const l of labels) {
    const c = el("button", {class: "chip", type: "button", "data-width": l, text: l === "wide" ? "Wide" : l + " wide"});
    c.onclick = () => { state.width = l; render(); };
    b.append(c);
  }
  const w = el("button", {class: "chip", type: "button", id: "sort", text: "Most problems first"});
  w.onclick = () => { state.sort = state.sort === "worst" ? "catalog" : "worst"; render(); };
  const o = el("button", {class: "chip", type: "button", id: "only", text: "Only screens with problems"});
  o.onclick = () => { state.only = !state.only; render(); };
  const q = el("input", {type: "search", placeholder: "Find a screen or route", "aria-label": "Find a screen or route"});
  q.oninput = () => { state.q = q.value; render(); };
  b.append(w, o, q);
}

const variantOf = (s, label) => s.variants.find(v => v.label === label) || s.variants.find(v => v.label === s.primary) || s.variants[0];
const fitCount = v => v ? v.fit.cut.length + v.fit.broken.length + v.fit.errors.filter(e => e.kind === "overflow").length : 0;

function marksFor(s, v) {
  const out = [];
  for (const x of v.fit.cut) out.push({r: x.r, fit: true, t: "Cut off: " + x.t});
  for (const x of v.fit.broken) out.push({r: x.r, fit: true, t: "Word broken across lines: " + x.word});
  for (const x of v.fit.errors) if (x.r) out.push({r: x.r, fit: true, t: x.t});
  for (const x of v.findings) for (const r of (x.rects || (x.r ? [x.r] : []))) if (r) out.push({r, fit: false, t: x.check + ": " + (x.piece || "") + " " + (x.value ?? "") + (x.label ? " (" + x.label + ")" : "")});
  return out;
}

function shot(s, v, {zoom = true, src = null, marks = true} = {}) {
  const box = el(zoom ? "button" : "span", {class: "shot", type: zoom ? "button" : null, "aria-label": zoom ? "Compare " + s.id + " at every width" : null});
  if (!(src || v.png)) return el("div", {class: "none", text: v.threw ? "The render failed: " + v.threw : "No image was written."});
  box.append(el("img", {src: src || v.png, alt: s.id + " at " + v.label, loading: "lazy"}));
  if (v.pageH > v.fold) box.append(el("span", {class: "fold", style: "top:" + (v.fold / v.pageH * 100).toFixed(3) + "%"}, el("i", {text: "first screen ends"})));
  if (marks) for (const m of marksFor(s, v)) {
    const [x, y, w, h] = m.r;
    box.append(el("span", {class: "mark" + (m.fit ? " fit" : ""), title: m.t, style: "left:" + ((x - 2) / v.w * 100).toFixed(3) + "%;top:" + ((y - 2) / v.pageH * 100).toFixed(3) + "%;width:" + ((w + 4) / v.w * 100).toFixed(3) + "%;height:" + ((h + 4) / v.pageH * 100).toFixed(3) + "%"}));
  }
  return box;
}

function render() {
  for (const c of document.querySelectorAll("[data-width]")) c.setAttribute("aria-pressed", String(c.dataset.width === state.width));
  document.getElementById("sort").setAttribute("aria-pressed", String(state.sort === "worst"));
  document.getElementById("only").setAttribute("aria-pressed", String(state.only));
  const q = state.q.trim().toLowerCase();
  visible = R.screens.filter(s => (!state.only || s.score > 0 || s.failed) && (!q || (s.id + " " + s.routeIds.join(" ")).toLowerCase().includes(q)));
  if (state.sort === "worst") visible = [...visible].sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));
  const grid = document.getElementById("grid");
  grid.replaceChildren();
  if (!visible.length) { grid.append(el("p", {class: "lead", text: "No screens match."})); return; }
  visible.forEach((s, i) => grid.append(card(s, i)));
}

function card(s, i) {
  const v = variantOf(s, state.width);
  const c = el("article", {class: "card"});
  const badges = el("div", {class: "badges"});
  if (s.score) badges.append(el("span", {class: "badge pts", text: plural(s.score, "point", "points")}));
  if (s.failed) badges.append(el("span", {class: "badge bad", text: "Render failed"}));
  const fc = fitCount(v);
  if (fc) badges.append(el("span", {class: "badge bad", text: fc + " fit at " + v.label}));
  if (v && v.pageH > v.fold) badges.append(el("span", {class: "badge", text: "Full page " + v.pageH}));
  if (s.kind === "wide") badges.append(el("span", {class: "badge", text: "Wide " + s.device.w + "×" + s.device.h}));
  if (!s.score && !s.failed) badges.append(el("span", {class: "badge ok", text: "No problems of its own"}));
  c.append(el("div", {class: "card-head"}, el("h3", {text: s.id}), badges));
  if (v) {
    const sh = shot(s, v);
    if (sh.tagName === "BUTTON") sh.onclick = () => openAt(i);
    c.append(el("div", {class: "scroll"}, sh));
  }
  const ul = el("ul", {class: "issues"});
  for (const x of s.issues) ul.append(el("li", {text: x.text + " (" + plural(x.points, "point", "points") + ")"}));
  if (s.kit.length) ul.append(el("li", {class: "quiet", text: plural(s.kit.length, "kit-wide finding", "kit-wide findings") + " also show here."}));
  if (ul.children.length) c.append(ul);
  c.append(el("p", {class: "lead", style: "font-size:13px;line-height:18px"}, document.createTextNode("Routes: " + (s.routeIds.join(", ") || "none"))));
  return c;
}

const dlg = document.getElementById("dlg");
function openById(id) {
  state.q = ""; state.only = false;
  document.querySelector("#bar input").value = "";
  render();
  const i = visible.findIndex(s => s.id === id);
  if (i >= 0) openAt(i);
}
function openAt(i) {
  openIndex = (i + visible.length) % visible.length;
  const s = visible[openIndex];
  document.getElementById("dlg-title").textContent = s.id + (s.score ? " · " + plural(s.score, "point", "points") : "");
  const body = document.getElementById("dlg-body");
  body.replaceChildren();
  const panel = el("div", {class: "panel"});
  const list = (title, items, quiet) => { if (!items.length) return; const ul = el("ul"); items.forEach(t => ul.append(el("li", {text: t}))); panel.append(el("div", quiet ? {style: "opacity:.75"} : {}, el("h4", {text: title}), ul)); };
  list("This screen's own problems", s.issues.filter(x => x.src === "screen").map(x => x.text + " (" + plural(x.points, "point", "points") + ")"));
  list("Text that does not fit, and overflows", s.issues.filter(x => x.src === "fit").map(x => x.text + " (" + plural(x.points, "point", "points") + ")"));
  const fitLines = [];
  for (const v of s.variants) {
    for (const x of v.fit.cut) fitLines.push(v.label + ": cut off after " + x.lines + " line(s): " + x.t);
    for (const x of v.fit.broken) fitLines.push(v.label + ": “" + x.word + "” broken across lines in: " + x.t);
    for (const x of v.fit.errors) fitLines.push(v.label + ": " + x.t);
  }
  list("Every fit finding", fitLines);
  list("From the kit, the same on every screen", s.kit.map(k => k.text + (k.count > 1 ? " (" + k.count + " here)" : "")), true);
  const notes = [];
  for (const v of s.variants) {
    if (v.threw) notes.push(v.label + ": the render failed: " + v.threw);
    if (v.fullPageStop) notes.push(v.label + ": full page stopped early: " + v.fullPageStop);
  }
  if (R.baseline && BASE_IMG[s.id]) notes.push("Before images come from run " + R.baseline.baseRunId + ".");
  list("Notes", notes, true);
  if (!panel.children.length) panel.append(el("p", {text: "No problems measured on this screen."}));
  body.append(panel);
  const before = BASE_IMG[s.id] || {};
  for (const v of s.variants) {
    const fig = el("figure", {style: "width:" + Math.min(v.w, 1600) + "px"});
    fig.append(el("figcaption", {text: (v.label === "wide" ? "Own size " + v.w + "×" + v.fold : v.label + " wide") + (v.pageH > v.fold ? ", full page " + v.pageH + " tall" : "")}));
    fig.append(shot(s, v, {zoom: false}));
    body.append(fig);
    if (before[v.label]) {
      const bf = el("figure", {style: "width:" + Math.min(v.w, 1600) + "px"});
      bf.append(el("figcaption", {text: "Before, " + (v.label === "wide" ? "own size" : v.label + " wide")}));
      bf.append(el("span", {class: "shot"}, el("img", {src: before[v.label], alt: s.id + " before, at " + v.label, loading: "lazy"})));
      body.append(bf);
    }
  }
  if (!dlg.open) dlg.showModal();
  body.scrollTop = 0;
}
document.getElementById("close").onclick = () => dlg.close();
document.getElementById("prev").onclick = () => openAt(openIndex - 1);
document.getElementById("next").onclick = () => openAt(openIndex + 1);
dlg.addEventListener("click", e => { if (e.target === dlg) dlg.close(); });
dlg.addEventListener("keydown", e => { if (e.key === "ArrowLeft") openAt(openIndex - 1); if (e.key === "ArrowRight") openAt(openIndex + 1); });

function renderCoverage() {
  const sec = document.getElementById("coverage");
  sec.append(el("h2", {id: "coverage-h", text: "Coverage"}));
  const c = R.coverage;
  if (!c) { sec.append(el("p", {class: "lead", text: "Coverage was not computed for this run."})); return; }
  const t = c.totals;
  sec.append(el("p", {class: "lead", text: "The " + (R.appName || R.app) + " router mounts " + t.routes + " routes. " + t.captured + " have at least one capture in either catalog half; " + t.covered + " redirect to, or draw the same screen as, a captured route; " + t.uncaptured + " have none (" + t.uncapturedScreens + " of them are screens, not redirects or aliases). Of the captured routes, " + t.missingEmpty + " have no empty state capture, " + t.missingError + " no error state and " + t.missingLoading + " no loading state; " + t.allStates + " have all three. A state capture is recognized by its id: " + Object.entries(c.statePatterns).map(([k, v]) => k + " /" + v + "/").join(", ") + "."}));
  const cols = el("div", {class: "cols"});
  const un = c.routes.filter(r => !r.captures.length && !r.coveredBy);
  cols.append(el("div", {}, el("h3", {text: "Routes with no capture (" + un.length + ")"}), table(["Route", "Path", "Policy"], un.map(r => [el("code", {text: r.id}), r.path, r.policy + (r.redirect ? ", redirect" : "") + (r.canonicalRouteId ? " to " + r.canonicalRouteId : "")]))));
  const covered = c.routes.filter(r => r.coveredBy);
  cols.append(el("div", {}, el("h3", {text: "Routes another route's captures cover (" + covered.length + ")"}), table(["Route", "Path", "Captured as"], covered.map(r => [el("code", {text: r.id}), r.path + (r.redirect ? ", redirect" : ""), el("code", {text: r.coveredBy})]))));
  const cap = c.routes.filter(r => r.captures.length);
  const yes = list => list.length ? String(list.length) : "no";
  cols.append(el("div", {}, el("h3", {text: "States per captured route (" + cap.length + ")"}), table(["Route", "Captures", "Empty", "Error", "Loading"], cap.map(r => [el("code", {text: r.id}), r.captures.length + (r.otherCatalog.length ? " (" + r.otherCatalog.length + " in the other half)" : ""), yes(r.states.empty), yes(r.states.error), yes(r.states.loading)]), [1, 2, 3, 4])));
  sec.append(cols);
}

function renderFailures() {
  const sec = document.getElementById("failures");
  sec.append(el("h2", {id: "failures-h", text: "Failures and skipped entries"}));
  if (R.failures.length) sec.append(table(["Capture", "Width", "Why"], R.failures.map(f => [f.id, f.variant || "", f.reason])));
  else sec.append(el("p", {class: "lead", text: "Every render finished."}));
  if (R.catalog.fragmentsSkipped.length) sec.append(el("p", {class: "lead", text: plural(R.catalog.fragmentsSkipped.length, "fragment entry was", "fragment entries were") + " skipped: each cuts one widget out of a screen another entry already renders (" + R.catalog.fragmentsSkipped.join(", ") + ")."}));
}

function renderMethod() {
  const sec = document.getElementById("method");
  sec.append(el("h2", {id: "method-h", text: "How this was measured"}));
  const items = [
    "Each capture renders in a widget test with the measuring probe, which records every text run, painted box and Catch kit piece with its options and position, then the Node side scores them against " + R.rules.path + ".",
    "Full page: the first pass renders one screen. If the page's main vertical scroll view has more to show, the screen renders again that much taller (up to four times, capped at " + R.options.maxHeight + " points), so lazy lists build every row and every row is measured and drawn. Sticky bars stay at the top and bottom docks and tab bars sit at the bottom of the tall page, where the app anchors them. The dashed line marks where the first screen ends.",
    "Limits: a scroll view with a fixed height (a sheet, a box of set size) does not grow with the screen; the audit then keeps the one-screen render and notes it. Layouts that fill the screen (centered empty states, maps) are only taller when the page also scrolls. Horizontal rails are not unrolled. Checks that ask what is on screen at once count the first screen plus anything inside a floating piece.",
    "Kit-wide findings come from the rules file's ranking.kit list; a screen's own problems from ranking.screen. Fit findings: text cut off by its line limit, a word broken across lines, and layout overflow errors, at each width.",
  ];
  const ul = el("ul", {class: "issues"});
  items.forEach(t => ul.append(el("li", {text: t})));
  sec.append(ul);
}

stats();
renderBaseline();
renderChecks();
renderKit();
renderTop();
bar();
render();
renderCoverage();
renderFailures();
renderMethod();
`;
