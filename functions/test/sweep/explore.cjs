"use strict";

// Finds a way in for Functions the plain practice world does not satisfy.
//
// It watches which records a call read, and where it was refused. Then it
// adds the records that were missing and tries other values the contracts
// allow, starting with the fields named near the refusal, and keeps every
// change that gets the call further. The changes that led to an answer are
// saved in ways_in.json, and the sweep repeats them on every run. A crash met
// along the way is a finding like any other.

const fs = require("node:fs");
const path = require("node:path");
const {build, failures} = require("./contractValues.cjs");
const {PEOPLE, applyFacts, bind, contractsAt, recordContracts} = require("./world.cjs");

const DAY = 86400000;
const copy = (value) => value === undefined ? undefined : structuredClone(value);
const pointer = (keys) => keys.join("/");
const at = (value, keys) => keys.reduce((node, key) => node?.[key], value);

/** Saved values stay true next month: a time is kept as days from now. */
function plainTime(value, now) {
  if (value && typeof value === "object" && "$days" in value) {
    const date = new Date(now.getTime() + value.$days * DAY);
    if (value.as === "iso") return date.toISOString();
    if (value.as === "millis") return date.getTime();
    return {_seconds: Math.floor(date.getTime() / 1000), _nanoseconds: 0};
  }
  return value;
}

function put(target, keys, value, now) {
  const parent = keys.slice(0, -1).reduce((node, key) => node[key] ??= {}, target);
  if (value && typeof value === "object" && value.$omit) {
    if (Array.isArray(parent)) parent.splice(Number(keys.at(-1)), 1);
    else delete parent[keys.at(-1)];
  } else parent[keys.at(-1)] = copy(plainTime(value, now));
}

/** A record at [documentPath], linked to the world by its own path. */
function recordAt(contracts, documentPath, payload, now, fillings = ["all", "none"]) {
  const contract = contractsAt(contracts, documentPath)[0];
  if (!contract) return null;
  const parts = documentPath.split("/");
  const fromPath = Object.fromEntries(contract.path.split("/").flatMap((part, index) =>
    part.startsWith("{") ? [[part.slice(1, -1), parts[index]]] : []));
  if (contract.idField) fromPath[contract.idField] = parts.at(-1);
  const linked = (name, schema, keys) => {
    if (keys.length === 1 && name in fromPath) return fromPath[name];
    if (/Id$|Uid$/u.test(name) && typeof payload?.[name] === "string") return payload[name];
    return bind(name, schema, keys);
  };
  for (const optional of fillings) {
    try {
      const value = build(contract.schema, {bind: linked, optional, now});
      if (failures(contract.schema, value).length) continue;
      applyFacts(contract, value, now, [...Object.keys(fromPath),
        ...Object.keys(payload ?? {}).filter((key) => /Id$|Uid$/u.test(key))]);
      return value;
    } catch {
      // A contract the builder cannot satisfy yet: leave the record missing.
    }
  }
  return null;
}

/** A likely value for a field known only by name. */
const guess = (key) => bind(key, {}) ?? (/(?:revision|version|count|limit|amount|minor|paise)$/iu.test(key) ? 1 :
  /At$|Date$|On$/u.test(key) ? new Date().toISOString() : /^(?:is|has|can|include|confirm)[A-Z]/u.test(key) ? true :
    /(?:Ids|Keys|List|ies|ses)$|[^s]s$/u.test(key) ? [] : `Sample ${key}`);

/** Applies saved steps to the world and to a payload. */
function follow(steps, {contracts, plain, payload, now}) {
  const overlay = new Map();
  const input = copy(payload);
  for (const step of steps) {
    if (step.make) {
      const value = recordAt(contracts, step.make, input, now);
      if (value) overlay.set(step.make, value);
    } else if (step.remove) overlay.set(step.remove, null);
    else if (step.record) {
      const value = copy(overlay.get(step.record) ?? plain.get(step.record));
      if (!value) continue;
      for (const [keys, next] of Object.entries(step.set)) put(value, keys.split("/"), next, now);
      overlay.set(step.record, value);
    } else for (const [keys, next] of Object.entries(step.payload)) put(input, keys.split("/"), next, now);
  }
  return {overlay, payload: input};
}

