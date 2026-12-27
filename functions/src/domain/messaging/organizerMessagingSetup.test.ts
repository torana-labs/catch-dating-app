import assert from "node:assert/strict";
import {afterEach, beforeEach, test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {OrganizerSenderConnectionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {
  MetaProviderError, type MetaTemplateSnapshot,
} from "../../platform/delivery/organizerWhatsappProvider";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {
  completeOrganizerWhatsappConnectionHandler,
  disconnectOrganizerWhatsappConnectionHandler,
  getOrganizerMessagingSetupHandler,
  sendOrganizerWhatsappTestHandler,
} from "./organizerMessagingSetup";
import {organizerSenderConnectionId} from "./organizerCampaignModel";

const NOW = Date.parse("2026-12-27T12:00:00.000Z");
const HOUR = 60 * 60 * 1000;
const organizerId = "organizer-1";
const wabaId = "100000000000001";
const phoneNumberId = "100000000000002";
const connectionId = organizerSenderConnectionId(organizerId, phoneNumberId);
const connectionPath = `organizerSenderConnections/${connectionId}`;
const secret = "projects/demo/secrets/tokens/versions/1";

const settings = {
  META_WHATSAPP_APP_ID: "sample", META_WHATSAPP_ENABLED: "true",
  META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID: "sample",
  META_WHATSAPP_APP_SECRET: "sample",
};
const kept = {...process.env};
beforeEach(() => void Object.assign(process.env, settings));
afterEach(() => {
  for (const name of Object.keys(settings)) {
    if (kept[name] === undefined) delete process.env[name];
    else process.env[name] = kept[name];
  }
});

function template(id: string,
  status: MetaTemplateSnapshot["status"] = "APPROVED"): MetaTemplateSnapshot {
  return {providerTemplateId: id, name: `message_${id}`, language: "en",
    category: "UTILITY", status, variableNames: [], parameterBindings: [],
    hasMediaHeader: false, buttonKinds: [], contentHash: `hash-${id}`};
}

function connection(change: Partial<OrganizerSenderConnectionDocument> = {}) {
  const at = Timestamp.fromMillis(NOW - 24 * HOUR);
  return {
    organizerId, channel: "whatsapp", provider: "metaCloudApi",
    status: "active", wabaId, phoneNumberId, businessId: null,
    displayPhoneNumber: "+91 90000 00061", verifiedName: "Lantern Walks",
    secretVersionResource: secret, qualityRating: "GREEN",
    messagingLimitTier: null, templateSyncStatus: "current",
    webhookStatus: "subscribed", testStatus: "delivered",
    testProviderMessageId: null, testRecipientHash: null,
    connectedByUid: "owner-1", revision: 4, createdAt: at, updatedAt: at,
    lastHealthSyncAt: at, disconnectedAt: null, ...change,
  };
}

function harness(params: {
  connection?: ReturnType<typeof connection>;
  templates?: () => MetaTemplateSnapshot[];
  seed?: Record<string, Record<string, unknown>>;
} = {}) {
  const db = new FakeFirestore({
    [`organizers/${organizerId}`]: {ownerUserId: "owner-1",
      hostUserIds: ["owner-1"]},
    [connectionPath]: params.connection,
    ...params.seed,
  });
  const calls: string[] = [];
  const provider = {
    exchangeAuthorizationCode: async () => "token",
    verifyAndSubscribe: async (input: {phoneNumberId: string | null}) => {
      calls.push(`verify:${input.phoneNumberId}`);
      return {id: phoneNumberId, businessId: null,
        displayPhoneNumber: "+91 90000 00061", verifiedName: "Lantern Walks",
        qualityRating: null, messagingLimitTier: null};
    },
    listTemplates: async () => {
      calls.push("templates");
      return params.templates?.() ?? [template("1")];
    },
    sendTemplate: async () => {
      throw new MetaProviderError("refused", 190, 401);
    },
    unsubscribe: async () => void calls.push("unsubscribe"),
  };
  const deps = {
    firestore: () => db, checkRateLimit: async () => undefined,
    provider: () => provider,
    tokenStore: {store: async () => secret, access: async () => "token",
      disable: async () => void calls.push("disable")},
    now: () => Timestamp.fromMillis(NOW),
  } as unknown as Parameters<typeof getOrganizerMessagingSetupHandler>[1];
  const request = (data: Record<string, unknown>) => ({
    auth: {uid: "owner-1", token: {}}, data: {organizerId, ...data},
  }) as unknown as CallableRequest<unknown>;
  return {db, deps, calls, request};
}

test("a WhatsApp Business app number connects, with its templates read",
  async () => {
    const h = harness();
    const result = await completeOrganizerWhatsappConnectionHandler(h.request({
      authorizationCode: "sample-code-00000000000001", wabaId}), h.deps);
    assert.deepEqual(h.calls, ["verify:null", "templates"]);
    assert.equal(result.connection?.connectionId, connectionId);
    assert.equal(result.connection?.status, "testing");
    assert.equal(result.connection?.templateSyncStatus, "current");
    assert.equal(result.templates.length, 1);
    assert.equal(h.db.get(connectionPath)?.phoneNumberId, phoneNumberId);
  });

test("a number connects even when its templates cannot be read yet",
  async () => {
    const h = harness({templates: () => {
      throw new MetaProviderError("down", null, 500);
    }});
    const result = await completeOrganizerWhatsappConnectionHandler(h.request({
      authorizationCode: "sample-code-00000000000001", wabaId,
      phoneNumberId}), h.deps);
    assert.equal(result.connection?.status, "testing");
    assert.equal(result.connection?.templateSyncStatus, "failed");
  });

test("opening the setup reads templates again only when they are old, and " +
  "leaves sends in progress bound", async () => {
  const fresh = harness({connection: connection({
    lastHealthSyncAt: Timestamp.fromMillis(NOW - HOUR)})});
  await getOrganizerMessagingSetupHandler(fresh.request({}), fresh.deps);
  assert.deepEqual(fresh.calls, []);

  const old = harness({connection: connection()});
  const result = await getOrganizerMessagingSetupHandler(
    old.request({}), old.deps);
  assert.deepEqual(old.calls, ["templates"]);
  assert.equal(result.templates.length, 1);
  assert.equal(result.connection?.revision, 4);
});

test("a template WhatsApp no longer has stops being offered", async () => {
  let current = [template("1"), template("2")];
  const h = harness({connection: connection({templateSyncStatus:
    "notStarted"}), templates: () => current});
  await getOrganizerMessagingSetupHandler(h.request({}), h.deps);
  await h.db.doc(connectionPath).update({templateSyncStatus: "stale"});
  current = [template("2")];
  const {templates} = await getOrganizerMessagingSetupHandler(
    h.request({}), h.deps);
  assert.deepEqual(templates.map(({name, status}) => [name, status]).sort(),
    [["message_1", "DELETED"], ["message_2", "APPROVED"]]);
});

test("access WhatsApp took away asks the organizer to reconnect", async () => {
  const h = harness({connection: connection(), templates: () => {
    throw new MetaProviderError("expired", 190, 401);
  }});
  const result = await getOrganizerMessagingSetupHandler(
    h.request({}), h.deps);
  assert.equal(result.connection?.status, "tokenRevoked");
  assert.equal(result.connection?.revision, 5);
  // Asking again does not call WhatsApp with a sign-in it refused.
  await getOrganizerMessagingSetupHandler(h.request({}), h.deps);
  assert.deepEqual(h.calls, ["templates"]);
});

test("a test refused for a lost sign-in asks to reconnect", async () => {
  const h = harness({connection: connection({status: "testing"}), seed: {
    "organizerMessageTemplates/template-1": {organizerId, connectionId,
      ...template("1")}}});
  await assert.rejects(sendOrganizerWhatsappTestHandler(h.request({
    connectionId, templateId: "template-1", toE164: "+919000000061",
    templateVariables: {}}), h.deps));
  assert.equal(h.db.get(connectionPath)?.status, "tokenRevoked");
});

test("the setup counts this number's messages by delivery report",
  async () => {
    const report = (id: string, deliveryStatus: string, from = connectionId) =>
      [`organizerMessagingWebhookEvents/${id}`,
        {connectionId: from, deliveryStatus}] as const;
    const h = harness({connection: connection(), seed: Object.fromEntries([
      report("a", "sent"), report("b", "sent"), report("c", "delivered"),
      report("d", "read"), report("e", "failed"),
      report("f", "sent", "another-connection")])});
    const result = await getOrganizerMessagingSetupHandler(
      h.request({}), h.deps);
    assert.deepEqual(result.connection?.messageCounts,
      {sent: 2, delivered: 1, read: 1});
  });

test("disconnecting stops the number and forgets the sign-in", async () => {
  const h = harness({connection: connection()});
  const result = await disconnectOrganizerWhatsappConnectionHandler(
    h.request({connectionId}), h.deps);
  assert.deepEqual(h.calls, ["unsubscribe", "disable"]);
  assert.equal(result.connection?.status, "disconnected");
  assert.equal(result.connection?.messageCounts, null);
  // A disconnected number is never read again.
  await getOrganizerMessagingSetupHandler(h.request({}), h.deps);
  assert.deepEqual(h.calls, ["unsubscribe", "disable"]);
});
