// Counts how much of each folder of screens still uses a piece the new kit
// pieces replace. It reads Dart source, not pictures: comments and strings are
// left out, and an option counts only on the constructor it is passed to.
import fs from "node:fs";
import path from "node:path";
import {scanDartSource} from "../../../lib/dart_source.mjs";
import {repoRoot} from "../../../lib/repo_paths.mjs";

export const defaultWaysPath = path.join(repoRoot, "tool/ui_capture/audit/old_ways.json");

const OPEN = "([{";
const CLOSE = ")]}";

/**
 * Every `Catch…(` call in Dart `source`, and every call of a function that
 * shows a message, such as `showCatchNotice(`: `{name, options, values, danger, body, line, inside}`.
 * `inside` is the call it goes into, `.empty` for Dart's short form, and `under` the option it is there, if any.
 */
export const catchCalls = source => callsIn(scanDartSource(source).code);

function callsIn(code) {
  const out = [];
  const around = enclosing(code);
  for (const m of code.matchAll(/\b(Catch\w+|showCatch\w+)(?:\s*<[\w\s,<>?.]*>)?(\.\w+)?\s*\(/gu)) {
    const name = m[1] + (m[2] ?? "");
    // `class CatchThing(…)` and `CatchThing.of(context)` are not pieces.
    if (/\bclass\s+$/u.test(code.slice(Math.max(0, m.index - 12), m.index)) || /\.(?:of|maybeOf)$/u.test(name)) continue;
    const at = m.index + m[0].length;
    const {names, values, end} = options(code, at);
    const {inside, under} = destination(code, around, m.index);
    out.push({name, inside, under, options: names, values, danger: /\bCatchNoticeTone\.danger\b/u.test(code.slice(at, end)), body: code.slice(at, end), line: code.slice(0, m.index).split("\n").length});
  }
  return out;
}

// What only places what it holds, so a piece in it is in the call around it.
const PLACES = new Set(["Align", "Center", "Padding", "SafeArea", "SizedBox", "SizedBox.expand"]);
const NO_CALL = new Set(["if", "for", "while", "switch", "catch", "return", "assert", "await"]);

/**
 * For a place in `code`: the call it is handed to, and under which option, as
 * `{inside, under}`. A condition, a list, a builder and a call that only
 * places its child stand between the two and do not count. Both are null for
 * what a method returns or a variable holds.
 */
function enclosing(code) {
  // For each place the bracket it stands in, and for that bracket the one around it.
  const around = new Int32Array(code.length).fill(-1);
  let open = -1;
  for (let i = 0; i < code.length; i++) {
    if (OPEN.includes(code[i])) {
      around[i] = open;
      open = i;
      continue;
    }
    around[i] = open;
    if (CLOSE.includes(code[i]) && open >= 0) open = around[open];
  }
  return place => {
    for (let open = around[place]; open >= 0; open = around[open]) {
      if (code[open] !== "(") continue;
      const name = code.slice(Math.max(0, open - 200), open).match(/(\.?[A-Za-z_]\w*(?:\.\w+)*)(?:\s*<[\w\s,<>?.()]*>)?\s*$/u)?.[1];
      if (!name || NO_CALL.has(name) || PLACES.has(name)) continue;
      return {inside: name, under: optionAt(code, open + 1, place), open};
    }
    return {inside: null, under: null, open: -1};
  };
}

/** Where a piece goes: into the call around it, or, kept in a variable first, into the one that takes the variable. */
function destination(code, around, place) {
  const own = around(place);
  const statement = code.lastIndexOf(";", place) + 1;
  const kept = own.open < statement && code.slice(statement, place).match(/^[\s\S]*?\b(?:final|var)\s+(?:[\w<>?]+\s+)?(\w+)\s*=(?!=)/u);
  if (!kept) return own;
  const uses = [...code.slice(place).matchAll(new RegExp(`(?<![.\\w])${kept[1]}\\b(?!\\s*:)`, "gu"))].map(use => around(place + use.index));
  return uses.find(use => use.inside) ?? own;
}

/** The name of the option that holds `place` in a call that opened before `at`, if it has one. */
function optionAt(code, at, place) {
  let depth = 0;
  let from = at;
  for (let i = at; i < place; i++) {
    if (OPEN.includes(code[i])) depth += 1;
    else if (CLOSE.includes(code[i])) depth -= 1;
    else if (code[i] === "," && depth === 0) from = i + 1;
  }
  return code.slice(from, place).match(/^\s*(\w+)\s*:/u)?.[1] ?? null;
}

/** The names and values of the options passed right in a call that opened before `at`, and where it closes. */
function options(code, at) {
  const names = [];
  const values = {};
  let named = null;
  let depth = 0;
  let fresh = true;
  let i = at;
  for (; i < code.length; i++) {
    const c = code[i];
    if (depth === 0 && fresh && /[A-Za-z_]/u.test(c)) {
      const name = code.slice(i).match(/^(\w+)\s*:/u);
      if (name) {
        names.push(name[1]);
        named = {name: name[1], at: i + name[0].length};
      }
      fresh = false;
    }
    if (OPEN.includes(c)) depth += 1;
    else if (CLOSE.includes(c) && --depth < 0) break;
    else if (c === "," && depth === 0) {
      if (named) values[named.name] = code.slice(named.at, i).trim();
      named = null;
      fresh = true;
    }
  }
  if (named) values[named.name] = code.slice(named.at, i).trim();
  return {names, values, end: i};
}

const matches = (name, pattern) => {
  if (!pattern.endsWith("*")) return name === pattern;
  const stem = pattern.slice(0, -1);
  if (stem === "Catch") return name.startsWith("Catch");
  return stem.endsWith(".") ? name.startsWith(stem) : name === stem || name.startsWith(`${stem}.`);
};

/** Whether what a call passes matches the pattern its way gives for that name. */
const says = (way, call) => Object.entries(way.says ?? {}).every(([name, pattern]) => !matches(call.name, name) || new RegExp(pattern, "u").test(call.body));

/** Whether an option of a call has the value its way allows. */
const allowed = (way, call) => Object.entries(way.allows ?? {}).some(([option, value]) => call.values[option] === value);

/** Whether a call goes where it belongs, which its way lists under `fine`: a call, or an option as `empty:`. */
const fine = (way, call) => Object.entries(way.fine ?? {}).some(([name, into]) => matches(call.name, name) &&
  into.some(p => (p.endsWith(":") ? `${call.under}:` === p : matches(call.inside ?? "", p))));

// A function that starts by giving up because something runs: `() { if (!busy) save(); }`.
const DROPS = /\(([^()]*)\)\s*(?:async\s*)?\{\s*if\s*\(\s*!?\s*(?:\w+(?:\([^()]*\))?\.)*_?(?:\w*(?:[bB]usy|[sS]aving|[pP]ending|[sS]ubmitting|[sS]ending|[cC]reating|[dD]eleting|[rR]emoving|[rR]unning)|(?:is)?[lL]oading|inFlight)\b/gu;
const SHOWS_WORK = ["busy", "loading", "pending", "running", "saving", "sending", "status"];

/** The lines where a control's own handler drops the tap while something runs, and the control shows nothing of it. */
export const droppedTaps = source => dropsIn(scanDartSource(source).code);

function dropsIn(code) {
  const around = enclosing(code);
  return [...code.matchAll(DROPS)]
    .filter(m => {
      const {open, under} = around(m.index);
      return /^on(?!PopInvoked)[A-Z]/u.test(under ?? "") && !options(code, open + 1).names.some(name => SHOWS_WORK.includes(name));
    })
    .map(m => code.slice(0, m.index).split("\n").length);
}

/** How many calls in Dart `source` use the old and the new form of each way; none of the old where the way is right in `file`. */
export function countWays(source, ways, file = null) {
  const {code} = scanDartSource(source);
  const calls = callsIn(code);
  return Object.fromEntries(ways.map(way => [way.id, {
    old: file in (way.right ?? {}) ? 0 : way.drops ? dropsIn(code).length : way.text ? way.text.reduce((n, t) => n + [...code.matchAll(new RegExp(t, "gu"))].length, 0) : calls.filter(c => way.old.some(p => matches(c.name, p)) && (!way.with || way.with.some(o => c.options.includes(o))) && (!way.danger?.includes(c.name) || c.danger || (way.failing && new RegExp(way.failing, "u").test(c.body))) && says(way, c) && !allowed(way, c) && !fine(way, c)).length,
    new: calls.filter(c => way.new.some(p => matches(c.name, p))).length,
  }]));
}

const generated = file => /\.(?:g|freezed)\.dart$/u.test(file) || file.includes("/generated/");

function dartFiles(dir) {
  return fs.readdirSync(dir, {withFileTypes: true}).flatMap(e => {
    const full = path.join(dir, e.name);
    if (e.isDirectory()) return dartFiles(full);
    return e.name.endsWith(".dart") && !generated(full) ? [full] : [];
  }).sort();
}

/**
 * The folders a pattern list names. `dir/*` is every folder in `dir`, and
 * `dir` for the files beside them; `dir/*\/lib` is the `lib` of each of them.
 */
export function expandFolders(patterns, root = repoRoot) {
  return patterns.flatMap(pattern => {
    const [parent, inner] = pattern.split("/*/");
    if (inner) {
      if (!fs.existsSync(path.join(root, parent))) return [];
      const each = fs.readdirSync(path.join(root, parent)).sort().map(name => `${parent}/${name}/${inner}`);
      return each.filter(name => fs.existsSync(path.join(root, name))).map(name => ({name, deep: true}));
    }
    if (!pattern.endsWith("/*")) return fs.existsSync(path.join(root, pattern)) ? [{name: pattern, deep: true}] : [];
    const dir = pattern.slice(0, -2);
    if (!fs.existsSync(path.join(root, dir))) return [];
    const inside = fs.readdirSync(path.join(root, dir), {withFileTypes: true}).filter(e => e.isDirectory()).map(e => e.name).sort();
    return [...inside.map(name => ({name: `${dir}/${name}`, deep: true})), {name: dir, deep: false}];
  });
}

/** One row per folder with its counts and, per file, the counts that are not zero. */
export function readFolders(config, {root = repoRoot, only = null} = {}) {
  const rows = [];
  const name = f => path.relative(root, f).split(path.sep).join("/");
  const wanted = only && `${only.replace(/\/+$/u, "")}/`;
  for (const folder of expandFolders(config.folders, root)) {
    // A folder deeper than the ones listed is read inside the one it is in.
    const within = wanted && folder.deep && wanted.startsWith(`${folder.name}/`);
    if (only && !within && !`${folder.name}/`.startsWith(wanted)) continue;
    const dir = path.join(root, folder.name);
    const files = dartFiles(dir).filter(f => (folder.deep || path.dirname(f) === dir) && (!within || name(f).startsWith(wanted)));
    const perFile = files.map(f => ({file: name(f), counts: countWays(fs.readFileSync(f, "utf8"), config.ways, name(f))}));
    const counts = Object.fromEntries(config.ways.map(({id}) => [id, {
      old: perFile.reduce((n, f) => n + f.counts[id].old, 0),
      new: perFile.reduce((n, f) => n + f.counts[id].new, 0),
    }]));
    if (files.length) rows.push({folder: folder.name, files: files.length, counts, perFile});
  }
  return rows;
}

export const totalOld = counts => Object.values(counts).reduce((n, c) => n + c.old, 0);

/** The table: a row per folder, most left to move first, with a total. */
export function table(rows, ways, label = r => r.folder) {
  const cell = c => (c.new ? `${c.old} (${c.new} new)` : String(c.old));
  const total = Object.fromEntries(ways.map(({id}) => [id, {
    old: rows.reduce((n, r) => n + r.counts[id].old, 0),
    new: rows.reduce((n, r) => n + r.counts[id].new, 0),
  }]));
  const line = (name, counts) => [name, ...ways.map(({id}) => cell(counts[id])), String(totalOld(counts))];
  const lines = [
    ["", ...ways.map(w => w.id), "all"],
    ...[...rows].sort((a, b) => totalOld(b.counts) - totalOld(a.counts)).map(r => line(label(r), r.counts)),
    line("Total", total),
  ];
  const width = lines[0].map((_, i) => Math.max(...lines.map(l => l[i].length)));
  return lines.map(l => l.map((c, i) => (i ? c.padStart(width[i]) : c.padEnd(width[i]))).join("  ").trimEnd()).join("\n");
}

/** What `--check` says about the ways with a limit: `{ok, lines}`. */
export function checkLimits(rows, ways) {
  const lines = [];
  let ok = true;
  for (const way of ways.filter(w => w.most !== undefined)) {
    const now = rows.reduce((n, r) => n + r.counts[way.id].old, 0);
    if (now > way.most) {
      ok = false;
      lines.push(`${way.id}: ${now}, and the limit is ${way.most}. ${way.what}. ${way.instead}`);
    } else if (now < way.most) {
      lines.push(`${way.id}: ${now}, and the limit is ${way.most}. Lower \`most\` in old_ways.json to ${now}.`);
    } else lines.push(`${way.id}: ${now}, as before.`);
  }
  return {ok, lines};
}
