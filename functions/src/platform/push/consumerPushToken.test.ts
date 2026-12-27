import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {newestPushToken, readPushToken} from "./consumerPushToken";

const at = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);

test("newest Guest device wins; Host and blank rows never count", () => {
  const rows = [
    {appRole: "consumer", token: "old", updatedAt: at(1)},
    {appRole: "consumer", token: "new", updatedAt: at(3)},
    {appRole: "host", token: "host-newest", updatedAt: at(9)},
    {appRole: "consumer", token: "  ", updatedAt: at(10)},
    {appRole: "consumer", token: 7, updatedAt: at(11)},
  ];
  assert.equal(newestPushToken(rows), "new");
  assert.equal(newestPushToken(rows, "host"), "host-newest");
  assert.equal(newestPushToken([]), null);
  assert.equal(newestPushToken([{appRole: "host", token: "h"}]), null);
});

test("rows without a timestamp still resolve", () => {
  assert.equal(newestPushToken([{appRole: "consumer", token: "t"}]), "t");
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
