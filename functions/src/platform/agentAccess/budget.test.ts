/* eslint-disable max-len */
import assert from "node:assert/strict";
import {test} from "node:test";
import {FakeFirestore} from "../../shared/testing/fakeFirestore";
import {spend, type Counter} from "./budget";

function counters(db: FakeFirestore, amount: number, limits: number[]):
  Counter[] {
  return limits.map((limit, index) => ({amount, limit,
    ref: (db as unknown as FirebaseFirestore.Firestore)
      .collection("budgets").doc(`window-${index}`),
    record: {windowKind: "minute"}}));
}

const count = (db: FakeFirestore, index = 0) =>
  (db.get(`budgets/window-${index}`) as {count?: number} | undefined)?.count;

test("calls that arrive together all count, and never pass the limit", async () => {
  const db = new FakeFirestore();
  db.runTransaction = () => {
    throw new Error("A transaction makes parallel calls cancel each other.");
  };
  const roomy = await Promise.all(Array.from({length: 30},
    () => spend(counters(db, 1, [60]))));
  assert.equal(roomy.filter(Boolean).length, 30);
  assert.equal(count(db), 30);

  const rush = await Promise.all(Array.from({length: 50},
    () => spend(counters(db, 1, [60]))));
  assert.ok(rush.filter(Boolean).length <= 30);
  // What was refused is given back, so the count is what was let in.
  assert.equal(count(db), 30 + rush.filter(Boolean).length);
});

test("one full counter refuses the call and leaves the others alone", async () => {
  const db = new FakeFirestore();
  assert.deepEqual(await spend(counters(db, 1, [1, 5])), [1, 1]);
  assert.equal(await spend(counters(db, 1, [1, 5])), null);
  assert.equal(count(db, 0), 1);
  assert.equal(count(db, 1), 1);
  assert.equal(await spend(counters(db, 9, [100, 5])), null);
  assert.deepEqual(await spend(counters(db, 4, [100, 5])), [5, 5]);
});
