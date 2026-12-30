import assert from "node:assert/strict";
import test from "node:test";
import {DELIVERY_MESSAGES} from "../../platform/delivery/deliveryMessages";
import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {
  CampaignDeliveryWorker, campaignMessageIdFor,
  CAMPAIGN_WHATSAPP_DISPATCHES,
} from "./campaignDeliveryWorker";
import {CampaignWhatsappDeliveryStore} from
  "./campaignWhatsappDeliveryStore";
import type {CampaignDeliveryMessageDocument}
  from "../../platform/generated/campaignDeliveryMessageDocument";
import type {CampaignWhatsappDispatchDocument}
  from "../../platform/generated/campaignWhatsappDispatchDocument";
import type {OrganizerCampaignRecipientDocument}
  from "../../platform/generated/firestoreAdminTypes";
import {whatsappStatusCorrelation} from
  "../../platform/delivery/whatsappDeliveryProtocol";
import {whatsappEndpointHash} from
  "../live/eventSuccess/operations/whatsappReplyProtocol";
import {MetaProviderError} from
  "../../platform/delivery/organizerWhatsappProvider";
import {hashCanonical} from "../../platform/records/canonicalHash";
import {hashEndpoint} from "../../platform/delivery/endpointHash";
import {
  contactPermissionDocument,
  contactPermissionPath,
  optedInGrant,
  optedOutGrant,
} from "../../platform/testing/contactPermissionFixtures";
import {organizerContactChannelStateId} from
  "../audience/contactChannelState";
import {readProgramGuestPhone} from "../programmes/campaignAudience";
import {dispatchDueOrganizerCampaigns} from "./organizerCampaignDispatcher";
import {seededRecord, seededRecords} from
  "../../platform/testing/storedRecord";

const NOW_MS = 1_800_000_000_000;
const NOW = admin.firestore.Timestamp.fromMillis(NOW_MS);
const E164 = "+919800000009";
const VARIABLES = {brand: "Catch"};

const ts = (millis: number) => ({_seconds: Math.floor(millis / 1000),
  _nanoseconds: (millis % 1000) * 1_000_000});

function seedCrm(): Record<string, Record<string, unknown>> {
  return seededRecords({
    "organizerCampaigns/camp-1": {
      organizerId: "org-1",
      status: "sending",
      connectionId: "conn-1",
      templateId: "tpl-1",
      eventId: null,
      templateVariables: VARIABLES,
      dispatchedAt: NOW,
      deliveryCounts: {pending: 1, accepted: 0, sent: 0, delivered: 0,
        read: 0, failed: 0, suppressed: 0, replied: 0, optedOut: 0},
      revision: 2,
      createdAt: NOW,
      updatedAt: NOW,
    },
    "organizerCampaignRecipients/rec-1": {
      organizerId: "org-1",
      campaignId: "camp-1",
      contactId: "contact-1",
      channel: "whatsapp",
      eligibility: "eligible",
      exclusionReason: null,
      endpointE164: E164,
      endpointHash: hashEndpoint(E164),
      renderedVariablesHash: hashCanonical(VARIABLES),
      inviteLinkId: null,
      status: "pending",
      providerMessageId: null,
      attemptCount: 0,
      retryEligible: true,
      leaseOwner: null,
      leaseExpiresAt: null,
      createdAt: NOW,
      updatedAt: NOW,
    },
    "organizerContacts/contact-1": {
      organizerId: "org-1",
      phoneE164: E164,
      identityState: "verified",
      identityConfidence: "verified",
      linkedUid: "u-1",
      deletedAt: null,
      hiddenAt: null,
    },
    [contactPermissionPath("u-1", {kind: "organizer",
      organizerId: "org-1"})]: contactPermissionDocument(
      {kind: "organizer", organizerId: "org-1"},
      {"whatsapp:marketing": optedInGrant(E164,
        {receiptId: "rcpt-1", updatedAt: NOW})}, NOW),
    "organizerSenderConnections/conn-1": {
      organizerId: "org-1",
      provider: "metaCloudApi",
      status: "active",
      secretVersionResource: "projects/p/secrets/s/versions/1",
      phoneNumberId: "110000000000001",
      wabaId: "110000000000002",
      revision: 1,
    },
    "organizerMessageTemplates/tpl-1": {
      organizerId: "org-1",
      connectionId: "conn-1",
      status: "APPROVED",
      variableNames: ["brand"],
      parameterBindings: [],
      contentHash: "c".repeat(64),
    },
  });
}

