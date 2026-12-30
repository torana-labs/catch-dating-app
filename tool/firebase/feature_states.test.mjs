import assert from "node:assert/strict";
import test from "node:test";

import {callablesWithoutClient, compareLive, constantValue, evaluateFeatureStates, formatList,
  hardCodedOff, issueBody, keptForFeatures} from "./feature_states.mjs";

const off = {id: "text-help", title: "Help by text", for: "guests", state: "off", why: "No provider.",
  next: "Choose one.", waitingOn: "provider", review: "2027-01-31", gates: ["param:TEXT_ENABLED", "function:sendText"]};
const on = {id: "receipts", title: "A receipt", for: "guests", state: "on",
  gates: ["param:RECEIPT_ENABLED", "constant:a.ts#RECEIPTS_ENABLED"]};
const unfinished = {...off, id: "pay", state: "unfinished", gates: ["callable:askToPay"], code: "b.ts"};
const state = (changes = {}) => ({
  list: {version: 1, notFeatures: {HELP_URL: "A page address."}, features: [off, on, unfinished]},
  switches: ["TEXT_ENABLED", "RECEIPT_ENABLED", "HELP_URL"], dormant: ["sendText"],
  exports: ["sendText", "askToPay"], hardCodedOff: [], withoutClient: ["askToPay"], keptFor: {pay: "b.ts"},
  readFile: (file) => ({"a.ts": "export const RECEIPTS_ENABLED = true;", "b.ts": ""})[file] ?? null,
  ...changes,
});
const problems = (changes) => evaluateFeatureStates(state(changes)).violations.join("\n");
const withFeatures = (...features) => ({list: {...state().list, features}});

test("a complete list passes", () => {
  assert.deepEqual(evaluateFeatureStates(state()), {ok: true, violations: []});
});

test("anything off that the list doesn't explain is refused", () => {
  assert.match(problems({switches: [...state().switches, "NEW_ENABLED"]}), /NEW_ENABLED: a switch no feature explains/u);
  assert.match(problems({dormant: ["sendText", "sweep"]}), /sweep: a Function that is never released/u);
  assert.match(problems({hardCodedOff: ["c.ts#LINKS_ENABLED"]}), /LINKS_ENABLED: a feature off in the code/u);
  assert.match(problems({withoutClient: ["askToPay", "lost"]}), /lost: a backend action no screen calls/u);
  const explained = (reason) => problems({withoutClient: ["askToPay", "lost"],
    list: {version: 1, notFeatures: {HELP_URL: "A page address.", lost: reason}, features: [off, on, unfinished]}});
  assert.equal(explained("Older installed apps call it."), "");
  assert.match(explained(" "), /lost: notFeatures needs a real switch/u);
});

test("a feature that is not on says why, what is next, who it waits on and when to look again", () => {
  const text = problems(withFeatures({...off, why: "", next: " ", waitingOn: "someone", review: "soon"}, on, unfinished));
  for (const part of [/say why/u, /say what happens next/u, /waitingOn must be/u, /needs a review date/u]) assert.match(text, part);
});

