#!/usr/bin/env node
// Gives a sentence that stands under several names in app_en.arb one name.
//
//   node tool/copy/join_same_words.mjs            says what it would do
//   node tool/copy/join_same_words.mjs --list     the same, name by name
//   node tool/copy/join_same_words.mjs --near     sentences that differ only in
//                                                 a full stop, a capital or a dash
//   node tool/copy/join_same_words.mjs --write    does it: app_en.arb and every
//                                                 Dart file that uses the names
//
// It can run again on any later version. After --write: generate the words
// (node packages/l10n/generate.mjs), then analyze.
//
// Which name stays: one that is already shared; else, when all of them are on
// one surface, the shortest; else a new shared name made of the words.
//
// What stays apart: a heading and the button or label with the same words, as
// they may part later; the words in `apart`, which mean two things; a sentence
// about money, consent or privacy; and a name that something other than Dart
// reads.

import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {brand} from "../../packages/brand/index.mjs";

const arbPath = "packages/l10n/lib/app_en.arb";

/** The same letters, two meanings: a verb and a noun, or a place and a state. */
export const apart = new Set([
  "A guest", "Activity", "Add group", "Answer", "Answers", "Arrivals", "Arrived", "Ask",
  "Check-in", "Done", "Door", "Easy", "Event question", "Failed", "Finish", "First event", "Free",
  "Group", "Help", "Home", "In", "Invite", "Keep together", "Later", "Leave", "Left",
  "Left out", "Live", "Message", "New", "Next", "No answer", "None", "Now", "Offer", "On",
  "Open", brand.name, "Pending", "Pick", "Pinned", "Place", "Preview", "Program", "Ready", "Read",
  "Reply", "Report", "Review", "Room", "Running", "Saved", "Saved.", "Schedule", "Send it",
  "Set up", "Show", "Show guests", "Somewhere else", "Stop", "Then", "Tickets", "To",
  "Update now", "Value", "Venue", "Waiting", "What guests see", "What’s included", "When",
  "Where to", "You", "Your plan", "Your team", "s", "–",
]);

/** Names whose words are right only where they stand. */
export const keep = new Set([
  // They cancel the offer or the request, not what is open.
  "companionRequestCancel", "hostFormsOfferCancel",
]);