function worker(db: FakeFirestore, provider: unknown,
  clock: () => number = () => NOW_MS) {
  return new CampaignDeliveryWorker(
    db as unknown as Firestore,
    provider as never,
    {accessBound: async () => "test-token"},
    readProgramGuestPhone,
    clock,
  );
}

function campaignOf(db: FakeFirestore) {
  return db.getDoc("organizerCampaigns/camp-1") as Record<string, unknown>;
}

function recipientOf(db: FakeFirestore) {
  return db.getDoc("organizerCampaignRecipients/rec-1") as unknown as
    OrganizerCampaignRecipientDocument;
}

function recordOf(db: FakeFirestore): CampaignDeliveryMessageDocument {
  const entries = [...db.docs.entries()]
    .filter(([path]) => path.startsWith(DELIVERY_MESSAGES + "/"));
  assert.equal(entries.length, 1);
  return entries[0][1] as unknown as CampaignDeliveryMessageDocument;
}

async function enqueueAndDispatch(
  db: FakeFirestore, provider: unknown,
  clock: () => number = () => NOW_MS,
) {
  const w = worker(db, provider, clock);
  const mid = await w.enqueueRecipient({
    campaign: campaignOf(db) as never,
    campaignId: "camp-1",
    recipientId: "rec-1",
  });
  assert.equal(mid, campaignMessageIdFor("org-1", "camp-1", "rec-1"));
  return {mid, result: await w.dispatch(mid)};
}

test("dispatch commits claim evidence atomically and mirrors the accept",
  async () => {
    const db = new FakeFirestore(seedCrm());
    const {result} = await enqueueAndDispatch(db,
      {sendTemplate: async () => ({providerMessageId: "wamid-1"})});
    assert.deepEqual(result, {kind: "submitted",
      outcome: {kind: "accepted", providerMessageId: "wamid-1"}});
    const recipient = recipientOf(db);
    assert.equal(recipient.status, "accepted");
    assert.equal(recipient.providerMessageId, "wamid-1");
    assert.equal(recipient.attemptCount, 1);
    assert.equal(recipient.leaseOwner, null);
    // Claim-time dispatch evidence exists for webhook correlation.
    const evidence = [...db.docs.entries()]
      .filter(([path]) => path.startsWith(CAMPAIGN_WHATSAPP_DISPATCHES + "/"));
    assert.equal(evidence.length, 1);
    const dispatch = evidence[0][1] as unknown as
      CampaignWhatsappDispatchDocument;
    assert.equal(dispatch.endpointHash, hashEndpoint(E164));
    assert.equal(dispatch.senderId, "conn-1");
    // Attempt recorded accepted in the durable record.
    assert.equal(recordOf(db).attempts[0].state.kind, "accepted");
    // Campaign counters and the CRM channel-state frequency record moved.
    const counts = campaignOf(db).deliveryCounts as Record<string, number>;
    assert.equal(counts.pending, 0);
    assert.equal(counts.accepted, 1);
    const stateId = organizerContactChannelStateId("org-1", "contact-1");
    const state = db.getDoc(`organizerContactChannelStates/${stateId}`) as
      Record<string, unknown>;
    assert.equal(state.campaignAcceptedCount, 1);
  },
);

test("a stopped channel holds a campaign without using up an attempt",
  async () => {
    const db = new FakeFirestore({...seedCrm(),
      "messagingStops/platform": {channels: ["whatsapp"]}});
    let calls = 0;
    const {mid, result} = await enqueueAndDispatch(db,
      {sendTemplate: async () => {
        calls++;
        return {providerMessageId: "wamid-1"};
      }});
    assert.deepEqual(result,
      {kind: "withheld", reason: "resourceUnavailable"});
    assert.equal(calls, 0);
    assert.deepEqual(recordOf(db).attempts, []);
    // Once the stop is lifted, another server sends the same message.
    const later = new FakeFirestore(Object.fromEntries(
      [...db.docs].filter(([path]) => !path.startsWith("messagingStops/"))));
    const sent = await worker(later, {sendTemplate: async () =>
      ({providerMessageId: "wamid-2"})}).dispatch(mid);
    assert.equal(sent.kind, "submitted");
  });

