"use strict";

// Runs the Functions nobody calls: the ones on a timer and the ones that start
// when a record changes. Nobody is there to see one of these stop, so a crash
// means work that quietly never happens.
//
//   node functions/test/sweep/jobs.cjs [--only=name,name] [--shard=1/3] [--out=file.json]
//
// See docs/testing/function_sweep.md.

module.exports = {jobVerdict, openJobs, sweepJobs};

const fs = require("node:fs");
const {openWorld} = require("./sweep.cjs");
const {recordAt} = require("./explore.cjs");
const {contractsAt, hydrate, idFor} = require("./world.cjs");
const {failures} = require("./contractValues.cjs");

const DAY_MS = 86400000;
/** Records of one kind worth trying: one per status is plenty. */
const RECORDS = 8;
/** How many other values of one field to try. */
const VALUES = 4;

/** Runs [work] with every clock in this process set [days] ahead. */
async function ahead(days, work) {
  if (!days) return await work();
  const Real = globalThis.Date;
  const shift = days * DAY_MS;
  globalThis.Date = class extends Real {
    constructor(...args) {
      super(...(args.length ? args : [Real.now() + shift]));
    }
    static now() {
      return Real.now() + shift;
    }
  };
  try {
    return await work();
  } finally {
    globalThis.Date = Real;
  }
}

/** Other values a field could hold, going by its contract. */
function others(schema, value) {
  const kinds = [schema, ...(schema.anyOf ?? []), ...(schema.oneOf ?? [])];
  const named = kinds.flatMap((kind) => [...(kind.enum ?? []), ...("const" in kind ? [kind.const] : [])]);
  const types = new Set(kinds.flatMap((kind) => [kind.type ?? []].flat()));
  const list = [...named];
  if (types.has("boolean")) list.push(true, false);
  if (types.has("null")) list.push(null);
  if (typeof value === "number") list.push(value + 1, 0);
  if (typeof value === "string" && !named.length) list.push(`${value}x`);
  if (Array.isArray(value) && value.length) list.push([]);
  if (value && typeof value === "object" && "_seconds" in value) {
    list.push({...value, _seconds: value._seconds + 3600}, {...value, _seconds: value._seconds - 30 * 86400});
  }
  const text = JSON.stringify(value);
  return list.filter((other) => JSON.stringify(other) !== text);
}

/** The record with one field changed, once for each value that keeps it valid. */
function changes(schema, plain) {
  const list = [];
  for (const [key, property] of Object.entries(schema.properties ?? {})) {
    // Which event, organizer or person a record belongs to never changes.
    if (/(?:^id|Ids?|Uids?|Path|Hash|Key)$/u.test(key)) continue;
    let kept = 0;
    for (const other of others(property, plain[key])) {
      const changed = {...plain, [key]: other};
      if (kept < VALUES && !failures(schema, changed).length) {
        kept += 1;
        list.push([`${key} becomes ${JSON.stringify(other)?.slice(0, 40)}`, changed]);
      }
    }
    if (key in plain && !(schema.required ?? []).includes(key)) {
      const {[key]: _, ...without} = plain;
      if (!failures(schema, without).length) list.push([`${key} is taken away`, without]);
    }
  }
  return list;
}

/** A trigger's document pattern as a test for paths, with its placeholders' names. */
function matcher(pattern) {
  const names = [];
  const source = pattern.split("/").map((part) => {
    const name = part.match(/^\{(\w+)\}$/u)?.[1];
    if (!name) return part;
    names.push(name);
    return "([^/]+)";
  }).join("/");
  const test = new RegExp(`^${source}$`, "u");
  return (documentPath) => {
    const found = documentPath.match(test);
    return found && Object.fromEntries(names.map((name, index) => [name, found[index + 1]]));
  };
}

/** Whether a run that fails is started again. */
const again = ({__endpoint: {eventTrigger, scheduleTrigger}}) => Boolean(eventTrigger?.retry) || Number(scheduleTrigger?.retryConfig?.retryCount) > 0;

