import assert from "node:assert/strict";
import test from "node:test";

import {isPromise, joinArb, near, plan, renameUses, sharedName} from "./join_same_words.mjs";

const note = (surface, audience = "host") => ({description: "Where.", "x-audience": audience, "x-owner": "product", "x-surface": surface});
const arbOf = (rows) => Object.fromEntries(rows.flatMap(([key, text, surface, audience]) =>
  [[key, text], [`@${key}`, note(surface, audience)]]));
const write = (arb) => `{\n${Object.entries(arb).map(([key, value]) => `  ${JSON.stringify(key)}: ${JSON.stringify(value)}`).join(",\n")}\n}\n`;

test("a shared name wins, one surface keeps its shortest, others get a name from the words", () => {
  const {joins} = plan(arbOf([
    ["sharedActionTryAgain", "Try again", "shared", "shared"],
    ["hostSalesRetry", "Try again", "sales"],
    ["hostFormsNoName", "No name", "forms"],
    ["hostFormsPersonNoName", "No name", "forms"],
    ["hostDoorSkip", "Skip it", "door"],
    ["guestSkip", "Skip it", "home", "consumer"],
  ]));
  assert.deepEqual(joins.map(({to, from}) => [to, from]), [
    ["sharedActionTryAgain", ["hostSalesRetry"]],
    ["hostFormsNoName", ["hostFormsPersonNoName"]],
    ["sharedSkipIt", ["hostDoorSkip", "guestSkip"]],
  ]);
});

test("a heading, a word with two meanings and a promise stay apart", () => {
  const {joins, left} = plan(arbOf([
    ["hostAddPersonTitle", "Add person", "people"],
    ["hostAddPerson", "Add person", "people"],
    ["hostDoorOpen", "Open", "door"],
    ["hostFileOpen", "Open", "forms"],
    ["hostRefundA", "We refund you in full.", "sales"],
    ["hostRefundB", "We refund you in full.", "sales"],
  ]));
  assert.deepEqual(joins, []);
  assert.deepEqual(left.map(({reason}) => reason), ["two meanings", "a promise"]);
  assert.equal(isPromise("Price"), false);
});

test("the .arb keeps one entry with its note, and every other stays as written", () => {
  const arb = arbOf([
    ["sharedActionDone", "Done", "shared", "shared"],
    ["hostDoorSkip", "Skip it", "door"],
    ["guestSkip", "Skip it", "home", "consumer"],
    ["hostLast", "The last one", "door"],
  ]);
  const joined = JSON.parse(joinArb(write(arb), arb, plan(arb).joins));
  assert.deepEqual(Object.keys(joined), [
    "sharedActionDone", "@sharedActionDone", "sharedSkipIt", "@sharedSkipIt", "hostLast", "@hostLast",
  ]);
  assert.equal(joined["@sharedSkipIt"]["x-audience"], "shared");
  assert.deepEqual(plan(joined).joins, []);
});

test("only a name read from the words changes", () => {
  const renames = new Map([["exploreMap", "sharedMap"]]);
  const rename = (source) => renameUses(source, renames);
  for (const receiver of ["l10n", "context.l10n", "widget.l10n", "_l10n", "l", "AppLocalizationsEn()", "context\n        .l10n\n        "]) {
    assert.equal(rename(`x(${receiver}.exploreMap)`), `x(${receiver}.sharedMap)`);
  }
  assert.equal(rename("'${l10n.exploreMap}'"), "'${l10n.sharedMap}'");
  for (const other of ["case 'app.exploreMap':", "Kind.exploreMap", "exploreMap: 1", "label.exploreMap"]) {
    assert.equal(rename(other), other);
  }
});

test("names come from what is said, and near twins are listed", () => {
  assert.equal(sharedName("{count, plural, =1{1 day} other{{count} days}}", false), "sharedCountDays");
  assert.equal(sharedName("Saving…", false), "sharedSavingEllipsis");
  assert.equal(near({a: "Link copied.", b: "Link copied", c: "Link"}).length, 1);
});