test("an opted-out preference suppresses at claim time with the reason",
  async () => {
    const db = new FakeFirestore(seedCrm());
    db.updateDoc(
      contactPermissionPath("u-1", {kind: "organizer", organizerId: "org-1"}),
      {grants: {"whatsapp:marketing": optedOutGrant({updatedAt: NOW})},
        granted: []},
    );
    const calls: unknown[] = [];
    const {result} = await enqueueAndDispatch(db, {
      sendTemplate: async (args: unknown) => {
        calls.push(args);
        return {providerMessageId: "wamid-x"};
      },
    });
    assert.deepEqual(result, {kind: "suppressed", reason: "optedOut"});
    assert.equal(calls.length, 0);
    const recipient = recipientOf(db);
    assert.equal(recipient.status, "suppressed");
    assert.equal(recipient.exclusionReason, "optedOut");
    const counts = campaignOf(db).deliveryCounts as Record<string, number>;
    assert.equal(counts.pending, 0);
    assert.equal(counts.suppressed, 1);
  },
);

test("an ambiguous provider error parks the attempt as unknown — never resends",
  async () => {
    const db = new FakeFirestore(seedCrm());
    let sends = 0;
    const provider = {
      sendTemplate: async () => {
        sends += 1;
        throw new MetaProviderError("timeout", null, null,
          "outcomeUnknown");
      },
    };
    const {mid, result} = await enqueueAndDispatch(db, provider);
    assert.deepEqual(result, {kind: "submitted",
      outcome: {kind: "unknown"}});
    const attempt = recordOf(db).attempts[0];
    assert.equal(attempt.state.kind, "unknown");
    assert.equal(attempt.state.reason, "workerInterrupted");
    const recipient = recipientOf(db);
    // The row stays `sending` under the attempt's lease — awaiting evidence.
    assert.equal(recipient.status, "sending");
    assert.equal(recipient.leaseOwner, attempt.attemptId);
    assert.equal(campaignOf(db).deliveryCounts &&
      (campaignOf(db).deliveryCounts as Record<string, number>).accepted, 0);
    // Re-dispatch reconciles instead of retrying — the old dispatcher would
    // have reclaimed the expired lease and sent a duplicate.
    const again = await worker(db, provider).dispatch(mid);
    assert.deepEqual(again, {kind: "waiting", reason: "reconcile"});
    assert.equal(sends, 1, "no duplicate send while outcome is unknown");
  },
);

test("a proven-unsent request past its permit redispatches once",
  async () => {
    const db = new FakeFirestore(seedCrm());
    let clock = NOW_MS;
    let sends = 0;
    const provider = {
      sendTemplate: async () => {
        sends += 1;
        if (sends === 1) {
          // The claim already committed; the clock running past the permit
          // window inside the stub is the crashed/late-error boundary —
          // but the provider proves the request never left.
          clock += 10 * 60 * 1000;
          throw new MetaProviderError("not sent", 131000, 500,
            "requestNotSent");
        }
        return {providerMessageId: "wamid-retry"};
      },
    };
    const w = worker(db, provider, () => clock);
    const mid = await w.enqueueRecipient({
      campaign: campaignOf(db) as never,
      campaignId: "camp-1",
      recipientId: "rec-1",
    });
    const first = await w.dispatch(mid);
    assert.deepEqual(first, {kind: "withheld", reason: "permitExpired"});
    const closed = recordOf(db).attempts[0];
    assert.equal(closed.state.kind, "notDispatched");
    assert.equal(closed.state.reason, "permitExpired");
    clock += 120_000; // past the retry floor
    const second = await w.dispatch(mid);
    const rec = recordOf(db);
    assert.equal(rec.attempts.length, 2);
    assert.equal(rec.attempts[1].state.kind, "accepted");
    assert.deepEqual(second, {kind: "submitted",
      outcome: {kind: "accepted", providerMessageId: "wamid-retry"}});
    assert.equal(recipientOf(db).providerMessageId, "wamid-retry");
    assert.equal(sends, 2);
  },
);

