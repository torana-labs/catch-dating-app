import assert from "node:assert/strict";
import {test} from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {errorFacts} from "../callables/hiddenCause";
import {eachRecord} from "./eachRecord";

test("one record that fails leaves the rest to be done", async () => {
  const done: string[] = [];
  const failed = await eachRecord("Offers expire",
    [{id: "first"}, {id: "broken"}, {id: "last"}], async ({id}) => {
      if (id === "broken") throw new TypeError("not today");
      done.push(id);
    });
  assert.deepEqual(done, ["first", "last"]);
  assert.equal(failed, 1);
});

test("a log says what kind of error and where, never its words", () => {
  const line = JSON.stringify(errorFacts(new TypeError("private words")));
  assert.match(line, /TypeError.*eachRecord\.test/u);
  assert.doesNotMatch(line, /private words/u);
});

test("a refusal's own words are kept, since we wrote them", () => {
  const facts = errorFacts(new HttpsError("not-found", "Event not found."));
  assert.equal(facts.message, "Event not found.");
  assert.equal(facts.code, "not-found");
  assert.deepEqual(errorFacts(undefined),
    {name: "undefined", code: null, at: []});
});
