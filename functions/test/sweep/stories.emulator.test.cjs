"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const reviewed = require("./reviewed.json");

// A plain path, so CI sees that any change to a Function reaches this test.
const needsEmulator = !process.env.FIRESTORE_EMULATOR_HOST && "needs the Firestore emulator";
if (!needsEmulator) require("./sweep.cjs");

test("work that takes several steps can be finished", {skip: needsEmulator, timeout: 10 * 60 * 1000}, async () => {
  const {failed, reached, repeats} = await require("./stories.cjs").runStories({losing: true});
  assert.equal(failed.length, 0, `\n${failed.map(({title, why}) => `${title}: ${why}`).join("\n")}\nSee docs/testing/function_sweep.md.`);
  assert.deepEqual(repeats.map(({title, name, why}) => `${title}: ${name} ${why}`), [],
    "an app sends a request again when its answer never arrives; the second must get the same answer and make nothing new");
  assert.deepEqual(reviewed.inStories.filter((name) => !reached.includes(name)), [],
    "no story reaches these any more; correct \"inStories\" in reviewed.json");
  assert.deepEqual(reached.filter((name) => name in reviewed.unreached), [],
    "a story reaches these now; move them from \"unreached\" to \"inStories\" in reviewed.json");
});