test("a row tried again at night waits for the morning", async () => {
  const at = (time: string) => Date.parse(`2027-01-${time}:00+05:30`);
  const db = new FakeFirestore(seedCrm());
  let clock = at("15T20:55");
  let sends = 0;
  const provider = {
    sendTemplate: async () => {
      sends += 1;
      if (sends === 1) {
        clock += 10 * 60 * 1000;
        throw new MetaProviderError("not sent", 131000, 500,
          "requestNotSent");
      }
      return {providerMessageId: "wamid-morning"};
    },
  };
  await enqueueAndDispatch(db, provider, () => clock);
  assert.equal(recipientOf(db).status, "sending");
  db.updateDoc("organizerCampaigns/camp-1",
    {leaseOwner: "interrupted", leaseExpiresAt: NOW});
  const pass = () => dispatchDueOrganizerCampaigns({
    firestore: () => db as unknown as Firestore,
    checkRateLimit: async () => undefined,
    tokenStore: {accessBound: async () => "test-token"} as never,
    readProgramGuestPhone,
    provider: () => provider as never,
    now: () => admin.firestore.Timestamp.fromMillis(clock),
  });
  clock = at("15T22:30");
  await pass();
  assert.equal(sends, 1, "nobody is woken");
  assert.equal(campaignOf(db).status, "scheduled");

  clock = at("16T08:20");
  await pass();
  assert.equal(sends, 2);
  assert.equal(recipientOf(db).providerMessageId, "wamid-morning");
});

/** Fabricate the signed-ingress pair for one status callback. */
function queuePair(db: FakeFirestore,
  dispatch: CampaignWhatsappDispatchDocument, status: "delivered" |
    "failed" | "sent", at: number,
  overrides: Record<string, unknown> = {}): string {
  const providerEventId = `status:wamid-1:${status}:${at}`;
  const eventId = "omwe_" + createHash("sha256")
    .update(providerEventId).digest("hex").slice(0, 48);
  db.setDoc(`organizerMessagingWebhookEvents/${eventId}`, seededRecord(`organizerMessagingWebhookEvents/${eventId}`, {
    provider: "metaCloudApi",
    providerEventId,
    organizerId: "org-1",
    connectionId: "conn-1",
    eventKind: "status",
    providerMessageId: "wamid-1",
    contextProviderMessageId: null,
    providerAccountId: "110000000000002",
    providerPhoneNumberId: "110000000000001",
    callbackData: whatsappStatusCorrelation(dispatch.attemptId,
      dispatch.payloadHash),
    inboundReply: null,
    deliveryStatus: status,
    endpointHash: whatsappEndpointHash(E164),
    isStop: false,
    hasReply: false,
    inboundBody: null,
    providerErrorCode: null,
    providerErrorEvidence: {kind: "none"},
    providerOccurredAt: ts(at),
    processingStatus: "pending",
    attemptCount: 0,
    createdAt: ts(at),
    processedAt: null,
    expiresAt: ts(at + 3_600_000),
    ...overrides,
  }));
  db.setDoc(`organizerCampaignWebhookReceipts/${eventId}`, seededRecord(`organizerCampaignWebhookReceipts/${eventId}`, {
    provider: "metaCloudApi",
    providerEventId,
    organizerId: "org-1",
    connectionId: "conn-1",
    eventKind: "status",
    payloadHash: "f".repeat(64),
    createdAt: ts(at),
    expiresAt: ts(at + 3_600_000),
  }));
  return eventId;
}

function dispatchDoc(db: FakeFirestore): CampaignWhatsappDispatchDocument {
  const entries = [...db.docs.entries()]
    .filter(([path]) => path.startsWith(CAMPAIGN_WHATSAPP_DISPATCHES + "/"));
  assert.equal(entries.length, 1);
  return entries[0][1] as unknown as CampaignWhatsappDispatchDocument;
}

