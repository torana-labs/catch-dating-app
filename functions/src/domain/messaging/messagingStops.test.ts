import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {openChannel} from "../../platform/messaging/openChannel";
import {contractValidator} from "../../platform/testing/contractTestValidators";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {
  adminGetMessagingStopsHandler,
  adminUpdateMessagingStopsHandler,
  type MessagingStopDeps,
} from "./messagingStops";

const T0 = Date.UTC(2026, 11, 28, 9);
const path = "messagingStops/platform";
const documentValid = contractValidator("MessagingStopsDocument");

function harness(seed: Record<string, Record<string, unknown>> = {}) {
  const db = new FakeFirestore(seed);
  const deps: MessagingStopDeps = {firestore: () => db as never,
    now: () => Timestamp.fromMillis(T0),
    serverTimestamp: () => "SERVER_TS" as never};
  const request = (role: string, data: unknown) => ({
    auth: {uid: "staff-1", token: {[role]: true}}, data,
    rawRequest: {headers: {}}}) as never;
  return {db,
    read: (role = "support") => adminGetMessagingStopsHandler(
      request(role, {}), deps),
    save: (channels: unknown, role = "admin") =>
      adminUpdateMessagingStopsHandler(request(role, {channels}), deps)};
}

const refused = (work: Promise<unknown>, code: string) =>
  assert.rejects(work, (error: unknown) =>
    error instanceof HttpsError && error.code === code);

test("stopping a channel closes it for every kind of message, and starting " +
  "it again opens it", async () => {
  const h = harness();
  assert.deepEqual(await h.read(),
    {channels: [], updatedAtMillis: null, updatedByUid: null});
  // A new object each time: a real server looks again within ten seconds.
  const open = () => openChannel(Object.create(h.db),
    "organizerCampaign", "whatsapp");
  assert.ok(await open());
  assert.deepEqual(await h.save(["whatsapp"]), {channels: ["whatsapp"],
    updatedAtMillis: T0, updatedByUid: "staff-1"});
  assert.equal(await open(), null);
  assert.deepEqual((await h.read()).channels, ["whatsapp"]);
  assert.ok(documentValid({...h.db.getDoc(path),
    updatedAt: {_seconds: T0 / 1000, _nanoseconds: 0}}),
  JSON.stringify(documentValid.errors));
  await h.save([]);
  assert.ok(await open());
});

test("only the owner and Admin may stop messages", async () => {
  const h = harness();
  for (const role of ["support", "safetyReviewer"]) {
    await refused(h.save(["app"], role), "permission-denied");
  }
  await refused(h.read("nobody"), "permission-denied");
  for (const channels of [["fax"], ["app", "app"], "app"]) {
    await refused(h.save(channels), "invalid-argument");
  }
  assert.equal(h.db.getDoc(path), undefined);
});

test("a stop nobody can read shows as everything stopped", async () => {
  const h = harness({[path]: {channels: ["fax"]}});
  assert.equal((await h.read()).channels.length, 5);
  await h.save([]);
  assert.deepEqual((await h.read()).channels, []);
});
