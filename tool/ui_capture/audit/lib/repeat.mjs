// The repeat check: a name, date or place is shown once per screen. A fact is
// any visible text the app did not write itself, so everything in the app's
// copy files (labels, headings, badges, counts) is left out, and what remains
// comes from the event, organizer, venue or person on the page.
//
// Rows of one list describe different things, so a city on six people's rows
// counts once. A row or card that holds its own name and date is a record of
// its own: one about the page's own event is read with the page, and one about
// another event by itself. A sheet or dialog is read on its own, apart from
// the page it covers. Piece lists and limits come from the rules file.
import fs from "node:fs";
import path from "node:path";
import {repoRoot} from "../../../lib/repo_paths.mjs";

const MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
const MONTH = "(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*";
const DAY = "(\\d{1,2})(?:st|nd|rd|th)?";
const DAY_MONTH = new RegExp(`\\b${DAY}\\s+${MONTH}\\b`, "giu");
const MONTH_DAY = new RegExp(`\\b${MONTH}\\s+${DAY}\\b(?!:)`, "giu");
const MONTH_ONLY = new RegExp(`^${MONTH}$`, "iu");
const DAY_ONLY = /^\d{1,2}$/u;
const WEEKDAY = "(?:mon|tue|wed|thu|fri|sat|sun)[a-z]*";
const TIME = "\\d{1,2}(?:[:.]\\d{2})?\\s*(?:am|pm)|\\d{1,2}:\\d{2}";
// What is left of a run once dates, times and their joining words are gone.
const WHEN = new RegExp(`\\b${DAY}\\s+${MONTH}\\b|\\b${MONTH}\\s+${DAY}\\b|\\b${WEEKDAY}\\b|${TIME}|\\b${MONTH}\\b|\\b(?:to|at|from|until|today|tomorrow|tonight|ist)\\b|\\b20\\d{2}\\b`, "giu");
// Dates, times and numbers: the parts of the app's own wording that vary.
const VALUE = new RegExp(`\\b${DAY}\\s+${MONTH}\\b|\\b${MONTH}\\s+${DAY}\\b|\\b${WEEKDAY}\\b|${TIME}|\\b${MONTH}\\b|[₹$€£]?\\d[\\d.,:]*`, "giu");

const TIMED = new RegExp(`${TIME}|\\b${MONTH}\\s+20\\d{2}\\b`, "iu");

const fold = text => String(text).replace(/\s+/gu, " ").trim().toLowerCase();
const letters = text => (text.match(/\p{L}/gu) ?? []).length;

