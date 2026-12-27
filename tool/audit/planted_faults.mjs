#!/usr/bin/env node
/**
 * Asks whether the backend's tests would notice a mistake. It changes one line
 * of the compiled backend at a time (turns a condition around, drops a saved
 * record), runs the tests that can reach that line, and puts the line back. A
 * fault no test notices marks code nothing really checks.
 *
 *   node tool/audit/planted_faults.mjs --plant 25 [--seed 2027-W01] [--shard 0/2] [--carry] [--out faults.jsonl]
 *   node tool/audit/planted_faults.mjs --report faults-0.jsonl faults-1.jsonl [--issue]
 *
 * --plant needs `npm --prefix functions run build` and a Firestore emulator
 * (FIRESTORE_EMULATOR_HOST). The same seed plants the same faults. --carry
 * plants the open issue's faults again first and adds new ones up to the count,
 * so a fault stays listed until a test notices it. Weekly in
 * .github/workflows/planted-faults.yml; guide: docs/testing/planted_faults.md.
 */
import {execFileSync, spawnSync} from "node:child_process";
import fs from "node:fs";
import {createRequire} from "node:module";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";

import {githubIssueApi, keepIssue, oldestOpen} from "../lib/github_issues.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const functionsDir = path.join(repoRoot, "functions");
const libDir = path.join(functionsDir, "lib");
export const reviewedPath = "tool/audit/planted_faults_reviewed.json";
export const issueTitle = "Backend mistakes no test would notice";

const issues = () => githubIssueApi((args, input) => execFileSync("gh", args, {encoding: "utf8", input}),
  process.env.GITHUB_REPOSITORY);

