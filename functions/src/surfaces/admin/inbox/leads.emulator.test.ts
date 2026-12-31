import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {adminListInboxItemsHandler} from "./callables";
import {syncInboxSource} from "./store";

const emulated = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

// The unit tests' fake answers any query. Production wants an index for each
// shape, so every view of the list runs here with the index guard on.
test("every view of the inbox and of Sales' leads has its index", {
  skip: emulated ? false : "needs the Firestore emulator",
}, async () => {
  const app = admin.initializeApp({projectId: "demo-catch-inbox-leads"},
    "inbox-leads");
  const db = app.firestore();
  const now = new Date("2026-11-03T08:30:00.000Z");
  const deps = {firestore: () => db, now: () => now,
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp()};
  try {
    await syncInboxSource(db, "salesInboundIntent", "guide", {
      source: "website", status: "needs_identity_review", leadKind: "guide",
      fullName: "Kavya Rao", phone: "+919812345678", city: "mumbai",
      lead: {}, createdAt: "2026-11-02T08:00:00.000Z"}, now);
    const scopes = ["waiting", "mine", "snoozed", "done", "working",
      "followUps"];
    for (const token of [{adminOwner: true}, {salesStaff: true}]) {
      for (const scope of scopes) {
        for (const extra of [{}, {type: "lead"}, {city: "mumbai"},
          {type: "lead", city: "mumbai"}, {search: "kavya"}]) {
          for (const leads of [false, true]) {
            const page = await adminListInboxItemsHandler({
              auth: {uid: "riya", token}, rawRequest: {headers: {}},
              data: {scope, type: null, city: null, limit: 25, cursor: null,
                leads, ...extra}} as unknown as CallableRequest<unknown>, deps);
            assert.equal(page.items.length, scope === "waiting" ? 1 : 0);
            assert.equal(page.replies?.overdue, 1);
          }
        }
      }
    }
  } finally {
    await app.delete();
  }
});
