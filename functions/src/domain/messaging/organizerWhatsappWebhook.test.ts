import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {
  OrganizerMessagingWebhookEventDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  ORGANIZER_WEBHOOK_RETRY_WINDOW_MS,
  processOrganizerMessagingWebhookEvent,
  shouldRetryOrganizerWebhookEvent,
} from "./organizerWhatsappWebhook";
import {programWhatsappSteps} from "../programmes/whatsappSteps";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";

const NOW = Date.parse("2026-12-17T12:00:00.000Z");

test("a failed webhook event retries inside the window and when its time " +
  "is unknown", () => {
  const written = new Date(NOW - 60_000).toISOString();
  assert.equal(shouldRetryOrganizerWebhookEvent(written, NOW), true);
  assert.equal(shouldRetryOrganizerWebhookEvent(undefined, NOW), true);
  assert.equal(shouldRetryOrganizerWebhookEvent("not a time", NOW), true);
  const edge = new Date(NOW - ORGANIZER_WEBHOOK_RETRY_WINDOW_MS)
    .toISOString();
  assert.equal(shouldRetryOrganizerWebhookEvent(edge, NOW), true);
  const stale = new Date(NOW - ORGANIZER_WEBHOOK_RETRY_WINDOW_MS - 1)
    .toISOString();
  assert.equal(shouldRetryOrganizerWebhookEvent(stale, NOW), false);
});

/** A database whose sender-connection read fails, as in an outage. */
function failingDb() {
  const updates: {path: string; data: Record<string, unknown>}[] = [];
  const db = {
    collection: (name: string) => ({
      doc: (id: string) => ({
        update: async (data: Record<string, unknown>) => {
          updates.push({path: `${name}/${id}`, data});
        },
        get: async () => {
          throw new Error("UNAVAILABLE: connection reset");
        },
      }),
    }),
  } as unknown as FirebaseFirestore.Firestore;
  return {db, updates};
}

function statusEvent(): OrganizerMessagingWebhookEventDocument {
  return {
    organizerId: "organizer-1",
    connectionId: "connection-1",
    eventKind: "status",
    providerMessageId: "wamid.1",
    deliveryStatus: "delivered",
    processingStatus: "pending",
  } as unknown as OrganizerMessagingWebhookEventDocument;
}

test("a transient failure is rethrown so the trigger retries, and a stale " +
  "one is marked failed and acknowledged", async () => {
  const now = admin.firestore.Timestamp.fromMillis(NOW);

  const fresh = failingDb();
  await assert.rejects(processOrganizerMessagingWebhookEvent({
    programs: programWhatsappSteps,
    db: fresh.db, eventId: "event-1", event: statusEvent(), now,
    eventTime: new Date(NOW - 60_000).toISOString(),
  }), /UNAVAILABLE/);
  assert.equal(fresh.updates.length, 1);
  assert.equal(fresh.updates[0].path,
    "organizerMessagingWebhookEvents/event-1");
  assert.equal(fresh.updates[0].data.processingStatus, "failed");

  const stale = failingDb();
  await processOrganizerMessagingWebhookEvent({
    programs: programWhatsappSteps,
    db: stale.db, eventId: "event-2", event: statusEvent(), now,
    eventTime: new Date(NOW - ORGANIZER_WEBHOOK_RETRY_WINDOW_MS - 1)
      .toISOString(),
  });
  assert.equal(stale.updates.length, 1);
  assert.equal(stale.updates[0].data.processingStatus, "failed");
});

test("a test message that did not arrive says whether Meta needs a card",
  async () => {
    const path = "organizerSenderConnections/connection-1";
    const run = async (change: Record<string, unknown>) => {
      const db = new FakeFirestore({
        [path]: {organizerId: "organizer-1", status: "testing", revision: 1,
          testProviderMessageId: "wamid.1"},
        "organizerMessagingWebhookEvents/event-1": {},
      });
      await processOrganizerMessagingWebhookEvent({
        programs: programWhatsappSteps,
        db: db as unknown as FirebaseFirestore.Firestore, eventId: "event-1",
        event: {...statusEvent(), ...change},
        now: admin.firestore.Timestamp.fromMillis(NOW),
      });
      const {status, testStatus, testFailure} = db.get(path)!;
      return {status, testStatus, testFailure};
    };
    assert.deepEqual(await run({deliveryStatus: "failed",
      providerErrorCode: 131042}), {status: "degraded", testStatus: "failed",
      testFailure: "paymentNeeded"});
    assert.deepEqual(await run({deliveryStatus: "failed",
      providerErrorCode: 131026}), {status: "degraded", testStatus: "failed",
      testFailure: "other"});
    assert.deepEqual(await run({deliveryStatus: "delivered"}),
      {status: "active", testStatus: "delivered", testFailure: null});
  });
