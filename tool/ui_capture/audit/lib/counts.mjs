// The count that only goes down. audit_counts.json keeps, per app and page,
// how many findings each check has today, so a page can't get worse while
// another gets better. A page is the first route a capture names. A full run
// that finds more of any check on any page fails. One that finds fewer passes
// and says so: pull requests land side by side, and if each had to write its
// own number the file would conflict in nearly every one. The lower numbers
// are written now and then with --counts lower. A higher one is never written
// by this tool: whoever needs it edits the file, where the pull request shows
// it. `all` adds the pages up and lists every check, also the ones at 0.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {CHECK_IDS} from "./score.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
export const defaultCountsPath = path.resolve(here, "../audit_counts.json");

/** A run with every capture at double text size has its own file: it asks only what doesn't fit. */
export const LARGE_TEXT = 2;
export const largeTextCountsPath = path.resolve(here, "../audit_counts_large_text.json");

/** What a counted run draws. Any other run measures something else. */
export const COUNTED_PHONE = "390x812";
const COUNTED_LABELS = ["390", "wide"];

const FIT_IDS = ["cut", "broken", "overflow"];
/** A capture that draws large text has its own number for what doesn't fit. */
const atLargeText = id => `${id}LargeText`;

/**
 * The counted ids: every check, what doesn't fit, groups of captures with one
 * picture, and captures that failed.
 */
export const COUNT_IDS = [...CHECK_IDS, ...FIT_IDS, ...FIT_IDS.map(atLargeText), "samePicture", "failures"];

const LARGE_TEXT_IDS = [...FIT_IDS.map(atLargeText), "failures"];

/** The ids a run with this text size is held to. */
export const countedIds = textScale => (textScale === LARGE_TEXT ? LARGE_TEXT_IDS : COUNT_IDS);

/** Where a capture that names no route is counted. */
const NO_PAGE = "none";

/** The page a capture is counted on. */
const pageOf = screen => screen?.routeIds?.[0] ?? NO_PAGE;

/** How many findings of each kind a report has: all together, and per page with their screens. */
export function countReport(report) {
  const large = report.options?.textScale === LARGE_TEXT;
  const all = Object.fromEntries(countedIds(report.options?.textScale).map(id => [id, 0]));
  const pages = {};
  const screens = {};
  const byId = new Map(report.screens.map(s => [s.id, s]));
  const add = (id, screen, n, at) => {
    if (!n || !(id in all)) return;
    const page = pageOf(byId.get(screen));
    all[id] += n;
    (pages[page] ??= {})[id] = (pages[page][id] ?? 0) + n;
    const on = ((screens[page] ??= {})[id] ??= {});
    const name = at ? `${screen} at ${at}` : screen;
    on[name] = (on[name] ?? 0) + n;
  };
  for (const s of report.screens) {
    // A capture that draws large text by itself would be at four times here.
    for (const v of s.variants.filter(v => COUNTED_LABELS.includes(v.label) && !(large && v.largeText))) {
      for (const x of v.findings) add(x.check, s.id, 1, x.at);
      const fit = {cut: v.fit.cut, broken: v.fit.broken, overflow: v.fit.errors.filter(e => e.kind === "overflow")};
      for (const id of FIT_IDS) add(large || v.largeText ? atLargeText(id) : id, s.id, fit[id].length);
    }
  }
  for (const g of report.samePictures ?? []) if (COUNTED_LABELS.includes(g.variant)) add("samePicture", g.ids[0], 1);
  for (const f of report.failures) add("failures", f.id, f.variant === null || COUNTED_LABELS.includes(f.variant) ? 1 : 0);
  return {all, pages, screens, ids: Object.keys(all)};
}

