import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {findPlainWords, plainWordProblems, readableText} from "./check_plain_words.mjs";

const roster = {word: "roster", match: "rosters?", say: "guest list"};
const messages = {
  title: "Your roster",
  "@title": {description: "The roster title."},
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

test("finds a word in any case, and skips descriptions and placeholders", () => {
  const [found] = findPlainWords({messages, words: [{...roster, left: 3}]});
  assert.deepEqual(found.keys, ["title", "nested", "before"]);
});

test("fails when a word is added, and when a lower number is not recorded", () => {
  const problems = (left) => plainWordProblems(findPlainWords({messages, words: [{...roster, left}]}));
  assert.deepEqual(problems(3), []);
  assert.match(problems(2)[0], /Say guest list/u);
  assert.match(problems(4)[0], /--update/u);
});

test("the list names each word once, with something to say instead", () => {
  const {words} = JSON.parse(fs.readFileSync(new URL("./plain_words.json", import.meta.url), "utf8"));
  assert.equal(new Set(words.map(({word}) => word)).size, words.length);
  for (const {word, match, say, left} of words) {
    assert.ok(word && say && Number.isInteger(left), word);
    assert.doesNotThrow(() => new RegExp(match, "iu"));
  }
});