/** Each kind of fault: the lines it fits, and the mistake it makes there. */
export const kinds = {
  "turned a condition around": [/^\s+(?:\} else )?if \(.*\)(?: \{)?$/u,
    (line) => line.replace(/if \((.*)\)( \{)?$/u, "if (!($1))$2")],
  "swapped equal and not equal": [/ === /u, (line) => line.replace(" === ", " !== ")],
  "let either condition do": [/ && /u, (line) => line.replace(" && ", " || ")],
  "dropped a write": [/^\s+(?:await )?\w+\.(?:set|update|delete|create)\(.*\);$/u, (line) => line.replace(/\S.*/u, "void 0;")],
  "counted one off": [/^(?!.*\.limit\().* [+-] 1\b/u, (line) => line.replace(/ ([+-]) 1\b/u, " $1 2")],
  "returned the opposite": [/return (?:true|false);/u,
    (line) => line.replace(/return (true|false);/u, (_, was) => `return ${was === "true" ? "false" : "true"};`)],
  "lost a fallback": [/ \?\? (?!null|false|undefined)[\w."[\]]+[;,)]/u,
    (line) => line.replace(/ \?\? (?!null|false|undefined)[\w."[\]]+([;,)])/u, " ?? undefined$1")],
};

const notShipped = /(\.test\.js$|\.emulator|testing\/|testHelper|testSupport|fixtures?|^index\.js$|^platform\/generated\/|^surfaces\/ops\/|^entries\/demoOps\/)/iu;
const notCode = /__|\bk2\b|require\(|^\s*(?:\/\/|\*)|Object\.defineProperty|"use strict"/u;

/** Every line of shipped code each kind of fault fits, in a stable order. */
export function placesFor(files) {
  const places = Object.fromEntries(Object.keys(kinds).map((kind) => [kind, []]));
  for (const [file, text] of [...files].sort(([a], [b]) => a < b ? -1 : 1)) {
    if (notShipped.test(file)) continue;
    text.split("\n").forEach((line, index) => {
      if (notCode.test(line)) return;
      for (const [kind, [fits, change]] of Object.entries(kinds)) {
        if (fits.test(line) && change(line) !== line) places[kind].push({file, index});
      }
    });
  }
  return places;
}

/** Numbers between 0 and 1 that are the same for the same seed. */
export function randomFrom(seed) {
  let state = [...String(seed)].reduce((sum, letter) => Math.imul(sum ^ letter.charCodeAt(0), 16777619), 2166136261) >>> 0;
  return () => {
    state = state + 0x6D2B79F5 >>> 0;
    let mixed = Math.imul(state ^ state >>> 15, state | 1);
    mixed ^= mixed + Math.imul(mixed ^ mixed >>> 7, mixed | 61);
    return ((mixed ^ mixed >>> 14) >>> 0) / 4294967296;
  };
}

/** The faults an earlier issue lists that are still in the code. */
export function carriedFaults(files, body) {
  const listed = JSON.parse(/<!-- planted (\[.*\]) -->/u.exec(body ?? "")?.[1] ?? "[]");
  return listed.flatMap(({kind, file, was}) => {
    const index = files.get(file)?.split("\n").findIndex((line) => line.trim() === was) ?? -1;
    return index < 0 || !kinds[kind] ? [] : [{kind, file, index, was, now: kinds[kind][1](was)}];
  });
}

/** The faults one run plants: `carried` first, then every kind in turn, no line twice. */
export function chooseFaults({files, seed, count, reviewed = [], carried = []}) {
  const places = placesFor(files);
  const random = randomFrom(seed);
  const names = Object.keys(kinds).filter((kind) => places[kind].length);
  const chosen = carried.filter((fault) => !isReviewed(fault, reviewed)).slice(0, count);
  const taken = new Set(chosen.map(({file, index}) => `${file}:${index}`));
  for (let turn = 0; chosen.length < count && turn < count * 20; turn++) {
    const kind = names[turn % names.length];
    const {file, index} = places[kind][Math.floor(random() * places[kind].length)];
    if (taken.has(`${file}:${index}`)) continue;
    taken.add(`${file}:${index}`);
    const line = files.get(file).split("\n")[index];
    const fault = {kind, file, index, was: line.trim(), now: kinds[kind][1](line).trim()};
    if (!isReviewed(fault, reviewed)) chosen.push(fault);
  }
  return chosen;
}

/** Whether someone read this fault before and said why it changes nothing. */
export function isReviewed(fault, reviewed) {
  return reviewed.some((entry) => entry.file === fault.file && entry.was === fault.was && entry.now === fault.now);
}

/** Which files import each file, from the compiled code. */
export function importersOf(files) {
  const importers = new Map();
  for (const [file, text] of files) {
    for (const [, target] of text.matchAll(/require\("(\.[^"]+)"\)/gu)) {
      const base = path.posix.join(path.posix.dirname(file), target);
      const found = [base, `${base}.js`, `${base}/index.js`].find((candidate) => files.has(candidate));
      if (found) importers.set(found, [...importers.get(found) ?? [], file]);
    }
  }
  return importers;
}

/** The files a change to `file` can reach, nearest first. */
export function reachedFrom(file, importers) {
  const reached = new Set([file]);
  for (const next of reached) {
    for (const importer of importers.get(next) ?? []) if (importer !== "index.js") reached.add(importer);
  }
  return [...reached];
}

/** What the weekly issue says, or null when every fault was noticed. */
export function reportFor(results) {
  const missed = results.filter((result) => result.noticedBy === null);
  if (!missed.length) return null;
  return [`${results.length} small mistakes were planted in the backend, one at a time. ` +
    `Tests noticed ${results.length - missed.length}. No test noticed these:`, "",
  ...missed.map(({file, kind, was, now}) =>
    `- \`functions/src/${file.replace(/\.js$/u, ".ts")}\`: ${kind}\n  - was \`${short(was)}\`\n  - became \`${short(now)}\``), "",
  "For each one, add the case that would have caught it. If the change makes no difference to anyone, " +
    `say why in \`${reviewedPath}\`. If nobody needs the code, remove it. The next run tries these again ` +
    "before it plants new ones. Guide: docs/testing/planted_faults.md.", "",
  `<!-- planted ${JSON.stringify(missed.map(({kind, file, was}) => ({kind, file, was}))).replaceAll("-->", "--\\u003e")} -->`].join("\n");
}

const short = (line) => (line.length > 160 ? `${line.slice(0, 157)}...` : line).replaceAll("`", "'");

/** This week, as 2026-W52: the default seed, so each week plants new faults. */
export function weekOf(date) {
  const thursday = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate() + 4 - (date.getUTCDay() || 7)));
  const week = Math.ceil(((thursday - Date.UTC(thursday.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
  return `${thursday.getUTCFullYear()}-W${String(week).padStart(2, "0")}`;
}

function readCompiled() {
  const files = new Map();
  for (const entry of fs.readdirSync(libDir, {recursive: true, withFileTypes: true})) {
    if (!entry.isFile() || !entry.name.endsWith(".js")) continue;
    const full = path.join(entry.parentPath, entry.name);
    files.set(path.relative(libDir, full).split(path.sep).join("/"), fs.readFileSync(full, "utf8"));
  }
  return files;
}

function plant({count, seed, shard, shards, carry, out}) {
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Start a Firestore emulator first (FIRESTORE_EMULATOR_HOST).");
  const require = createRequire(import.meta.url);
  const {verdict} = require(path.join(functionsDir, "test/sweep/verdict.cjs"));
  const sweepReviewed = require(path.join(functionsDir, "test/sweep/reviewed.json"));
  const waysIn = require(path.join(functionsDir, "test/sweep/ways_in.json"));
  const reviewed = JSON.parse(fs.readFileSync(path.join(repoRoot, reviewedPath), "utf8")).faults;
  const files = readCompiled();
  const importers = importersOf(files);
  const carried = carry ? carriedFaults(files, oldestOpen(issues().listOpen(), issueTitle)?.body) : [];
  const answers = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "planted-")), "sweep.json");

  const unitEnv = {...process.env};
  delete unitEnv.FIRESTORE_EMULATOR_HOST;
  const passes = (tests, env) => !tests.length || spawnSync(process.execPath,
    ["--test", "--test-concurrency=2", "--test-timeout=60000", ...tests.map((test) => `lib/${test}`)],
    {cwd: functionsDir, env, timeout: 240000, stdio: "ignore"}).status === 0;
  const sweep = (names) => {
    if (!names.length) return [];
    fs.rmSync(answers, {force: true});
    spawnSync(process.execPath, ["test/sweep/sweep.cjs", `--only=${names.join(",")}`, `--out=${answers}`],
      {cwd: functionsDir, env: process.env, timeout: 200000, stdio: "ignore"});
    return fs.existsSync(answers) ? verdict(JSON.parse(fs.readFileSync(answers, "utf8")).rows, sweepReviewed) :
      ["The sweep did not finish."];
  };
  const callables = (reached) => {
    const names = new Set();
    for (const file of reached) {
      if (/\.test\./u.test(file)) continue;
      const text = files.get(file);
      for (const [, name] of text.matchAll(/exports\.(\w+) = (?!void)/gu)) {
        if (name in waysIn || sweepReviewed.inStories.includes(name) ||
            new RegExp(`exports\\.${name} = [^;]*?([cC]allable|onCall)\\)?\\(`, "u").test(text)) names.add(name);
      }
    }
    return [...names].slice(0, 8);
  };

  const chosen = chooseFaults({files, seed, count: count * shards, reviewed, carried}).filter((_, turn) => turn % shards === shard);
  const results = [];
  for (const fault of chosen) {
    const target = path.join(libDir, fault.file);
    const text = files.get(fault.file);
    const lines = text.split("\n");
    lines[fault.index] = kinds[fault.kind][1](lines[fault.index]);
    const reached = reachedFrom(fault.file, importers);
    const tests = reached.filter((file) => file.endsWith(".test.js") && !/\.rules\./u.test(file));
    const ways = [
      ["a unit test", () => passes(tests.filter((file) => !file.includes(".emulator.")).slice(0, 40), unitEnv)],
      ["a database test", () => passes(tests.filter((file) => file.includes(".emulator.")).slice(0, 6), process.env)],
      ["the Function sweep", () => sweep(callables(reached)).length === 0],
    ];
    const during = (work) => {
      try {
        fs.writeFileSync(target, lines.join("\n"));
        return work();
      } finally {
        fs.writeFileSync(target, text);
      }
    };
    let noticedBy = null;
    if (during(() => spawnSync(process.execPath, ["--check", target]).status !== 0)) continue;
    for (const [name, passesNow] of ways) {
      // A check that fails without the fault too noticed nothing.
      if (!during(passesNow) && passesNow()) {
        noticedBy = name;
        break;
      }
    }
    results.push({...fault, noticedBy});
    console.log(`${noticedBy ? `noticed by ${noticedBy}` : "NOT NOTICED"}: ${fault.file} ${fault.kind}`);
  }
  if (out) fs.writeFileSync(out, results.map((result) => `${JSON.stringify(result)}\n`).join(""));
  return results;
}

function main(argv) {
  const value = (flag, fallback) => argv.includes(flag) ? argv[argv.indexOf(flag) + 1] : fallback;
  if (argv.includes("--report")) {
    const results = argv.filter((word) => !word.startsWith("--")).flatMap((file) =>
      fs.readFileSync(file, "utf8").split("\n").filter(Boolean).map((line) => JSON.parse(line)));
    if (!results.length) throw new Error("No planted fault was tried, so this says nothing.");
    const body = reportFor(results);
    console.log(body ?? `Tests noticed all ${results.length} planted mistakes.`);
    if (argv.includes("--issue")) console.log(`Issue: ${keepIssue(issues(), {title: issueTitle, body})}.`);
    return 0;
  }
  const count = Number(value("--plant", "0"));
  const [shard, shards] = value("--shard", "0/1").split("/").map(Number);
  if (!Number.isInteger(count) || count < 1 || !(shard < shards)) {
    console.error("Usage: node tool/audit/planted_faults.mjs --plant <count> [--seed <text>] [--shard 0/2] [--carry] [--out <file>]\n" +
      "       node tool/audit/planted_faults.mjs --report <file...> [--issue]");
    return 64;
  }
  plant({count, seed: value("--seed", weekOf(new Date())), shard, shards, carry: argv.includes("--carry"), out: value("--out")});
  return 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