/** Why a run can't be held against the counts, or null when it can. */
export function whyNotCounted(report, {os = process.platform} = {}) {
  const o = report.options;
  if (o.ids) return "it drew only some captures (--ids)";
  if (![1, LARGE_TEXT].includes(o.textScale)) return `it drew at text scale ${o.textScale}`;
  if (o.fullPage === false) return "it drew one screen of each page (--no-full-page)";
  if ((o.platform ?? "iOS") !== "iOS") return `it drew as ${o.platform}`;
  if (!(o.phones ?? []).some(([w, h]) => `${w}x${h}` === COUNTED_PHONE)) return `it did not draw at ${COUNTED_PHONE}`;
  // A Mac draws with its own system font, so its text breaks elsewhere.
  if (os !== "linux") return "the counts are taken on Linux, where CI draws, and text breaks differently here";
  return null;
}

/**
 * The report's counts against the kept ones: `up` fails the run, and so does
 * `unknown`, a check with no kept number yet. `down` only gets a line.
 */
export function compareCounts(kept, counted) {
  const up = [];
  const down = [];
  const known = kept?.all ?? {};
  const {ids} = counted;
  const unknown = ids.filter(id => !(id in known)).map(id => ({id, now: counted.all[id]}));
  for (const page of [...new Set([...Object.keys(kept?.pages ?? {}), ...Object.keys(counted.pages)])].sort()) {
    for (const id of ids.filter(id => id in known)) {
      const now = counted.pages[page]?.[id] ?? 0;
      const before = kept.pages[page]?.[id] ?? 0;
      if (now > before) up.push({page, id, before, now, screens: counted.screens[page][id]});
      else if (now < before) down.push({page, id, before, now});
    }
  }
  const gone = Object.keys(known).filter(id => !ids.includes(id));
  return {up, down, unknown, gone, passed: !up.length && !unknown.length && !gone.length};
}

/** The kept counts with every lower number and every new check taken over, never a higher number. */
export function loweredCounts(kept, counted) {
  const known = kept?.all ?? {};
  const pages = {};
  for (const page of Object.keys(counted.pages).sort()) {
    const entries = counted.ids
      .map(id => [id, Math.min(counted.pages[page][id] ?? 0, id in known ? kept.pages[page]?.[id] ?? 0 : Infinity)])
      .filter(([, n]) => n);
    if (entries.length) pages[page] = Object.fromEntries(entries);
  }
  return {all: totals(pages, counted.ids), pages};
}

/** What the pages add up to, per check. */
export const totals = (pages, ids = COUNT_IDS) => Object.fromEntries(ids.map(id => [id, Object.values(pages).reduce((n, p) => n + (p[id] ?? 0), 0)]));

export function readCounts(file = defaultCountsPath) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

export function writeCounts(all, file = defaultCountsPath) {
  fs.writeFileSync(file, `${JSON.stringify(all, null, 2)}\n`);
}

const most = (screens, n = 5) => {
  const list = Object.entries(screens).sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
  return `${list.slice(0, n).map(([id, k]) => `${id} (${k})`).join(", ")}${list.length > n ? ` and ${list.length - n} more` : ""}`;
};

/** What to print for a comparison, and what to do about it. */
export function countsMessage(app, result) {
  const lines = [];
  for (const x of result.up) {
    lines.push(`${x.page} ${x.id}: ${x.before} -> ${x.now}. This went up. Screens with it now: ${most(x.screens)}`);
  }
  if (result.up.length) {
    lines.push("Fix what this change added. To see which screens changed, run again with --baseline <a run of main>.");
    lines.push("If the finding is right to keep, such as a new capture of an old problem, raise the number in the counts file and say why in the pull request.");
  }
  for (const x of result.down) lines.push(`${x.page} ${x.id}: ${x.before} -> ${x.now}. This went down.`);
  for (const x of result.unknown) lines.push(`${x.id}: ${x.now}. This check has no number yet.`);
  for (const id of result.gone) lines.push(`${id}: there is no such check any more.`);
  if (!result.passed && (result.unknown.length || result.gone.length)) {
    lines.push(`Write the missing numbers, and every lower one, with: node tool/ui_capture/audit/run.mjs --app ${app} --rescore <this run> --counts lower`);
  }
  if (result.passed && !result.down.length) lines.push("Every count is what it was.");
  return lines;
}
