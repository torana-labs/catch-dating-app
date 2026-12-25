"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {admits, outsiders, verdict} = require("./verdict.cjs");

const PEOPLE = ["nobody", "stranger", "guest", "host", "owner", "staff"];
const reviewed = {strangers: {}, signedOut: {}, unreached: {}, inStories: [], faults: []};
/** A swept Function that lets in the people named. */
const row = (policy, ...inside) => ({name: "doThing", policy, broken: [], best: inside[0],
  reached: Object.fromEntries(PEOPLE.map((person) => [person, inside.includes(person) ? {kind: "ok"} : {kind: "refused", why: "no"}]))});

test("a Function that lets in only the people its policy names passes", () => {
  assert.deepEqual(verdict([row("organizerManagers", "host", "owner")], reviewed), []);
  assert.deepEqual(verdict([row("public(anyone can read a published form)", ...PEOPLE)], reviewed), []);
  assert.deepEqual(verdict([row("programTeam or linkHolder(porter link)", "nobody", "host")], reviewed), []);
});

test("anyone else who gets in fails it", () => {
  assert.match(verdict([row("organizerManagers", "host", "guest")], reviewed)[0], /lets in the guest, but its policy is organizerManagers/u);
  assert.match(verdict([row("signedIn", "guest", "nobody")], reviewed)[0], /lets in someone who is not signed in/u);
  assert.match(verdict([row("adminOwner", "staff", "owner")], reviewed)[0], /lets in the owner/u);
  assert.match(verdict([row(null, "stranger")], reviewed)[0], /its policy is not declared/u);
});

test("a reviewed stranger is excused, until the policy says so itself", () => {
  const excused = {...reviewed, strangers: {doThing: "Answers with nothing."}};
  assert.deepEqual(verdict([row("recordOwner", "guest", "stranger")], excused), []);
  assert.match(verdict([row("signedIn", "guest", "stranger")], excused)[0], /take it out of "strangers"/u);
});

test("a policy name the table doesn't know fails", () => {
  assert.equal(admits("someNewGroup"), null);
  assert.ok(admits("linkHolder(form draft or response link)").includes("nobody"));
  assert.deepEqual(admits("eventManagers, phone confirmed"), ["host", "owner"]);
  assert.ok(!admits("signedIn(their own, or an organizer's)").includes("nobody"));
  assert.match(verdict([row("someNewGroup", "guest")], reviewed)[0], /doesn't know/u);
});

test("a story tries everyone the policy leaves out, and nobody it lets in", () => {
  const who = (policy, lists = {}) => outsiders({name: "doThing", policy}, {...reviewed, ...lists});
  assert.deepEqual(who("organizerManagers"), ["nobody", "passerby"]);
  assert.deepEqual(who("signedIn, phone confirmed"), ["nobody"]);
  assert.deepEqual(who("linkHolder(family link)"), []);
  assert.deepEqual(who("recordOwner", {strangers: {doThing: "Answers with nothing."}}), ["nobody"]);
  assert.deepEqual(who(null), ["nobody", "passerby"]);
  assert.deepEqual(who("someNewGroup"), ["nobody", "passerby"]);
});
