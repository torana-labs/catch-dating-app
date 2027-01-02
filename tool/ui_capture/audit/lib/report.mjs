// Turns a run directory's measurements into report.json: every screen with
// its findings per width, its own problems and points, the kit-wide
// findings listed once, and per-check summary tables.
import fs from "node:fs";
import path from "node:path";
import {CHECKS, CHECK_IDS, findingKey, scoreMeasurement} from "./score.mjs";
import {missingError, unexpectedError} from "./error_state.mjs";
import {loadCopy} from "./repeat.mjs";
import {samePictures} from "./same_pictures.mjs";
import {dedupeFit, fitIssues, kitFindings, screenIssues} from "./rank.mjs";

export const REPORT_SCHEMA_VERSION = 1;

const readJson = file => JSON.parse(fs.readFileSync(file, "utf8"));

/** One screen's variants from disk, scored. Missing files count as failures. */
export function scoreScreen(entry, runDir, rules, {app, copy} = {}) {
  const dir = path.join(runDir, "screens", entry.id);
  const variants = [];
  const failures = [];
  for (const label of entry.variants ?? []) {
    const file = path.join(dir, `${label}.json`);
    if (!fs.existsSync(file)) {
      failures.push({id: entry.id, variant: label, reason: "not rendered (the Flutter test did not finish)"});
      continue;
    }
    const m = readJson(file);
    const fitFile = path.join(dir, `${label}.fit.json`);
    const fit = dedupeFit(fs.existsSync(fitFile) ? readJson(fitFile) : {});
    const png = fs.existsSync(path.join(dir, `${label}.png`)) ? `screens/${entry.id}/${label}.png` : null;
    if (m.threw) failures.push({id: entry.id, variant: label, reason: m.threw});
    if (m.cutOff) failures.push({id: entry.id, variant: label, reason: "opens a dialog, sheet or page that its picture leaves out (set includeOverlays)"});
    // Anything else thrown while drawing leaves a hole in the picture.
    const broke = fit.errors.find(e => e.kind !== "overflow");
    if (broke && !m.threw) failures.push({id: entry.id, variant: label, reason: `stopped drawing a part: ${broke.t}`});
    const error = unexpectedError(entry.id, m, rules) ?? missingError(entry.id, m, rules);
    if (error) failures.push({id: entry.id, variant: label, reason: error});
    const known = rules.errorState.known[entry.id];
    if (known) for (const x of failures) if (x.variant === label) x.reason += ` (known: ${known})`;
    // Heights and gaps grow with the text, and the rules are for normal text. A
    // capture that draws large text is there to show what does not fit.
    const scored = m.texts && !m.largeText ? scoreMeasurement(m, rules, {id: entry.id, app, copy}) : {findings: Object.fromEntries(CHECK_IDS.map(k => [k, []])), stats: {}};
    variants.push({
      label,
      w: m.w,
      fold: m.fold ?? m.h,
      pageH: m.pageH ?? m.h,
      passes: m.passes ?? [],
      fullPageStop: m.fullPageStop ?? null,
      threw: m.threw ?? null,
      png,
      largeText: m.largeText === true,
      byCheck: scored.findings,
      findings: Object.values(scored.findings).flat(),
      fit,
      stats: scored.stats,
    });
  }
  const primary = variants.find(v => v.label === "wide") ?? variants[0] ?? null;
  const narrow = variants.find(v => v !== primary) ?? null;
  const issues = [];
  let kit = [];
  if (primary) {
    for (const i of screenIssues(primary.byCheck, primary.w, rules)) issues.push({...i, src: "screen", variant: primary.label});
    for (const i of fitIssues({primary: primary.fit, primaryLabel: primary.label, narrow: narrow?.fit, narrowLabel: narrow?.label}, rules)) {
      issues.push({...i, src: "fit"});
    }
    kit = kitFindings(primary.byCheck, rules);
  }
  for (const v of variants) delete v.byCheck;
  return {
    screen: {
      id: entry.id,
      kind: entry.kind,
      routeIds: entry.routeIds ?? [],
      device: entry.device ?? null,
      primary: primary?.label ?? null,
      variants,
      issues,
      kit: kit.map(({key, text, count}) => ({key, text, count})),
      score: issues.reduce((n, i) => n + i.points, 0),
      failed: failures.length > 0,
    },
    kit,
    failures,
  };
}

/** What does not fit on `variants`, in numbers. */
function fitTotals(variants) {
  const fit = {cut: 0, broken: 0, overflow: 0, errors: 0, screens: 0};
  for (const v of variants) {
    const overflow = v.fit.errors.filter(e => e.kind === "overflow").length;
    fit.cut += v.fit.cut.length;
    fit.broken += v.fit.broken.length;
    fit.overflow += overflow;
    fit.errors += v.fit.errors.length - overflow;
    if (v.fit.cut.length || v.fit.broken.length || v.fit.errors.length) fit.screens += 1;
  }
  return fit;
}

