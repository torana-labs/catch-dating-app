#!/usr/bin/env node
// Keeps our own words out of what people read (docs/ui_rules.md, R12). The list
// is plain_words.json beside this file. Each word has the number of messages
// that still use it, in app_en.arb and in what people see of
// copy/structured_domain_copy_en.json. More fails; fewer is fine and only prints a line, so a
// change that removes one stays free to land.
//   node tool/copy/check_plain_words.mjs           check
//   node tool/copy/check_plain_words.mjs --list    also show every message left
//   node tool/copy/check_plain_words.mjs --update  lower the numbers, as each
//                                                  round of rewriting ends
import fs from "node:fs";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";

const arbRelativePath = "packages/l10n/lib/app_en.arb";
const structuredRelativePath = "copy/structured_domain_copy_en.json";
const listRelativePath = "tool/copy/plain_words.json";

/** Notes in the structured copy for whoever builds an event's format. No screen shows them. */
const neverShown =
  /\.(?:attendeePromise|antiPatterns|iterationQuestions|wiringNotes|setupSteps|riskControls|rationale|label|description|target)\.\d+$|^eventSuccess(?:Layer|SocialIntensity|Stage)/u;

/** The structured copy that people see, by its key. */
export function structuredMessages({constants, messages}) {
  return Object.fromEntries(Object.entries({...constants, ...messages})
    .filter(([key]) => key.startsWith("coach.") || key.startsWith("eventPolicy") || !neverShown.test(key))
    .map(([key, {value}]) => [key, value]));
}

/** The words of a message, without its {placeholders} and the names of its plural and select cases. */
export function readableText(message) {
  let at = 0;
  /** Reads up to the brace that closes the text it starts in. */
  const text = () => {
    let words = "";
    while (at < message.length && message[at] !== "}") {
      if (message[at] === "{") words += ` ${argument()} `;
      else words += message[at++];
    }
    return words;
  };
  /** A placeholder says nothing of its own; a plural or a select says the text of its cases. */
  const argument = () => {
    const end = message.slice(at).search(/[,}]/u);
    at = end === -1 ? message.length : at + end;
    let words = "";
    while (at < message.length && message[at] !== "}") {
      if (message[at++] !== "{") continue;
      words += ` ${text()}`;
      at += 1;
    }
    at += 1;
    return words;
  };
  let words = "";
  while (at < message.length) words += message[at] === "}" ? message[at++] : text();
  return words;
}

export function findPlainWords({messages, words}) {
  const texts = Object.entries(messages)
    .filter(([key, value]) => !key.startsWith("@") && typeof value === "string")
    .map(([key, value]) => [key, readableText(value)]);
  return words.map((entry) => {
    const pattern = new RegExp(`\\b(?:${entry.match})\\b`, "iu");
    return {...entry, keys: texts.filter(([, text]) => pattern.test(text)).map(([key]) => key)};
  });
}

export function plainWordProblems(found) {
  return found
    .filter(({left, keys}) => keys.length > left)
    .map(({word, say, left, keys}) =>
      `"${word}" is in ${keys.length} messages; ${left} are allowed. Say ${say}.\n  ${keys.join("\n  ")}`);
}

/** The words whose number can be lowered. */
export function plainWordsLowered(found) {
  return found
    .filter(({left, keys}) => keys.length < left)
    .map(({word, left, keys}) => `"${word}" is down from ${left} to ${keys.length} messages.`);
}

function main(args) {
  const unknown = args.filter((arg) => !["--list", "--update"].includes(arg));
  if (unknown.length > 0) throw new Error(`Unknown option: ${unknown.join(", ")}`);
  const listPath = fromRepo(listRelativePath);
  const list = JSON.parse(fs.readFileSync(listPath, "utf8"));
  const read = (file) => JSON.parse(fs.readFileSync(fromRepo(file), "utf8"));
  const messages = {...read(arbRelativePath), ...structuredMessages(read(structuredRelativePath))};
  const found = findPlainWords({messages, words: list.words});
  if (args.includes("--list")) {
    for (const {word, keys} of found) {
      console.log(`${word} (${keys.length})`);
      for (const key of keys) console.log(`  ${key}: ${messages[key]}`);
    }
  }
  if (args.includes("--update")) {
    const raised = found.filter(({keys, left}) => keys.length > left);
    if (raised.length === 0) {
      let text = fs.readFileSync(listPath, "utf8");
      for (const {word, keys} of found) {
        const start = text.indexOf(`{"word": ${JSON.stringify(word)}`);
        text = text.slice(0, start) + text.slice(start).replace(/"left": \d+/u, `"left": ${keys.length}`);
      }
      fs.writeFileSync(listPath, text);
      console.log("Numbers lowered.");
      return;
    }
  }
  const problems = plainWordProblems(found);
  for (const problem of problems) console.error(problem);
  if (problems.length > 0) {
    process.exitCode = 1;
    return;
  }
  const lowered = plainWordsLowered(found);
  for (const line of lowered) console.log(line);
  if (lowered.length > 0) console.log("Record it with --update, now or when the round of rewriting ends.");
  console.log(`Plain words: ${found.reduce((sum, {keys}) => sum + keys.length, 0)} messages left to rewrite.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  main(process.argv.slice(2));
}
