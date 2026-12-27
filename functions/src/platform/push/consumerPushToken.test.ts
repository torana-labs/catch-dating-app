import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {pushTokensNewestFirst, readPushToken} from "./consumerPushToken";

const at = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);

test("newest Guest device wins; Host and blank rows never count", () => {
  const rows = [
    {appRole: "consumer", token: "old", updatedAt: at(1)},
    {appRole: "consumer", token: "new", updatedAt: at(3)},
    {appRole: "host", token: "host-newest", updatedAt: at(9)},
    {appRole: "consumer", token: "  ", updatedAt: at(10)},
    {appRole: "consumer", token: 7, updatedAt: at(11)},
  ];
  assert.deepEqual(pushTokensNewestFirst(rows), ["new", "old"]);
  assert.deepEqual(pushTokensNewestFirst(rows, "host"), ["host-newest"]);
  assert.deepEqual(pushTokensNewestFirst([]), []);
  assert.deepEqual(
    pushTokensNewestFirst([{appRole: "host", token: "h"}]), []);
});

test("rows without a timestamp still resolve", () => {
  assert.deepEqual(
    pushTokensNewestFirst([{appRole: "consumer", token: "t"}]), ["t"]);
});

test("reader scans a bounded installations query",
  async () => {
    const reads: string[] = [];
    const query = {
      path: "",
      async get() {
        reads.push(`get:${this.path}`);
        return {docs: [{data: () => ({appRole: "host", token: "h"})}]};
      },
    };
    const db = {collection: (path: string) => ({limit: (count: number) => {
      reads.push(`limit:${count}`);
      query.path = path;
      return query;
    }})} as unknown as FirebaseFirestore.Firestore;
    assert.equal(await readPushToken(db, "u1", "host"), "h");
    assert.equal(await readPushToken(db, "u1", "consumer"), null);
    assert.deepEqual(reads, ["limit:100", "get:users/u1/pushInstallations",
      "limit:100", "get:users/u1/pushInstallations"]);
  });
