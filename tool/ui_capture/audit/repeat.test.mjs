import assert from "node:assert/strict";
import test from "node:test";
import {copyKey, datesIn, expandMessage, loadCopy} from "./lib/repeat.mjs";
import {loadRules} from "./lib/rules.mjs";
import {scoreMeasurement} from "./lib/score.mjs";

const {rules} = loadRules();
const copy = new Set(["Coming up", "Your night at {title}", "Open until {when}, then read-only", "{count, plural, =1{1 place left} other{{count} places left}}"]
  .flatMap(expandMessage).map(copyKey));

/**
 * A page from nested pieces: `[name, ...children]` is a piece, a string is a
 * visible text run and `{hid: "text"}` one that nothing paints.
 */
function page(...nodes) {
  const pieces = [];
  const texts = [];
  let y = 40;
  const visit = (node, parent) => {
    if (Array.isArray(node)) {
      const i = pieces.length;
      pieces.push({i, n: node[0], p: parent, r: [0, y, 390, 40]});
      for (const child of node.slice(1)) visit(child, i);
      return;
    }
    const hid = typeof node === "object";
    texts.push({o: parent, r: [20, y += 24, 300, 20], s: 15, w: 400, f: "", c: "", t: hid ? node.hid : node, ...(hid ? {hid} : {})});
  };
  for (const node of nodes) visit(node, -1);
  return {w: 390, h: 812, pieces, texts, boxes: []};
}

const repeats = (...nodes) => scoreMeasurement(page(...nodes), rules, {app: "consumer", copy}).findings.repeat
  .map(x => `${x.kind} ${x.label} x${x.value}`);

const heading = name => ["CatchStack", ["CatchText", name]];
const facts = ["CatchListSection", ["CatchIndexRow", "Bandra Dawn Club"], ["CatchIndexRow", "Thu 13 Jun", "7:30 PM to 9:30 PM"], ["CatchIndexRow", "Carter Road Amphitheatre"]];

test("an event named in the bar, on the poster and in the heading is found", () => {
  assert.deepEqual(
    repeats(["CatchTopBar", "Thursday Evening Run"], ["CatchPosterImage", "Thursday Evening Run"], heading("Thursday Evening Run"), facts),
    ["name Thursday Evening Run x3"],
  );
});

test("a bar title that is not painted yet does not count", () => {
  assert.deepEqual(repeats(["CatchTopBar", {hid: "Thursday Evening Run"}], heading("Thursday Evening Run"), facts), []);
});

test("a time with its zone is not a name", () => {
  assert.deepEqual(repeats(["CatchText", "6:30 AM IST"], ["CatchText", "6:30 AM IST"]), []);
});

test("one date in two formats, and a place beside its own row, are repeats", () => {
  assert.deepEqual(
    repeats(["CatchText", "Thursday, June 13"], ["CatchText", "Social run · Carter Road Amphitheatre"], heading("Thursday Evening Run"), facts),
    ["name Carter Road Amphitheatre x2", "date 13 Jun x2"],
  );
});

test("rows of one list count once, and once more with a heading above them", () => {
  const people = ["CatchSectionBody", ["CatchIndexRow", "Rohan Desai", "Mumbai · 31"], ["CatchIndexRow", "Tanvi Shetty", "Mumbai · 29"]];
  assert.deepEqual(repeats(people), []);
  assert.deepEqual(repeats(heading("Mumbai"), people), ["name Mumbai x2"]);
});

test("a row about another date is another event; the page's own date is a repeat", () => {
  const more = (month, day) => ["CatchListSection", ["CatchIndexRow", month, day, "Thursday Evening Run", "Thu, 7:30 PM · Carter Road Amphitheatre"]];
  assert.deepEqual(repeats(heading("Thursday Evening Run"), facts, more("Jun", "20")), []);
  assert.deepEqual(repeats(heading("Thursday Evening Run"), facts, more("Jun", "13")), [
    "name Carter Road Amphitheatre x2",
    "name Thursday Evening Run x2",
  ]);
});

test("the same event in two lists is found once", () => {
  const list = ["CatchListSection", ["CatchIndexRow", "Sunday Walk", "Sun 7 Jun, 8:00 AM"]];
  assert.deepEqual(repeats(list, list), ["record Sunday Walk x2"]);
});

test("a ticket with only a time belongs to the page that names its event", () => {
  assert.deepEqual(
    repeats(["CatchTopBar", "Quiz Night · Fort gate", "Sunday Morning Run"], ["CatchSurface", "Sunday Morning Run", "Sun, 9:20 AM", "Fort gate"]),
    ["name Sunday Morning Run x2", "name Fort gate x2"],
  );
});

test("the app's own wording is not a fact, but a name inside it is", () => {
  assert.deepEqual(repeats(["CatchText", "Coming up"], ["CatchText", "Coming up"], ["CatchText", "11 places left"], ["CatchText", "11 places left"]), []);
  assert.deepEqual(repeats(heading("Monday Run"), ["CatchText", "Your night at Monday Run"]), ["name Monday Run x2"]);
  // The date in "Open until ..." is the chat's, so the row is still this event's.
  assert.deepEqual(repeats(heading("Monday Run"), ["CatchIndexRow", "Monday Run", "Open until Wed, 30 Dec, then read-only"]), ["name Monday Run x2"]);
});

test("controls and sheets are read apart from the page", () => {
  assert.deepEqual(repeats(heading("Bandra Dawn Club"), ["CatchButton", "Follow Bandra Dawn Club"], ["CatchAvatar", "Bandra Dawn Club"]), []);
  assert.deepEqual(repeats(heading("Bandra Dawn Club"), ["CatchSheet", "Bandra Dawn Club"]), []);
  assert.deepEqual(repeats(["CatchSheet", "Bandra Dawn Club", "Bandra Dawn Club"]), ["name Bandra Dawn Club x2"]);
});

test("ICU messages expand to every sentence they can print", () => {
  assert.deepEqual(expandMessage("Hi {name}!"), ["Hi #!"]);
  assert.deepEqual(expandMessage("{count, plural, =0{No one} other{{count} going}} at {place}"), ["No one at #", "# going at #"]);
});

test("dates are read in every order, and copy is compared without its values", () => {
  assert.deepEqual([datesIn("Thu 13 Jun"), datesIn("June 13th, 2026"), datesIn("Jun 7:30")], [["13-6"], ["13-6"], []]);
  assert.equal(copyKey("Open until Wed, 30 Dec, then read-only."), copyKey("Open until #, then read-only"));
});

test("the app's copy file loads", () => {
  assert.ok(loadCopy(rules).size > 1000);
});