const promise = /\b(refund|pay|paid|paying|payment|charge|price|money|fee|consent|agree|privacy|terms|policy|whatsapp|delete|gender|upi|card)/iu;
const heading = /(Title|Heading|Kicker|Eyebrow|TopBar|Header)(?![a-z])/u;
/** What the words are read from. A name after anything else is somebody else's. */
const readFromWords = /(?:^|[^\w$.'"])(?:[\w$]+[?!]?\s*\.\s*)*(?:_?l10n|l|_?words|AppLocalizations\w*\(\))[!?]?\s*\.{1,2}\s*$/u;
const identifier = /[A-Za-z_$][\w$]*/gu;
const generated = /(^|\/)(generated|build|\.dart_tool)\/|\.(g|freezed|gr|mocks|directories\.g)\.dart$/u;

const words = (text) => text.replace(/\{[^{}]*\}/gu, " ").match(/[\p{L}\p{N}’']+/gu) ?? [];

/** Whether a sentence makes a promise, so two places never share it. */
export const isPromise = (text) => promise.test(text) && (words(text).length > 3 || /[.!?]$/u.test(text));

/** The entries of an .arb as they are written, in order. */
export function readEntries(source) {
  const entries = new Map();
  const line = /^ {2}"(@?[^"]+)": /gmu;
  const starts = [...source.matchAll(line)];
  starts.forEach((match, index) => {
    const end = starts[index + 1]?.index ?? source.lastIndexOf("}");
    entries.set(match[1], source.slice(match.index, end));
  });
  return entries;
}

/** `sharedCheckYourConnectionAndTryAgain` from the words, `sharedCountDays` from a plural. */
export function sharedName(text, isHeading) {
  const spoken = text
    .replace(/\{\w+, plural,.*other\{((?:[^{}]|\{[^{}]*\})*)\}\}/gu, "$1")
    .replace(/[{}]/gu, " ");
  const name = words(spoken).slice(0, 6).map((word) => {
    const plain = word.replace(/[^\p{L}\p{N}]/gu, "");
    return plain.charAt(0).toUpperCase() + plain.slice(1);
  }).join("");
  return `shared${name || "Words"}${text.endsWith("…") ? "Ellipsis" : ""}${isHeading ? "Title" : ""}`;
}

export function plan(arb, {isHeld = () => false} = {}) {
  const groups = new Map();
  const left = [];
  for (const [key, text] of Object.entries(arb)) {
    if (key.startsWith("@") || typeof text !== "string") continue;
    const note = arb[`@${key}`] ?? {};
    const id = JSON.stringify([text, heading.test(key), note.placeholders ?? {}]);
    groups.set(id, [...(groups.get(id) ?? []), key]);
  }
  const joins = [];
  const taken = new Set(Object.keys(arb));
  for (const [id, all] of groups) {
    if (all.length < 2) continue;
    const [text, isHeading] = JSON.parse(id);
    const reason = apart.has(text) ? "two meanings" : isPromise(text) ? "a promise" : null;
    if (reason) {
      left.push({text, keys: all, reason});
      continue;
    }
    const held = all.filter((key) => keep.has(key) || isHeld(key));
    if (held.length) left.push({text, keys: held, reason: "read elsewhere"});
    const keys = all.filter((key) => !held.includes(key));
    if (keys.length < 2) continue;
    const surfaces = new Set(keys.map((key) => arb[`@${key}`]?.["x-surface"]));
    const byLength = [...keys].sort((a, b) => a.length - b.length || a.localeCompare(b));
    const shared = byLength.find((key) => key.startsWith("shared"));
    let to = shared ?? (surfaces.size === 1 ? byLength[0] : sharedName(text, isHeading));
    for (let number = 2; !keys.includes(to) && taken.has(to); number += 1) {
      to = `${sharedName(text, isHeading)}${number}`;
    }
    taken.add(to);
    joins.push({text, to, from: keys.filter((key) => key !== to), isNew: !keys.includes(to)});
  }
  return {joins, left};
}

/** Sentences that are the same but for capitals, dashes and the last stop. */
export function near(arb) {
  const groups = new Map();
  for (const [key, text] of Object.entries(arb)) {
    if (key.startsWith("@") || typeof text !== "string") continue;
    const plain = text.toLowerCase().replace(/[.…!]+$/u, "").replace(/[-–—]/gu, " ").replace(/[,]/gu, "").trim();
    if (!plain) continue;
    const texts = groups.get(plain) ?? new Map();
    texts.set(text, [...(texts.get(text) ?? []), key]);
    groups.set(plain, texts);
  }
  return [...groups.values()].filter((texts) => texts.size > 1);
}

/** Whether the name at [index] is read from the words, as in `l10n.name`. */
const isUse = (source, index) => readFromWords.test(source.slice(Math.max(0, index - 80), index));

/** [source] with the names read from the words changed, and nothing else. */
export function renameUses(source, renames) {
  return source.replace(identifier, (name, index) =>
    renames.has(name) && isUse(source, index) ? renames.get(name) : name);
}

function joinedNote(arb, {to, from, isNew}) {
  const all = isNew ? from : [to, ...from];
  const note = {...arb[`@${all[0]}`]};
  const audiences = new Set(all.map((key) => arb[`@${key}`]?.["x-audience"]));
  if (isNew) {
    note.description = `The same words in ${from.length} places. One of them: ${note.description ?? from[0]}`;
    note["x-surface"] = "shared";
  }
  if (isNew || audiences.size > 1) note["x-audience"] = "shared";
  return note;
}

/** The .arb with every join made: names out, notes out, shared ones after the others. */
export function joinArb(source, arb, joins) {
  const entries = readEntries(source);
  const added = [];
  for (const join of joins) {
    const raw = entries.get(join.isNew ? join.from[0] : join.to);
    const note = `  ${JSON.stringify(`@${join.to}`)}: ${JSON.stringify(joinedNote(arb, join))},\n`;
    if (join.isNew) {
      added.push(raw.replace(/^ {2}"[^"]+"/u, () => `  ${JSON.stringify(join.to)}`).replace(/,?\n$/u, ",\n") + note);
    } else if (JSON.stringify(joinedNote(arb, join)) !== JSON.stringify(arb[`@${join.to}`])) {
      entries.set(`@${join.to}`, note);
    }
    for (const key of join.from) {
      entries.delete(key);
      entries.delete(`@${key}`);
    }
  }
  const order = [...entries];
  const last = order.findLastIndex(([key]) => key.startsWith("@shared"));
  const body = [
    ...order.slice(0, last + 1).map(([, raw]) => raw),
    ...added,
    ...order.slice(last + 1).map(([, raw]) => raw),
  ].join("");
  const head = source.slice(0, source.indexOf('  "'));
  return `${head}${body.trimEnd().replace(/,$/u, "")}\n}\n`;
}

function main(args) {
  const unknown = args.filter((arg) => !["--list", "--near", "--write"].includes(arg));
  if (unknown.length) throw new Error(`Unknown option: ${unknown.join(", ")}`);
  const source = fs.readFileSync(arbPath, "utf8");
  const arb = JSON.parse(source);
  if (args.includes("--near")) {
    for (const texts of near(arb)) {
      console.log([...texts].map(([text, keys]) => `${JSON.stringify(text)} ${keys.join(", ")}`).join("\n"), "\n");
    }
    return;
  }

  const files = execFileSync("git", ["ls-files", "-z"], {encoding: "utf8", maxBuffer: 1 << 28}).split("\0")
    .filter((file) => file && file !== arbPath && !generated.test(file) && !file.startsWith("tool/copy/join_same_words"));
  const names = new Set(Object.keys(arb).filter((key) => !key.startsWith("@")));
  const users = new Map();
  const held = new Set();
  for (const file of files) {
    const isDart = file.endsWith(".dart");
    if (!isDart && !/\.(json|mjs|js|ts|tsx|ya?ml|swift|kt|xml|strings|plist|py|sh)$/u.test(file)) continue;
    if (!fs.existsSync(file)) continue;
    const text = fs.readFileSync(file, "utf8");
    for (const match of text.matchAll(identifier)) {
      if (!names.has(match[0])) continue;
      if (isDart && isUse(text, match.index)) {
        users.set(file, text);
      } else if (!/^[a-z]+$/u.test(match[0])) {
        held.add(match[0]);
      }
    }
  }

  const {joins, left} = plan(arb, {isHeld: (key) => held.has(key) || /^[a-z]+$/u.test(key)});
  const gone = joins.reduce((sum, join) => sum + join.from.length, 0) - joins.filter((join) => join.isNew).length;
  if (args.includes("--list")) {
    for (const {text, to, from, isNew} of joins) {
      console.log(`${JSON.stringify(text)}\n  ${isNew ? "new " : ""}${to} <- ${from.join(", ")}`);
    }
    for (const {text, keys, reason} of left) console.log(`${JSON.stringify(text)}\n  left, ${reason}: ${keys.join(", ")}`);
  }
  console.log(`${joins.length} sentences get one name, ${gone} names fewer; ${left.length} stay as they are.`);
  if (!args.includes("--write")) return;

  const renames = new Map(joins.flatMap(({to, from}) => from.map((key) => [key, to])));
  const changed = [];
  for (const [file, text] of users) {
    const next = renameUses(text, renames);
    if (next === text) continue;
    fs.writeFileSync(file, next);
    changed.push(file);
  }
  fs.writeFileSync(arbPath, joinArb(source, arb, joins));
  if (changed.length) execFileSync("dart", ["format", ...changed], {stdio: "ignore"});
  console.log(`Changed ${changed.length} Dart files.`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main(process.argv.slice(2));
}
