// Compares two audit reports: what improved, what regressed and what is new,
// per check and per screen. Pure; reads nothing from disk.

/** Multiset keys for every finding a screen variant has, positions left out. */
export function findingKeys(screen) {
  const keys = [];
  for (const v of screen.variants ?? []) {
    for (const x of v.findings ?? []) keys.push([v.label, x.check, x.piece ?? "", x.value ?? "", x.label ?? ""].join("|"));
    for (const kind of ["cut", "broken", "errors"]) {
      for (const x of v.fit?.[kind] ?? []) keys.push([v.label, x.kind ?? kind, x.t ?? ""].join("|"));
    }
  }
  return keys;
}

function multisetDiff(before, after) {
  const count = list => list.reduce((m, k) => m.set(k, (m.get(k) ?? 0) + 1), new Map());
  const a = count(before);
  const b = count(after);
  const fixed = [];
  const added = [];
  for (const [k, n] of a) for (let i = 0; i < n - (b.get(k) ?? 0); i++) fixed.push(k);
  for (const [k, n] of b) for (let i = 0; i < n - (a.get(k) ?? 0); i++) added.push(k);
  return {fixed, added};
}

const status = (before, after) => (before === null ? "new" : after === null ? "gone" : after < before ? "improved" : after > before ? "regressed" : "same");

/** Per-check rows from a report's summary, keyed `<variant>|<check>`. */
function checkRows(report, ids) {
  const rows = new Map();
  for (const s of report.screens ?? []) {
    if (ids && !ids.has(s.id)) continue;
    for (const v of s.variants ?? []) {
      const bump = (check, n) => {
        const key = `${v.label}|${check}`;
        const row = rows.get(key) ?? {variant: v.label, check, breaks: 0, screens: 0};
        row.breaks += n;
        if (n) row.screens += 1;
        rows.set(key, row);
      };
      const by = new Map();
      for (const x of v.findings ?? []) by.set(x.check, (by.get(x.check) ?? 0) + 1);
      for (const [check, n] of by) bump(check, n);
      bump("fit:cut", v.fit?.cut?.length ?? 0);
      bump("fit:broken", v.fit?.broken?.length ?? 0);
      bump("overflow", (v.fit?.errors ?? []).filter(e => e.kind === "overflow").length);
    }
  }
  return rows;
}

/**
 * Diff of `current` against `base`. When either run was limited to some
 * ids, only screens both runs rendered are compared, so a partial run does
 * not report the rest as removed.
 */
export function diffReports(base, current) {
  const limited = Boolean(base.options?.ids || current.options?.ids);
  const baseById = new Map((base.screens ?? []).map(s => [s.id, s]));
  const curById = new Map((current.screens ?? []).map(s => [s.id, s]));
  const shared = new Set([...curById.keys()].filter(id => baseById.has(id)));
  const scope = limited ? shared : null;

  const before = checkRows(base, scope);
  const after = checkRows(current, scope);
  const checks = [];
  for (const key of new Set([...before.keys(), ...after.keys()])) {
    const a = before.get(key);
    const b = after.get(key);
    const row = {
      variant: (a ?? b).variant,
      check: (a ?? b).check,
      before: a ? {breaks: a.breaks, screens: a.screens} : null,
      after: b ? {breaks: b.breaks, screens: b.screens} : null,
    };
    row.status = status(a ? a.breaks : null, b ? b.breaks : null);
    if (row.status !== "same" || (a && b && a.screens !== b.screens)) checks.push(row);
  }
  checks.sort((x, y) => x.variant.localeCompare(y.variant) || x.check.localeCompare(y.check));

  const screens = {improved: [], regressed: [], changed: [], new: [], removed: [], unchanged: 0};
  for (const [id, cur] of curById) {
    const old = baseById.get(id);
    if (!old) {
      if (!limited) screens.new.push({id, score: cur.score});
      continue;
    }
    const {fixed, added} = multisetDiff(findingKeys(old), findingKeys(cur));
    const row = {id, before: old.score, after: cur.score, fixed, added};
    if (cur.score < old.score) screens.improved.push(row);
    else if (cur.score > old.score) screens.regressed.push(row);
    else if (fixed.length || added.length) screens.changed.push(row);
    else screens.unchanged += 1;
  }
  if (!limited) for (const [id, old] of baseById) if (!curById.has(id)) screens.removed.push({id, score: old.score});
  screens.improved.sort((a, b) => (b.before - b.after) - (a.before - a.after));
  screens.regressed.sort((a, b) => (b.after - b.before) - (a.after - a.before));

  const kitIn = report => new Map((report.kitWide ?? []).map(k => [k.key, k.screens.filter(id => !scope || scope.has(id)).length]));
  const kb = kitIn(base);
  const ka = kitIn(current);
  const kit = [];
  for (const key of new Set([...kb.keys(), ...ka.keys()])) {
    const a = kb.get(key) ?? null;
    const b = ka.get(key) ?? null;
    if (a === b) continue;
    const text = (current.kitWide ?? []).find(k => k.key === key)?.text ?? (base.kitWide ?? []).find(k => k.key === key)?.text ?? key;
    kit.push({key, text, before: a, after: b, status: status(a, b)});
  }

  const sum = (report, ids) => (report.screens ?? []).filter(s => !ids || ids.has(s.id)).reduce((n, s) => n + (s.score ?? 0), 0);
  return {
    baseRunId: base.runId,
    limited,
    comparedScreens: limited ? shared.size : curById.size,
    points: {before: sum(base, scope), after: sum(current, scope)},
    checks,
    screens,
    kit,
  };
}
