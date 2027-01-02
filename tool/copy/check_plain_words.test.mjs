import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {findPlainWords, plainWordProblems, plainWordsLowered, readableText, structuredMessages} from "./check_plain_words.mjs";

const roster = {word: "roster", match: "rosters?", say: "guest list"};
const titleKey = "title";
const messages = {
  [titleKey]: "Your roster",
  [`@${titleKey}`]: {description: "The roster title."},
  count: "{roster, plural, =1{1 guest} other{{roster} guests}}",
  nested: "{count, plural, =1{1 roster} other{{count} Rosters}}",
  before: "Open the roster {name}",
  other: "Guest list",
};

test("reads the words of a message and not its placeholders", () => {
  assert.match(readableText(messages.before), /Open the roster/u);
  assert.doesNotMatch(readableText(messages.count), /roster|plural|other/u);
  assert.match(readableText(messages.nested), /1 roster .*Rosters/u);
});

test("reads the text of every case, and never a case's name", () => {
  const read = (message) => readableText(message).trim().split(/\s+/u).join(" ");
  assert.equal(read("{status, select, cancelled{Canceled} other{We can’t tell yet}}"), "Canceled We can’t tell yet");
  assert.equal(read("{a, plural, =0{No {b, select, x{late} other{new}} ones} other{{a} guests}} left"), "No late new ones guests left");
  assert.equal(read("On {day, date, yMMMd}"), "On");
});

test("finds a word in any case, and skips descriptions and placeholders", () => {
  const [found] = findPlainWords({messages, words: [{...roster, left: 3}]});
  assert.deepEqual(found.keys, ["title", "nested", "before"]);
});

test("fails when a word is added, and only says so when one is gone", () => {
  const found = (left) => findPlainWords({messages, words: [{...roster, left}]});
  assert.deepEqual(plainWordProblems(found(3)), []);
  assert.deepEqual(plainWordsLowered(found(3)), []);
  assert.match(plainWordProblems(found(2))[0], /Say guest list/u);
  assert.deepEqual(plainWordProblems(found(4)), []);
  assert.match(plainWordsLowered(found(4))[0], /from 4 to 3/u);
});

test("the list names each word once, with something to say instead", () => {
  const {words} = JSON.parse(fs.readFileSync(new URL("./plain_words.json", import.meta.url), "utf8"));
  assert.equal(new Set(words.map(({word}) => word)).size, words.length);
  for (const {word, match, say, left} of words) {
    assert.ok(word && say && Number.isInteger(left), word);
    assert.doesNotThrow(() => new RegExp(match, "iu"));
  }
});

test("reads the structured copy people see, and not the notes beside it", () => {
  const value = "Your roster";
  const shown = structuredMessages({
    constants: {eventSuccessPromptOpenFormat: {value}, eventSuccessLayerSafetyLabel: {value}},
    messages: {
      "coach.analyze.rationale.1": {value},
      "library.dinner.summary.1": {value},
      "library.dinner.wiringNotes.1": {value},
    },
  });
  assert.deepEqual(Object.keys(shown), ["eventSuccessPromptOpenFormat", "coach.analyze.rationale.1", "library.dinner.summary.1"]);
});