test("an entry that no longer matches the code is refused", () => {
  assert.match(problems(withFeatures({...off, state: "on"}, on, unfinished)), /listed as on, but sendText is never released/u);
  assert.match(problems({dormant: []}), /sendText is released now/u);
  assert.match(problems({withoutClient: []}), /a screen calls askToPay now/u);
  assert.match(problems({readFile: () => "export const RECEIPTS_ENABLED = false;"}), /RECEIPTS_ENABLED is false in a\.ts, but the list says on/u);
  assert.match(problems(withFeatures(off, on, {...unfinished, code: "gone.ts"})), /gone\.ts doesn't exist/u);
  assert.match(problems(withFeatures(off, on, unfinished, {...off, id: "again"})), /already listed by text-help/u);
});

test("hard-coded off values are found where they are declared", () => {
  assert.deepEqual(hardCodedOff({
    "a.ts": "export const LINKS_ENABLED = false;\nlet open = false;\nconst liveMode: boolean = false;\n  const localEnabled = false;\nconst ON_ENABLED = true;",
    "b.dart": "class A {\n  static const measureEnabled = false;\n}",
  }), ["a.ts#LINKS_ENABLED", "a.ts#liveMode", "a.ts#open", "b.dart#measureEnabled"]);
  assert.equal(constantValue("Object.freeze({\n  enabled: true,\n})", "enabled"), true);
  assert.equal(constantValue("let open = false;", "open"), false);
  assert.equal(constantValue("let open = read();", "open"), null);
});

test("code kept for a feature names one the list still has waiting", () => {
  assert.deepEqual(keptForFeatures({"a.dart": "/// @feature pay\n", "b.ts": "/** Kept: @feature tips */ /* @feature pay */",
    "c.ts": "// @feature"}), {pay: "a.dart", tips: "b.ts", "(no id)": "c.ts"});
  assert.match(problems({keptFor: {tips: "b.ts"}}), /tips: b\.ts keeps unused code for it; add it/u);
  assert.match(problems({keptFor: {receipts: "a.ts"}}), /receipts: it is on, so a\.ts no longer needs/u);
});

test("a callable is covered only when a client names it", () => {
  const functionSources = {"x.ts": "export const askToPay = onCall(a);\nexport const refundGuest = onCall(b);\nexport const nightly = onSchedule(c);"};
  assert.deepEqual(callablesWithoutClient({functionSources, exports: ["askToPay", "refundGuest", "nightly"],
    clientSources: {"y.dart": "call('refundGuest')"}}), ["askToPay"]);
});

test("an action no screen calls is found however its file wraps it, and jobs and triggers are left out", () => {
  const functionSources = {"a.ts": `
export const saveNote = write("notes.save");
export const readNote = read("notes.get", getNote);
export const sweepNotes = onSchedule("every day 03:00", sweep);
export const noteWritten = onDocumentWritten("notes/{id}", handle);
export const noteHook = onRequest(serve);`};
  assert.deepEqual(callablesWithoutClient({functionSources, clientSources: {"b.ts": 'call("readNote")'},
    exports: ["saveNote", "readNote", "sweepNotes", "noteWritten", "noteHook"]}), ["saveNote"]);
});

test("production disagreeing with the list, and an overdue review, are reported", () => {
  const list = state().list;
  const live = (variables, functions, now = "2027-01-01") =>
    compareLive({list, functions: new Set(functions), now: new Date(now), variables});
  assert.deepEqual(live({RECEIPT_ENABLED: "true", TEXT_ENABLED: "false"}, []), []);
  assert.match(live({RECEIPT_ENABLED: "false"}, ["sendText"]).join("\n"),
    /sendText is deployed[^]*RECEIPT_ENABLED says off/u);
  assert.match(live({RECEIPT_ENABLED: "true"}, [], "2027-02-01").join("\n"), /Help by text: its review was due 2027-01-31\. Choose one\./u);
  const testing = {...off, state: "test", gates: ["param:ADS_MODE"]};
  const ads = (value) => compareLive({list: {features: [testing]}, now: new Date("2027-01-01"), variables: {ADS_MODE: value}});
  assert.deepEqual(ads("validate"), []);
  assert.equal(ads("live").length, 1);
  assert.equal(ads("off").length, 1);
});

test("the issue lists the findings, and closes when there are none", () => {
  assert.match(issueBody(["A is off.", "B is off."]), /\n- A is off\.\n- B is off\.\n/u);
  assert.equal(issueBody([]), null);
});

test("the printed list groups by state and names who acts", () => {
  assert.match(formatList(state().list), /On \(1\)\n {2}- A receipt[^]*Help by text\n {6}No provider\. Choose one\. \[provider, review 2027-01-31\]/u);
});