/** Per-check rows for one variant label across screens. */
export function summarize(screens, label) {
  const withVariant = screens.map(s => s.variants.find(v => v.label === label)).filter(Boolean);
  const rows = CHECKS.map(([check, title]) => {
    let breaks = 0;
    let n = 0;
    const mostly = new Map();
    for (const v of withVariant) {
      const xs = v.findings.filter(x => x.check === check);
      breaks += xs.length;
      if (xs.length) n += 1;
      for (const x of xs) {
        const key = findingKey(x).slice(0, 120);
        mostly.set(key, (mostly.get(key) ?? 0) + 1);
      }
    }
    return {check, title, breaks, screens: n, mostly: [...mostly].sort((a, b) => b[1] - a[1]).slice(0, 5)};
  });
  const count = values => [...values.reduce((m, k) => m.set(k, (m.get(k) ?? 0) + 1), new Map())].sort((a, b) => b[1] - a[1]);
  const stats = {
    bars: count(withVariant.map(v => String(v.stats.bar ?? "unknown"))),
    edges: count(withVariant.filter(v => v.stats.edge !== null && v.stats.edge !== undefined).map(v => String(v.stats.edge))),
    gaps: count(withVariant.flatMap(v => (v.stats.gaps ?? []).filter(g => g >= 0 && g <= 80)).map(String)),
    spotsVisible: count(withVariant.map(v => String(v.stats.spotsVisible ?? 0))),
    primVisible: count(withVariant.map(v => String(v.stats.primVisible ?? 0))),
    fullPage: {
      taller: withVariant.filter(v => v.pageH > v.fold).length,
      stopped: count(withVariant.filter(v => v.fullPageStop).map(v => v.fullPageStop)),
    },
  };
  return {
    label,
    screens: withVariant.length,
    checks: rows,
    fit: fitTotals(withVariant.filter(v => !v.largeText)),
    // Counted apart: these were hidden while such captures drew normal text.
    largeTextFit: fitTotals(withVariant.filter(v => v.largeText)),
    stats,
  };
}

/** report.json for a run directory. */
export function buildReport({runDir, rules, rulesInfo, app, appName = app, runId, options, coverage}) {
  const catalog = readJson(path.join(runDir, "catalog.json"));
  const entries = catalog.entries ?? [];
  const screens = [];
  const failures = [];
  const kitWide = new Map();
  const copy = loadCopy(rules);
  for (const entry of entries) {
    if (entry.kind === "unknown") {
      failures.push({id: entry.id, variant: null, reason: `not in the catalog: ${entry.error ?? ""}`.trim()});
      continue;
    }
    if (entry.kind === "fragment") continue;
    const {screen, kit, failures: f} = scoreScreen(entry, runDir, rules, {app, copy});
    screens.push(screen);
    failures.push(...f);
    for (const k of kit) {
      const row = kitWide.get(k.key) ?? {key: k.key, check: k.check, piece: k.piece, value: k.value, text: k.text, screens: [], findings: 0};
      row.screens.push(screen.id);
      row.findings += k.count;
      kitWide.set(k.key, row);
    }
  }
  // Phone widths widest first, then wide entries.
  const labels = [...new Set(screens.flatMap(s => s.variants.map(v => v.label)))]
    .sort((a, b) => (a === "wide") - (b === "wide") || Number(b) - Number(a));
  const top = [...screens].sort((a, b) => b.score - a.score || a.id.localeCompare(b.id)).filter(s => s.score > 0).slice(0, 20)
    .map(s => ({id: s.id, score: s.score, issues: s.issues.length}));
  return {
    schemaVersion: REPORT_SCHEMA_VERSION,
    tool: "tool/ui_capture/audit/run.mjs",
    app,
    appName,
    runId,
    createdAt: new Date().toISOString(),
    options: {...options, textScale: catalog.textScale, pixelRatio: catalog.pixelRatio, fullPage: catalog.fullPage, maxHeight: catalog.maxHeight, wideMinWidth: catalog.wideMinWidth, phones: catalog.phones, platform: catalog.platform ?? "iOS"},
    rules: rulesInfo,
    catalog: {
      entries: entries.length,
      phone: entries.filter(e => e.kind === "phone").length,
      wide: entries.filter(e => e.kind === "wide").length,
      fragmentsSkipped: entries.filter(e => e.kind === "fragment").map(e => e.id),
      unknown: entries.filter(e => e.kind === "unknown").map(e => e.id),
    },
    totals: {
      screens: screens.length,
      renders: screens.reduce((n, s) => n + s.variants.length, 0),
      failures: failures.length,
      screensWithOwnProblems: screens.filter(s => s.issues.some(i => i.src === "screen")).length,
      screensWithFitProblems: screens.filter(s => s.issues.some(i => i.src === "fit")).length,
      clean: screens.filter(s => s.score === 0 && !s.failed).length,
      points: screens.reduce((n, s) => n + s.score, 0),
    },
    summary: labels.map(label => summarize(screens, label)),
    kitWide: [...kitWide.values()].sort((a, b) => b.screens.length - a.screens.length || a.key.localeCompare(b.key)),
    top,
    samePictures: samePictures(screens, runDir, rules),
    failures,
    coverage,
    screens,
    baseline: null,
  };
}