/** Text with every date, time and number as one `#`, the form copy is compared in. */
export const copyKey = text => fold(text).replace(VALUE, "#").replace(/#(?:[\s,.:–—-]*#)+/gu, "#").replace(/[.!?:]+$/u, "");

/** The plain sentences one ICU message can print, placeholders as `#`. */
export function expandMessage(message) {
  let depth = 0;
  let start = -1;
  const parts = [];
  let last = 0;
  for (let i = 0; i < message.length; i++) {
    if (message[i] === "{" && depth++ === 0) start = i;
    else if (message[i] === "}" && --depth === 0) {
      parts.push(message.slice(last, start), message.slice(start + 1, i));
      last = i + 1;
    }
  }
  parts.push(message.slice(last));
  let out = [""];
  parts.forEach((part, i) => {
    let options = [part];
    if (i % 2) {
      const choice = part.match(/^\s*\w+\s*,\s*(?:plural|select|selectordinal)\s*,([\s\S]*)$/u);
      options = choice ? branches(choice[1]).flatMap(expandMessage) : ["#"];
    }
    out = out.flatMap(head => options.map(option => head + option));
  });
  return out;
}

function branches(body) {
  const out = [];
  let depth = 0;
  let start = 0;
  for (let i = 0; i < body.length; i++) {
    if (body[i] === "{" && depth++ === 0) start = i + 1;
    else if (body[i] === "}" && --depth === 0) out.push(body.slice(start, i));
  }
  return out;
}

/** Every text the app itself can print, as copy keys. */
export function loadCopy(rules, root = repoRoot) {
  const copy = new Set();
  for (const file of rules.repeat.copyFiles) {
    const messages = JSON.parse(fs.readFileSync(path.join(root, file), "utf8"));
    for (const [key, message] of Object.entries(messages)) {
      if (key.startsWith("@") || typeof message !== "string") continue;
      for (const sentence of expandMessage(message)) copy.add(copyKey(sentence));
    }
  }
  return copy;
}

/** `day-month` keys for every full date in `text`. */
export function datesIn(text) {
  const month = name => MONTHS.indexOf(name.slice(0, 3).toLowerCase()) + 1;
  const found = [
    ...[...text.matchAll(DAY_MONTH)].map(m => `${Number(m[1])}-${month(m[2])}`),
    ...[...text.matchAll(MONTH_DAY)].map(m => `${Number(m[2])}-${month(m[1])}`),
  ];
  return [...new Set(found)];
}

/** The names and places in one run: its parts that are neither copy nor time. */
export function namesIn(text, {copy, minLetters, maxWords}) {
  const cut = text.endsWith("…");
  const parts = text.split(/\s+[·•|–—-]\s+|,\s+/u);
  if (cut) parts.pop();
  const whole = fold(text);
  if (copy.has(copyKey(text))) return [];
  return [...new Set(parts.map(fold))].filter(part =>
    letters(part) >= minLetters &&
    part.split(" ").length <= maxWords &&
    !(part === whole && /[.!?]$/u.test(part)) &&
    !copy.has(copyKey(part)) &&
    // "Monday Run" is a name, "Monday, 7 PM" is not.
    letters(part.replace(WHEN, "")) >= 3);
}

const holds = (text, fact) => {
  const at = text.indexOf(fact);
  if (at < 0) return false;
  const edge = c => c === undefined || !/[\p{L}\p{N}]/u.test(c);
  return edge(text[at - 1]) && edge(text[at + fact.length]);
};

/** Repeated facts in an indexed measurement, as findings without `check`. */
export function repeatedFacts(d, rules, copy) {
  const R = rules.repeat;
  const limits = {copy, minLetters: R.minLetters, maxWords: R.maxWords};
  const chain = o => {
    const out = [];
    for (let p = d.byId.get(o); p; p = d.byId.get(p.p)) out.push(p);
    return out;
  };

  // Every run that can carry a fact, with the layer it is on and the rows and
  // cards it is in, the innermost first.
  const runs = [];
  for (const t of d.texts) {
    if (t.hid || !(t.r[2] > 0 && t.r[3] > 0)) continue;
    const up = chain(t.o);
    if (up.some(p => R.skipPieces.includes(p.n))) continue;
    const boxes = up.filter(p => R.records.includes(p.n));
    const above = boxes.length ? up.slice(up.indexOf(boxes[0]) + 1) : [];
    const sentence = copy.has(copyKey(t.t)) && letters(t.t.replace(WHEN, "")) >= R.minLetters;
    runs.push({
      t,
      text: fold(t.t),
      layer: up.find(p => rules.pieces.layers.includes(p.n))?.i ?? -1,
      boxes: boxes.map(p => p.i),
      row: boxes[0]?.i ?? null,
      list: above.find(p => R.lists.includes(p.n))?.i ?? null,
      names: namesIn(t.t, limits),
      // A sentence of the app's own, such as "Open until 30 Dec", dates nothing.
      dates: sentence ? [] : datesIn(t.t),
      sentence,
    });
  }

  // A row or card with a name and a date or time of its own is a record. A run
  // belongs to the innermost one around it.
  const records = new Map();
  for (const box of new Set(runs.flatMap(r => r.boxes))) {
    const own = runs.filter(r => r.boxes.includes(box));
    const dates = new Set(own.flatMap(r => r.dates));
    const month = own.find(r => MONTH_ONLY.test(r.text));
    const day = own.find(r => DAY_ONLY.test(r.text));
    if (month && day) for (const date of datesIn(`${day.text} ${month.text}`)) dates.add(date);
    if (!dates.size && !own.some(r => !r.sentence && TIMED.test(r.text))) continue;
    const title = own.find(r => r.names.length);
    if (title) records.set(box, {title, name: title.names[0], dates, layer: title.layer});
  }
  for (const r of runs) r.record = r.boxes.find(box => records.has(box)) ?? null;

  const out = [];
  const add = (kind, label, shown) => out.push({kind, label, value: shown.length, piece: kind, rects: shown.map(r => r.t.r)});
  const labelOf = (fact, run) => {
    const plain = run.t.t.replace(/\s+/gu, " ").trim();
    const at = plain.toLowerCase().indexOf(fact);
    return plain.slice(at, at + fact.length);
  };
  // The rows of one list describe different things: they count as the row that
  // shows the fact most often.
  const perList = shown => {
    const rows = new Map();
    for (const r of shown) if (r.row !== null && r.list !== null) rows.set(r.row, [...(rows.get(r.row) ?? []), r]);
    const fullest = new Map();
    for (const row of rows.values()) if (row.length > (fullest.get(row[0].list)?.length ?? 0)) fullest.set(row[0].list, row);
    return shown.filter(r => r.row === null || r.list === null || fullest.get(r.list).includes(r));
  };
  // The app's own sentence around a fact, such as "Your night at {event}".
  const says = (run, fact) => {
    if (run.text === fact || !holds(run.text, fact) || /[.!?]$/u.test(run.text)) return false;
    const around = copyKey(run.text.replace(fact, "0"));
    return letters(around) >= R.minLetters && copy.has(around);
  };
  const once = group => {
    // The longest facts first, so a name inside a longer repeated name is not
    // counted again.
    const taken = [];
    for (const fact of [...new Set(group.flatMap(r => r.names))].sort((a, b) => b.length - a.length)) {
      const shown = perList(group.filter(r => r.names.includes(fact) || says(r, fact)));
      if (shown.length < 2 || taken.some(t => t.length >= shown.length && shown.every(r => t.includes(r)))) continue;
      taken.push(shown);
      add("name", labelOf(fact, group.find(r => r.names.includes(fact))), shown);
    }
    for (const date of new Set(group.flatMap(r => r.dates))) {
      const shown = perList(group.filter(r => r.dates.includes(date)));
      const [day, month] = date.split("-");
      if (shown.length > 1) add("date", `${day} ${MONTHS[month - 1].replace(/^./u, c => c.toUpperCase())}`, shown);
    }
  };

  for (const layer of new Set(runs.map(r => r.layer))) {
    const page = runs.filter(r => r.layer === layer && r.record === null);
    const pageNames = new Set(page.flatMap(r => r.names));
    const pageDates = new Set(page.flatMap(r => r.dates));
    const others = new Map();
    for (const [box, record] of records) {
      // A card around one row is that row's record, not a second one.
      if (record.layer !== layer || record.title.record !== box) continue;
      const own = runs.filter(r => r.record === box);
      // A card about the page's own event is part of the page: it has the same
      // name and no other date, or its title says the page's name.
      const sameDate = !record.dates.size || [...record.dates].some(date => pageDates.has(date));
      const said = [...pageNames].some(name => says(record.title, name));
      if ((pageNames.has(record.name) && sameDate) || (said && (sameDate || !pageDates.size))) page.push(...own);
      else {
        once(own);
        for (const date of record.dates) {
          const key = `${record.name}|${date}`;
          if (others.has(key)) add("record", labelOf(record.name, record.title), [others.get(key), record.title]);
          else others.set(key, record.title);
        }
      }
    }
    once(page);
  }
  return out;
}