test("a delayed WhatsApp status receipt merges into the campaign outbox",
  async () => {
    const db = new FakeFirestore(seedCrm());
    await enqueueAndDispatch(db,
      {sendTemplate: async () => ({providerMessageId: "wamid-1"})});
    const dispatch = dispatchDoc(db);
    const eventId = queuePair(db, dispatch, "delivered", NOW_MS + 60_000);
    const store = new CampaignWhatsappDeliveryStore(
      db as unknown as Firestore, () => NOW_MS + 60_000);
    const result = await store.consumeQueued(eventId);
    assert.deepEqual(result, {kind: "recorded",
      messageId: dispatch.messageId, disposition: "applied"});
    const attempt = recordOf(db).attempts[0];
    assert.equal(attempt.state.kind, "delivered");
    assert.equal(attempt.state.providerMessageId, "wamid-1");
  },
);

test("status evidence for a foreign attempt or endpoint is rejected",
  async () => {
    const db = new FakeFirestore(seedCrm());
    await enqueueAndDispatch(db,
      {sendTemplate: async () => ({providerMessageId: "wamid-1"})});
    const dispatch = dispatchDoc(db);
    const store = new CampaignWhatsappDeliveryStore(
      db as unknown as Firestore, () => NOW_MS + 60_000);
    const wrongEndpoint = queuePair(db, dispatch, "delivered",
      NOW_MS + 60_000,
      {endpointHash: whatsappEndpointHash("+911234567890")});
    assert.equal((await store.consumeQueued(wrongEndpoint)).kind,
      "rejected");
    const wrongCallback = queuePair(db, dispatch, "delivered",
      NOW_MS + 60_000, {callbackData: "ce-wa-status1." + "0".repeat(64) +
        "." + "1".repeat(64)});
    assert.equal((await store.consumeQueued(wrongCallback)).kind,
      "rejected");
    assert.equal(recordOf(db).attempts[0].state.kind, "accepted");
  },
);

test("a failed status receipt mirrors the recipient row on recovery",
  async () => {
    const db = new FakeFirestore(seedCrm());
    // The crash window: claim commits `sending`, submit outcome is unknown.
    let sends = 0;
    await enqueueAndDispatch(db, {
      sendTemplate: async () => {
        sends += 1;
        throw new MetaProviderError("timeout", null, null,
          "outcomeUnknown");
      },
    });
    const dispatch = dispatchDoc(db);
    const eventId = queuePair(db, dispatch, "failed", NOW_MS + 60_000, {
      providerErrorCode: 131016,
      providerErrorEvidence: {kind: "codes", codes: [131016]},
    });
    const store = new CampaignWhatsappDeliveryStore(
      db as unknown as Firestore, () => NOW_MS + 60_000);
    assert.equal((await store.consumeQueued(eventId)).kind, "recorded");
    assert.equal(recordOf(db).attempts[0].state.kind, "failed");
    // Campaign rows are terminal on any confirmed failure — the core's
    // technical-retry surface never reaches the provider a second time.
    const w = worker(db, {sendTemplate: async () => {
      sends += 1;
      return {providerMessageId: "wamid-2"};
    }}, () => NOW_MS + 60_000);
    const again = await w.dispatch(dispatch.messageId);
    assert.deepEqual(again, {kind: "terminal", reason: "providerFailed"});
    const recipient = recipientOf(db);
    assert.equal(recipient.status, "failed");
    assert.equal(recipient.providerErrorCategory, "provider");
    const counts = campaignOf(db).deliveryCounts as Record<string, number>;
    assert.equal(counts.pending, 0);
    assert.equal(counts.failed, 1);
    // Even past the retry floor the terminal row withholds the claim.
    const later = worker(db, {sendTemplate: async () => {
      sends += 1;
      return {providerMessageId: "wamid-3"};
    }}, () => NOW_MS + 400_000);
    const retried = await later.dispatch(dispatch.messageId);
    assert.deepEqual(retried, {kind: "terminal", reason: "providerFailed"});
    assert.equal(sends, 1, "terminal campaign rows never resend");
  },
);