/** Quoted words that belong to the code, not to its data. */
const CODE_WORDS = new Set(["__esModule", "use", "strict", "string", "number", "object", "boolean", "undefined", "function",
  "invalid-argument", "failed-precondition", "not-found", "permission-denied", "unauthenticated", "aborted",
  "already-exists", "resource-exhausted", "internal", "unavailable"]);
const sources = new Map();
/** The words and quoted values in the code just before each refusal. */
function hintsFrom(frames, lib) {
  const words = new Set();
  const literals = new Set();
  const members = new Set();
  for (const [index, frame] of (frames ?? []).slice(0, 4).entries()) {
    const [, file, line] = /^(.*?):(\d+)/u.exec(frame) ?? [];
    if (!file) continue;
    if (!sources.has(file)) {
      const full = path.join(lib, file);
      sources.set(file, fs.existsSync(full) ? fs.readFileSync(full, "utf8").split("\n") : []);
    }
    const lines = sources.get(file).slice(Math.max(0, Number(line) - (index ? 6 : 24)), Number(line) + 1).join("\n");
    for (const [, member] of lines.matchAll(/\.([a-z]\w+)\b(?!\()/gu)) members.add(member);
    for (const [word] of lines.matchAll(/[A-Za-z_]\w+/gu)) words.add(word);
    for (const [, text] of lines.matchAll(/"([\w.:-]{2,60})"/gu)) if (!CODE_WORDS.has(text)) literals.add(text);
  }
  return {words, literals, members};
}

const isTime = (schema) => schema?.["x-firestore-type"] === "timestamp";

/** Other values the contract allows for one field, likeliest first. */
function otherValues(name, schema, value, {payload, caller, literals, now}) {
  const list = [];
  const types = [schema.type].flat();
  const choices = (schema.oneOf ?? schema.anyOf ?? []).flatMap((part) => part.enum ?? ("const" in part ? [part.const] : []));
  for (const entry of [...(schema.enum ?? []), ...choices]) if (entry !== value) list.push(entry);
  if (isTime(schema) || (schema.oneOf ?? schema.anyOf ?? []).some(isTime)) {
    for (const days of [-1, 7, 0, 0.02, -30]) list.push({$days: days});
  } else if (schema.format === "date-time") for (const days of [-1, 7, 30]) list.push({$days: days, as: "iso"});
  else if (typeof value === "number" && value > 1e12) for (const days of [-1, 7, 0]) list.push({$days: days, as: "millis"});
  else if (typeof value === "number") list.push(0, 1, 2, 10);
  if (typeof value === "boolean" || types.includes("boolean")) list.push(!value);
  if (typeof value === "string" && !schema.enum) {
    if (Object.values(PEOPLE).includes(value) || /uid$|userId$/iu.test(name)) list.push(caller);
    list.push(...literals);
  }
  const plainName = name.replace(/^expected|^current|^latest/u, "").toLowerCase();
  for (const [key, entry] of Object.entries(payload ?? {})) {
    if (entry !== value && typeof entry !== "object" && key.replace(/^expected/u, "").toLowerCase() === plainName) list.unshift(entry);
  }
  if (Array.isArray(value)) {
    const items = schema.items ?? {};
    if (items.enum) list.push(items.enum, ...items.enum.slice(0, 12).map((entry) => [entry]));
    if (typeof value[0] === "string" && Object.values(PEOPLE).includes(value[0])) list.push([caller]);
    if (value.length) list.push([]);
  }
  if (value !== null && (types.includes("null") || (schema.oneOf ?? schema.anyOf ?? []).some((part) => part.type === "null"))) list.push(null);
  if (value === null) {
    const filled = build({...schema, type: types.filter((entry) => entry && entry !== "null")[0] ?? schema.type}, {bind: (key, part, keys) => bind(keys.length ? key : name, part, keys), optional: "all", now});
    if (filled !== null) list.push(filled);
  }
  return list;
}

/** Every single change to try next, likeliest first. */
function* nextSteps(state, answer, context) {
  const {contracts, schema, now, person, lib} = context;
  const {overlay, payload} = follow(state.steps, {...context, payload: state.payload});
  const {words, literals, members} = hintsFrom(answer.outcome.frames, lib);
  const absent = [...answer.read].filter(([, exists]) => !exists).map(([documentPath]) => documentPath)
    .filter((documentPath) => !/^(?:rateLimits|deletedUsers)\//u.test(documentPath) && !overlay.has(documentPath) &&
      contractsAt(contracts, documentPath).length);
  if (absent.length > 1) yield absent.map((documentPath) => ({make: documentPath}));
  for (const documentPath of absent) yield [{make: documentPath}];
  for (const query of answer.empty) {
    const collection = query.from?.[0]?.collectionId;
    const filters = query.where?.compositeFilter?.filters?.map((entry) => entry.fieldFilter) ?? [query.where?.fieldFilter];
    const equal = filters.filter((filter) => filter?.op === "EQUAL" && ("stringValue" in filter.value || "booleanValue" in filter.value));
    const target = [...context.plain.keys()].find((documentPath) => documentPath.split("/").at(-2) === collection);
    if (target && equal.length) {
      yield [{record: target, set: Object.fromEntries(equal.map((filter) => [filter.field.fieldPath.replaceAll(".", "/"),
        filter.value.stringValue ?? filter.value.booleanValue]))}];
    }
  }
  const caller = PEOPLE[person] ?? PEOPLE.guest;
  const ranked = [];
  const visit = (value, shape, keys, make, bias) => {
    for (const [key, raw] of Object.entries(shape?.properties ?? {})) {
      if (raw === false || typeof raw !== "object") continue;
      const now_ = value?.[key];
      const named = words.has(key);
      const rank = (named ? 0 : 10) + bias + keys.length;
      if (now_ === undefined) {
        let filled;
        try {
          filled = build(raw, {bind: (name, part, inner) => bind(inner.length ? name : key, part, inner), optional: "all", now});
        } catch {
          continue;
        }
        ranked.push([rank + 2, make([...keys, key], filled)]);
        continue;
      }
      for (const [index, other] of otherValues(key, raw, now_, {payload, caller, literals: named ? literals : [], now}).entries()) {
        ranked.push([rank + (literals.has(other) ? -1 : 0) + Math.min(index, 5) / 10, make([...keys, key], other)]);
      }
      if (!(shape.required ?? []).includes(key)) ranked.push([rank + 3, make([...keys, key], {$omit: true})]);
      const inner = raw.properties ? raw : (raw.oneOf ?? raw.anyOf ?? []).find((part) => part.properties);
      if (now_ && typeof now_ === "object" && inner && keys.length < 2) visit(now_, inner, [...keys, key], make, bias);
    }
  };
  if (schema) {
    visit(payload, schema.properties ? schema : (schema.oneOf ?? schema.anyOf ?? []).find((branch) => branch.properties) ?? schema,
      [], (keys, value) => [{payload: {[pointer(keys)]: value}}], 1);
  } else {
    // No schema: the code near the refusal names the fields it wanted.
    const listed = [...literals].filter((text) => /^[a-z][A-Za-z]+$/u.test(text) && !(text in payload));
    if (listed.length > 1) yield [{payload: Object.fromEntries(listed.map((key) => [key, guess(key)]))}];
    for (const key of [...listed, ...members]) {
      if (!(key in payload) && !CODE_WORDS.has(key)) ranked.push([4, [{payload: {[key]: guess(key)}}]]);
    }
    for (const [key, value] of Object.entries(payload ?? {})) {
      ranked.push([9, [{payload: {[key]: {$omit: true}}}]]);
      for (const other of typeof value === "string" ? literals : typeof value === "number" ? [0, 1, 2] : []) {
        ranked.push([words.has(key) ? 1 : 9, [{payload: {[key]: other}}]]);
      }
    }
  }
  for (const [documentPath, exists] of answer.read) {
    if (!exists || documentPath.startsWith("rateLimits/")) continue;
    const value = overlay.get(documentPath) ?? context.plain.get(documentPath);
    const contract = value && contractsAt(contracts, documentPath)[0];
    if (contract) visit(value, contract.schema, [], (keys, next) => [{record: documentPath, set: {[pointer(keys)]: next}}], 0);
  }
  ranked.sort((left, right) => left[0] - right[0]);
  for (const [, steps] of ranked) yield steps;
  // Several conditions often share one refusal, so try the likeliest in twos.
  const likely = ranked.filter(([rank]) => rank < 10).slice(0, 16);
  for (const [index, [, first]] of likely.entries()) {
    for (const [, second] of likely.slice(index + 1)) yield [...first, ...second];
  }
}

/**
 * Looks for a way in, up to [budget] calls.
 * @return {Promise<{found: object|null, broken: object[], closest: string}>}
 */
async function explore(call, name, context, {budget = 300}) {
  const {contracts, now} = context;
  const seen = new Set();
  const tried = new Set();
  const broken = new Map();
  let calls = 0;
  const open = [];
  const attempt = async (state) => {
    const {overlay, payload} = follow(state.steps, {...context, payload: state.payload});
    const key = JSON.stringify([state.person, payload, [...overlay]]);
    if (tried.has(key)) return null;
    tried.add(key);
    // Only situations the contracts allow count; anything else proves nothing.
    for (const [documentPath, value] of overlay) {
      const contract = value && contractsAt(contracts, documentPath);
      if (contract?.length && !contract.some((entry) => !failures(entry.schema, value).length)) return null;
    }
    if (context.schema && failures(context.schema, payload).length) return null;
    calls += 1;
    const answer = await call(name, state.person, payload, {overlay});
    const {kind, why = "", where = ""} = answer.outcome;
    if (kind === "broken" || answer.invalid.length) {
      const text = kind === "broken" ? why : `stores a record outside its contract: ${answer.invalid[0]}`;
      const id = `${text.replace(/\d+/gu, "#")}|${where}`;
      if (!broken.has(id)) broken.set(id, {person: state.person, label: "explored", why: text, where, payload: state.payload, steps: state.steps});
    }
    const mark = `${kind}|${where}|${why.replace(/\d+/gu, "#")}`;
    const fresh = !seen.has(mark);
    seen.add(mark);
    const depth = answer.read.size + answer.empty.length + answer.paths.length;
    return {answer, state, fresh, depth, kind};
  };
  let closest = null;
  let turn = 0;
  const consider = (result) => {
    if (!result) return null;
    if (result.kind === "ok" || result.kind === "outside") return result;
    if (result.fresh && result.kind === "refused") {
      result.steps = nextSteps(result.state, result.answer, {...context, person: result.state.person});
      open.push(result);
      if (!closest || result.depth >= closest.depth) closest = result;
    }
    return null;
  };
  let first = null;
  for (const state of context.starts) {
    const result = await attempt({...state, steps: []});
    first ??= result?.answer.outcome.why ?? null;
    const done = consider(result);
    if (done) return {found: {...done.state, reaches: done.kind}, broken: [...broken.values()], calls};
  }
  while (calls < budget && open.length) {
    // Every other try goes to the furthest state (among equals, the newest);
    // the rest take turns, so one dead end cannot use up the budget.
    turn += 1;
    open.sort((left, right) => left.depth - right.depth);
    const best = turn % 2 ? open.at(-1) : open[(turn / 2) % open.length];
    const {value: steps, done: empty} = best.steps.next();
    if (empty) {
      open.splice(open.indexOf(best), 1);
      continue;
    }
    const done = consider(await attempt({...best.state, steps: [...best.state.steps, ...steps]}));
    if (done) return {found: {...done.state, reaches: done.kind}, broken: [...broken.values()], calls};
  }
  return {found: null, broken: [...broken.values()], calls, first, closest: closest?.answer.outcome.why ?? null};
}

module.exports = {explore, follow, guess, recordAt};

if (require.main === module) {
  const sweepModule = require("./sweep.cjs");
  const option = (name, fallback) => process.argv.find((arg) => arg.startsWith(`--${name}=`))?.split("=").slice(1).join("=") ?? fallback;
  const [shard, shards] = option("shard", "1/1").split("/").map(Number);
  const only = option("only", null)?.split(",") ?? null;
  const missing = process.argv.includes("--missing");
  const budget = Number(option("budget", 300));
  sweepModule.exploreAll({shard, shards, only, missing, budget, log: (row) => console.log(JSON.stringify(row).slice(0, 400))}).then((report) => {
    fs.writeFileSync(option("out", "explored.json"), JSON.stringify(report, null, 1));
    process.exit(0);
  }).catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