/** What a run that nobody watched came to. */
function trouble(answer, seen, {retries}) {
  const list = answer.invalid.map((why) => ({why: `stores a record outside its contract: ${why}`}));
  const {kind, why, where} = answer.outcome;
  // Down for a moment is fine for a job that is started again.
  const waits = retries && / is down/u.test(why ?? "");
  if ((kind === "broken" && !waits) || kind === "refused") list.push({why: kind === "refused" ? `stops: ${why}` : why, where});
  if (kind === "outside" && answer.error && !retries) list.push({why: `gives up when ${why} is down, and nothing tries again`});
  for (const line of seen.logged.filter(isError).map(spoken)) {
    if (!/does not let calls leave/u.test(line)) list.push({why: `reports an error: ${line}`});
  }
  return list;
}

/** What an error in the log says: its words, then what went wrong. */
function spoken(line) {
  let entry;
  try {
    entry = JSON.parse(line);
  } catch {
    return String(line).split("\n")[0].slice(0, 260);
  }
  const {projectionId, code, error, err, detail, reason, failure} = entry;
  const cause = [error, err, detail, reason, failure].find(Boolean);
  const said = String(entry.message ?? "").split("\n")[0].replace(/^Error: /u, "");
  return [said, projectionId, code, cause && typeof cause === "object" ? cause.message ?? JSON.stringify(cause) : cause]
    .filter(Boolean).join(" · ").split("\n")[0].slice(0, 320);
}
const isError = (line) => /"severity":"(?:ERROR|CRITICAL|ALERT|EMERGENCY)"/u.test(line) || !/^\{/u.test(String(line));

/**
 * Every job of an opened world, to run after real work instead of on sample
 * records: [settle] starts whatever a change to these records starts, and
 * what those changes start in turn; [timers] lets time pass, for all or a few.
 */
function openJobs({stage, world, call}) {
  const {seen, entry, db} = stage;
  const all = Object.entries(entry).filter(([, value]) => value?.__endpoint);
  const triggers = all.filter(([, {__endpoint}]) => __endpoint.eventTrigger?.eventType.includes("firestore")).map(([name, job]) => {
    const {eventTrigger} = job.__endpoint;
    return {name, job, kind: eventTrigger.eventType.split(".").at(-1), type: eventTrigger.eventType, retries: again(job),
      paramsOf: matcher(eventTrigger.eventFilterPathPatterns?.document ?? eventTrigger.eventFilters.document)};
  });
  const clocks = all.filter(([, {__endpoint}]) => __endpoint.scheduleTrigger);
  const known = new Map();
  let count = 0;
  /** The record as it was before the work at hand. */
  const before = async (at) => {
    if (known.has(at)) return known.get(at);
    const plain = world.baseline.get(at);
    const ref = db.doc(at);
    if (!plain) return await db.doc(`${ref.parent.path}/never-existed-${count}`).get();
    const current = await ref.get();
    await ref.set(plain);
    const snap = await ref.get();
    if (current.exists) await ref.set(current.data());
    else await ref.delete();
    return snap;
  };
  const run = async (name, job, event, label, retries, days = 0) => {
    seen.logged.length = 0;
    const answer = await ahead(days, () => call.work(() => job.run(event), {leave: true}));
    return {paths: answer.paths, faults: trouble(answer, seen, {retries}).map((fault) => ({name, label, ...fault}))};
  };
  const settle = async (paths, {started = new Set()} = {}) => {
    const faults = [];
    const touched = new Set(paths);
    let wave = [...new Set(paths)];
    for (let round = 0; wave.length && round < 8; round += 1) {
      const next = new Set();
      const changesNow = [];
      for (const at of wave) {
        const was = await before(at);
        const is = await db.doc(at).get();
        known.set(at, is);
        if (was.exists || is.exists) changesNow.push({at, was, is});
      }
      for (const {at, was, is} of changesNow) {
        if (was.exists && is.exists && was.isEqual(is)) continue;
        for (const {name, job, kind, type, retries, paramsOf} of triggers) {
          const params = paramsOf(at);
          if (!params || (kind === "created" && was.exists) || (kind === "updated" && !(was.exists && is.exists)) || (kind === "deleted" && is.exists)) continue;
          started.add(name);
          count += 1;
          const {paths: wrote, faults: found} = await run(name, job, {id: `story-event-${count}`, specversion: "1.0", type, time: new Date().toISOString(), source: "stories",
            subject: `documents/${at}`, document: at, params, project: process.env.GCLOUD_PROJECT, database: "(default)", namespace: "(default)", location: "asia-south1",
            data: kind === "created" ? is : kind === "deleted" ? was : {before: was, after: is}}, `${at} ${was.exists ? is.exists ? "changed" : "was deleted" : "was made"}`, retries);
          faults.push(...found);
          for (const path of wrote) next.add(path), touched.add(path);
        }
      }
      wave = [...next];
    }
    if (wave.length) faults.push({name: "the jobs", label: "one starting the next", why: `never come to rest: ${wave.slice(0, 5).join(", ")}`});
    return {faults, touched, started};
  };
  const timers = async (days, only = null) => {
    const faults = [];
    const touched = new Set();
    for (const [name, job] of clocks) {
      if (only && !only.includes(name)) continue;
      const {paths, faults: found} = await run(name, job, {scheduleTime: new Date(Date.now() + days * DAY_MS).toISOString(), jobName: name}, `${days} days on`,
        again(job), days);
      faults.push(...found);
      for (const at of paths) touched.add(at);
    }
    return {faults, touched};
  };
  return {settle, timers, forget: () => known.clear()};
}

async function sweepJobs({shard = 1, shards = 1, only = null, optional = "all", log = () => {}} = {}) {
  const opened = await openWorld({shard: `jobs-${shard}`, optional, make: require("../screens/records.cjs").records});
  const {now, stage, contracts, world, call} = opened;
  const {seen, entry, db} = stage;
  const {Timestamp} = require("firebase-admin/firestore");
  const stored = (plain) => hydrate(plain, (seconds, nanos) => new Timestamp(seconds, nanos));

  const jobs = Object.entries(entry).filter(([, value]) => value?.__endpoint?.scheduleTrigger || value?.__endpoint?.eventTrigger)
    .sort(([left], [right]) => left < right ? -1 : 1);
  const rows = [];
  const extra = new Map();
  for (const [index, [name, job]] of jobs.entries()) {
    if (only ? !only.includes(name) : index % shards !== shard - 1) continue;
    const began = Date.now();
    const {scheduleTrigger, eventTrigger} = job.__endpoint;
    const row = {name, kind: scheduleTrigger ? "timer" : "change", runs: 0, wrote: 0, broken: []};
    const retries = again(job);
    const run = async (label, event, {paths = [], twice = true, days = 0} = {}) => {
      seen.logged.length = 0;
      const work = () => ahead(days, () => call.work(() => job.run(event), {leave: true}));
      const answer = await work();
      row.runs += 1;
      row.wrote += answer.paths.length;
      for (const entryOf of trouble(answer, seen, {retries})) row.broken.push({label, ...entryOf});
      const touched = new Set([...paths, ...answer.paths]);
      // Every trigger may be delivered twice, and a timer may fire twice.
      if (twice && answer.outcome.kind === "ok" && answer.paths.length) {
        seen.logged.length = 0;
        const second = await work();
        for (const at of second.paths) touched.add(at);
        const added = second.made.filter((at) => !answer.paths.includes(at) && !at.startsWith("rateLimits/"));
        for (const {why, where} of trouble(second, seen, {retries})) row.broken.push({label: `${label}, delivered twice`, why, where});
        if (added.length) {
          row.broken.push({label, why: `does its work twice when it runs twice: another ${[...new Set(added.map((at) => at.split("/").at(-2)))].sort().join(", ")}`});
        }
      }
      await world.putBack(touched);
    };

    if (scheduleTrigger) {
      for (const days of [0, 2, 40, 400]) {
        await run(days ? `${days} days on` : "today", {scheduleTime: new Date(Date.now() + days * DAY_MS).toISOString(), jobName: name}, {days});
      }
    } else if (eventTrigger.eventType.includes("firestore")) {
      const kind = eventTrigger.eventType.split(".").at(-1);
      const pattern = eventTrigger.eventFilterPathPatterns?.document ?? eventTrigger.eventFilters.document;
      const paramsOf = matcher(pattern);
      const sources = [...world.baseline.keys()].filter((at) => paramsOf(at)).slice(0, RECORDS);
      // A kind the world leaves out, such as a block, is made for this job alone.
      if (!sources.length) {
        const at = pattern.replace(/\{(\w+)\}/gu, (_, name) => idFor(name) ?? "entrySweep0000000001");
        const plain = recordAt(contracts, at, {}, now, ["all"]);
        if (plain) extra.set(at, plain) && sources.push(at);
      }
      row.records = sources.length;
      for (const [position, at] of sources.entries()) {
        const ref = db.doc(at);
        const plain = extra.get(at) ?? world.plain.get(at);
        if (extra.has(at)) await ref.set(stored(plain));
        const event = (change) => {
          const pair = kind === "created" ? change.after : kind === "deleted" ? change.before : change;
          return {id: `sweep-${name}-${at}-${row.runs}`.replaceAll("/", "."), specversion: "1.0", type: eventTrigger.eventType, time: new Date().toISOString(),
            source: "sweep", subject: `documents/${at}`, document: at, params: paramsOf(at), project: process.env.GCLOUD_PROJECT, database: "(default)",
            namespace: "(default)", location: "asia-south1", data: pair};
        };
        const present = await ref.get();
        await ref.delete();
        const missing = await ref.get();
        if (kind !== "created" && kind !== "updated") await run(`${at} is deleted`, event({before: present, after: missing}), {paths: [at]});
        await ref.set(world.baseline.get(at) ?? stored(plain));
        if (kind !== "updated" && kind !== "deleted") await run(`${at} is made`, event({before: missing, after: present}), {paths: [at]});
        if (kind === "created" || kind === "deleted" || position > 1) continue;
        const options = contractsAt(contracts, at);
        const schema = options.find((option) => !failures(option.schema, plain).length)?.schema;
        for (const [label, changed] of schema ? changes(schema, plain) : []) {
          await ref.set(stored(changed));
          await run(`${at}: ${label}`, event({before: present, after: await ref.get()}), {paths: [at], twice: false});
        }
      }
    }
    const same = new Set();
    const key = ({why, where}) => `${why.replace(/\d+/gu, "0")}|${where ?? ""}`;
    row.broken = row.broken.filter((entryOf) => !same.has(key(entryOf)) && same.add(key(entryOf)));
    row.ms = Date.now() - began;
    rows.push(row);
    log(row);
  }
  return {rows, refused: world.refused, records: world.baseline.size};
}

/**
 * What went wrong that nobody has judged, and what was judged and no longer
 * happens, in plain words. Empty means nothing is new.
 */
function jobVerdict(faults, reviewed, {all = true} = {}) {
  const {allowed} = require("./verdict.cjs");
  const known = {faults: reviewed.jobFaults};
  const news = faults.filter(({name, why}) => !allowed(known, name, why))
    .map(({name, title, label, why, where}) => `${name} (${title ? `${title}, ` : ""}${label}): ${why}${where ? ` (${where})` : ""}`);
  const over = !all ? [] : reviewed.jobFaults.filter((entry) => !faults.some(({name, why}) => allowed({faults: [entry]}, name, why)))
    .map(({why}) => `"${why}" no longer happens: take it out of "jobFaults" in reviewed.json`);
  return [...new Set([...news, ...over])];
}

if (require.main === module) {
  const option = (name, fallback) => process.argv.find((arg) => arg.startsWith(`--${name}=`))?.split("=").slice(1).join("=") ?? fallback;
  const [shard, shards] = option("shard", "1/1").split("/").map(Number);
  const output = option("out", null);
  sweepJobs({shard, shards, only: option("only", null)?.split(",") ?? null, optional: option("world", "all"),
    log: output ? () => {} : ({name, runs, wrote, ms, broken}) => console.log(`${broken.length ? "✗" : "✔"} ${name}: ${runs} runs, ${wrote} writes, ${ms} ms${broken.map(({label, why, where}) => `\n    ${label}: ${why}${where ? ` (${where})` : ""}`).join("")}`)}).then((report) => {
    if (output) fs.writeFileSync(output, JSON.stringify(report, null, 1));
    process.exit(0);
  }).catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
