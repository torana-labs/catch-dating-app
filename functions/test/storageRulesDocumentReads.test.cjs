"use strict";

// Storage rules may read two Firestore documents while they decide one
// request. Production denies the request at the third; the emulator allows it,
// so its tests pass while every such upload fails in the apps. This follows
// each allow rule through the functions it calls and counts the documents.

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {describe, it} = require("node:test");

const DOCUMENT_READS_PER_REQUEST = 2;
const DOCUMENT_PATH =
  /\/databases\/\(default\)\/documents\/([^/\s]+)\/\$\(([^)]*(?:\([^)]*\))?[^)]*)\)/gu;

/** The rules without comments, which name paths and functions too. */
function withoutComments(rules) {
  return rules.replace(/\/\/.*$/gmu, "");
}

/** Each function's name and body, matched to its closing brace. */
function functionBodies(rules) {
  const bodies = new Map();
  for (const match of rules.matchAll(/function\s+(\w+)\s*\([^)]*\)\s*\{/gu)) {
    const start = match.index + match[0].length;
    let depth = 1;
    let end = start;
    while (depth > 0) {
      if (rules[end] === "{") depth += 1;
      if (rules[end] === "}") depth -= 1;
      end += 1;
    }
    bodies.set(match[1], rules.slice(start, end - 1));
  }
  return bodies;
}

/** The collections [text] reads a document from, through its functions. */
function documentReads(text, bodies, visited = new Set()) {
  const reads = new Set();
  for (const [, collection] of text.matchAll(DOCUMENT_PATH)) {
    reads.add(collection);
  }
  for (const [name, body] of bodies) {
    if (visited.has(name) || !new RegExp(`\\b${name}\\(`, "u").test(text)) {
      continue;
    }
    visited.add(name);
    for (const read of documentReads(body, bodies, visited)) reads.add(read);
  }
  return reads;
}

/** Every allow rule with the documents it can read. */
function allowRules(source) {
  const rules = withoutComments(source);
  const bodies = functionBodies(rules);
  return [...rules.matchAll(/match\s+(\/\S+)\s*\{|allow\s+[\w,\s]+:\s*if[^;]+;/gu)]
    .reduce(({at, found}, match) => match[1] ?
      {at: match[1], found} :
      {at, found: [...found,
        {at, reads: [...documentReads(match[0], bodies)].sort()}]},
    {at: "", found: []}).found;
}

const storageRules = fs.readFileSync(
  path.resolve(__dirname, "..", "..", "storage.rules"), "utf8");

describe("storage.rules Firestore document reads", () => {
  it("keeps every allow rule within the documents production reads", () => {
    const rules = allowRules(storageRules);
    assert.ok(rules.length > 10, "found the allow rules");
    assert.deepEqual(
      rules.filter(({reads}) => reads.length > DOCUMENT_READS_PER_REQUEST),
      []);
  });

  it("follows an event photo to the event and the caller's access", () => {
    const photo = allowRules(storageRules).filter(({at, reads}) =>
      at === "/events/{eventId}/photos/{fileName}" && reads.length > 0);
    assert.deepEqual(photo.map(({reads}) => reads),
      [["accessGrants", "events"]]);
  });

  it("counts a third document read through a function", () => {
    const [rule] = allowRules(`
      function a(id) {
        return firestore.exists(/databases/(default)/documents/one/$(id))
          && b(id);
      }
      function b(id) {
        return firestore.get(/databases/(default)/documents/two/$(
          'x__' + id + '__' + request.auth.uid)).data.ok;
      }
      match /files/{id} {
        allow write: if a(id) && firestore.exists(
          /databases/(default)/documents/three/$(id));
      }`);
    assert.deepEqual(rule.reads, ["one", "three", "two"]);
  });
});
