import assert from "node:assert/strict";
import test from "node:test";
import {sortTypedAnswersInto, typedAnswerKey, typedAnswerMatcher,
  unsortedTypedAnswers} from "./typedAnswerGroups";

const options = [{optionId: "north", label: "North College"},
  {optionId: "south", label: "South College"}];

test("spelling that differs only in form is one answer", () => {
  for (const typed of ["North College", " north  college ", "NORTH-COLLEGE",
    "Nörth College."]) {
    assert.equal(typedAnswerKey(typed), "north college");
  }
  assert.equal(typedAnswerKey("N.C."), "nc");
  assert.notEqual(typedAnswerKey("C++"), typedAnswerKey("C"));
});

test("marks that change the word are kept in other scripts", () => {
  assert.notEqual(typedAnswerKey("कला"), typedAnswerKey("कल"));
  assert.notEqual(typedAnswerKey("दिन"), typedAnswerKey("दीन"));
  assert.notEqual(typedAnswerKey("कुल"), typedAnswerKey("कल"));
  assert.notEqual(typedAnswerKey("カキ"), typedAnswerKey("ガギ"));
});

test("a typed answer counts only where the organizer put it", () => {
  const match = typedAnswerMatcher(options, [
    {groupId: "north", label: "North College", answers: ["NC", "Northie"]},
    {groupId: "typed-1", label: "Hill Institute", answers: ["HI"]},
  ]);
  assert.equal(match("south college"), "south");
  assert.equal(match("n.c."), "north");
  assert.equal(match("hill institute"), "typed-1");
  assert.equal(match("hi"), "typed-1");
  assert.equal(match("Hill Inst"), null);
  assert.equal(match("  "), null);
});

test("a sorting that contradicts itself is refused", () => {
  assert.throws(() => typedAnswerMatcher(options, [
    {groupId: "south", label: "South College", answers: ["north college"]},
  ]), /two typed answer groups/);
  assert.throws(() => typedAnswerMatcher(options, [
    {groupId: "a", label: "Hill", answers: ["HI"]},
    {groupId: "b", label: "Lake", answers: ["h.i."]},
  ]), /two typed answer groups/);
  assert.throws(() => typedAnswerMatcher(options, [
    {groupId: "a", label: "Hill", answers: []},
    {groupId: "a", label: "Lake", answers: []},
  ]), /repeats/);
  assert.throws(() => typedAnswerMatcher(options, [
    {groupId: "a", label: "Hill", answers: ["--"]},
  ]), /empty/);
  assert.throws(() => typedAnswerMatcher([], Array.from({length: 41},
    (_, index) => ({groupId: `g${index}`, label: `Group ${index}`,
      answers: []}))), /at most 40/);
});

test("unsorted answers are counted once per spelling, commonest first", () => {
  const match = typedAnswerMatcher(options, []);
  assert.deepEqual(unsortedTypedAnswers(
    ["Lake", "hill inst", "Hill Inst.", "North college", " "], match),
  [{answer: "hill inst", guestCount: 2}, {answer: "Lake", guestCount: 1}]);
});

test("answers go to the choice or group of that name, and the rest stay",
  () => {
    const before = [{groupId: "typed_1", label: "Hill Institute",
      answers: ["Hill Inst", "NC"]}];
    const after = sortTypedAnswersInto(options, before, [
      {name: "north college", answers: ["nc", "N.C."]},
      {name: "Hill institute", answers: ["The Hill"]},
      {name: " Lakeside ", answers: ["lake side"]},
    ]);
    assert.deepEqual(after, [
      {groupId: "typed_1", label: "Hill Institute",
        answers: ["Hill Inst", "The Hill"]},
      {groupId: "north", label: "North College", answers: ["nc"]},
      {groupId: "typed_2", label: "Lakeside", answers: ["lake side"]},
    ]);
    // What was saved is never changed in place.
    assert.deepEqual(before[0].answers, ["Hill Inst", "NC"]);
    // A group left with nothing goes.
    assert.deepEqual(sortTypedAnswersInto(options, [{groupId: "typed_1",
      label: "Hill", answers: ["HI"]}], [{name: "South College",
      answers: ["HI"]}]).map((group) => group.groupId), ["south"]);
    assert.throws(() => sortTypedAnswersInto(options, [], [
      {name: "Hill", answers: ["HI"]}, {name: "Lake", answers: ["hi"]}]),
    /two typed answer groups/);
    assert.throws(() => sortTypedAnswersInto(options, [],
      [{name: "Hill", answers: ["South College"]}]), /two typed/);
  });
