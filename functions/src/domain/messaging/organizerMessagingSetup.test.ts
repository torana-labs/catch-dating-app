import assert from "node:assert/strict";
import {afterEach, beforeEach, test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {OrganizerSenderConnectionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {
  MetaProviderError, type MetaTemplateDraft, type MetaTemplateSnapshot,
} from "../../platform/delivery/organizerWhatsappProvider";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {
  completeOrganizerWhatsappConnectionHandler,
  disconnectOrganizerWhatsappConnectionHandler,
  getOrganizerMessagingSetupHandler,
  sendOrganizerWhatsappTestHandler,
} from "./organizerMessagingSetup";
import {organizerSenderConnectionId} from "./organizerCampaignModel";
import {STARTER_MESSAGES} from "./organizerStarterMessages";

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

function starter(draft: MetaTemplateDraft,
  status: MetaTemplateSnapshot["status"],
  bodyText = draft.body): MetaTemplateSnapshot {
  return {...template(`starter-${draft.name}`, status), name: draft.name,
    variableNames: Object.keys(draft.examples), bodyText};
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
  /** Whether the account takes a new message. By default it takes none. */
  takes?: (name: string) => boolean;
  now?: () => number;
  seed?: Record<string, Record<string, unknown>>;
} = {}) {
  const db = new FakeFirestore({
    [`organizers/${organizerId}`]: {ownerUserId: "owner-1",
      hostUserIds: ["owner-1"]},
    [connectionPath]: params.connection,
    ...params.seed,
  });
  const calls: string[] = [];
  const offered: Array<{wabaId: string; template: MetaTemplateDraft}> = [];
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
    createTemplate: async (input: {
      wabaId: string; template: MetaTemplateDraft;
    }) => {
      offered.push(input);
      if (!params.takes?.(input.template.name)) {
        throw new MetaProviderError("refused", 100, 400);
      }
      return starter(input.template, "PENDING");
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
    now: () => Timestamp.fromMillis(params.now?.() ?? NOW),
  } as unknown as Parameters<typeof getOrganizerMessagingSetupHandler>[1];
  const request = (data: Record<string, unknown>) => ({
    auth: {uid: "owner-1", token: {}}, data: {organizerId, ...data},
  }) as unknown as CallableRequest<unknown>;
  return {db, deps, calls, offered, request};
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

test("a stopped WhatsApp sends no test and leaves the number as it is",
  async () => {
    const h = harness({connection: connection({status: "testing"}), seed: {
      "messagingStops/platform": {channels: ["whatsapp"]},
      "organizerMessageTemplates/template-1": {organizerId, connectionId,
        ...template("1")}}});
    await assert.rejects(sendOrganizerWhatsappTestHandler(h.request({
      connectionId, templateId: "template-1", toE164: "+919000000061",
      templateVariables: {}}), h.deps), {code: "unavailable"});
    assert.equal(h.db.get(connectionPath)?.status, "testing");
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

const starterNames = ["event_payment_request", "guest_payment_receipt",
  "guest_refund_receipt", "host_membership_renewal_reminder"];
const states = (state: string) =>
  Object.fromEntries(starterNames.map((name) => [name, state]));

test("the starter messages are our four guest messages, with the " +
  "organizer's number as the sender", () => {
  assert.deepEqual(Object.fromEntries(STARTER_MESSAGES.map(
    ({name, body}) => [name, body])), {
    guest_payment_receipt: "Hi {{first_name}}, {{organizer_name}} received " +
      "your payment of {{amount}} for {{item_name}}. Reference: " +
      "{{reference}}. Keep this message as your receipt.",
    guest_refund_receipt: "Hi {{first_name}}, {{organizer_name}} refunded " +
      "{{amount}} of your payment for {{item_name}} ({{refunded_total}} " +
      "refunded in all). Your bank or card provider decides when it " +
      "reaches your account.",
    host_membership_renewal_reminder: "Hi {{first_name}}, it's time to " +
      "renew your {{plan_name}} membership with {{organizer_name}} " +
      "({{amount}}). Renewal date: {{renewal_date}}. Open " +
      "{{renew_link}} to renew.",
    event_payment_request: "Hi {{first_name}}, {{organizer_name}} is " +
      "offering you a spot at {{event_name}}. Pay them {{amount}} at " +
      "{{pay_link}} by {{pay_by}} to take it.",
  });
  for (const {body, examples} of STARTER_MESSAGES) {
    assert.deepEqual([...body.matchAll(/\{\{([a-z_]+)\}\}/gu)]
      .map(([, name]) => name).sort(), Object.keys(examples).sort());
    // WhatsApp ignores punctuation when it refuses a variable at an edge.
    assert.doesNotMatch(body,
      /^[^\p{L}\p{N}]*\{\{|\}\}[^\p{L}\p{N}]*$/u);
  }
});

test("connecting adds the starter messages to that account, and they wait " +
  "for WhatsApp", async () => {
  const h = harness({takes: () => true});
  const result = await completeOrganizerWhatsappConnectionHandler(h.request({
    authorizationCode: "sample-code-00000000000001", wabaId}), h.deps);
  assert.deepEqual(h.offered.map(({template: {name}}) => name).sort(),
    starterNames);
  assert.ok(h.offered.every((offer) => offer.wabaId === wabaId));
  assert.deepEqual(result.templates.filter(({status}) => status === "PENDING")
    .map(({name}) => name).sort(), starterNames);
  assert.deepEqual(h.db.get(connectionPath)?.starterMessages, states("added"));
  // What reviewers read is not kept with the message.
  const kept = await h.db.collection("organizerMessageTemplates").get();
  assert.ok(kept.docs.every((doc) => !("bodyText" in (doc.data() ?? {}))));
});

test("a message already there is never added again or replaced", async () => {
  const [own, ...ours] = STARTER_MESSAGES;
  const h = harness({takes: () => true, connection: connection(),
    templates: () => [starter(own, "APPROVED", "Our own receipt."),
      ...ours.map((draft) => starter(draft, "REJECTED"))]});
  const result = await getOrganizerMessagingSetupHandler(
    h.request({}), h.deps);
  assert.deepEqual(h.offered, []);
  assert.deepEqual(h.db.get(connectionPath)?.starterMessages,
    {...states("added"), [own.name]: "kept"});
  // One WhatsApp turned down is shown as it is, not sent in again.
  assert.equal(result.templates.filter(({status}) =>
    status === "REJECTED").length, 3);
});

test("the same name in another language does not stand in for ours",
  async () => {
    const h = harness({takes: () => true, connection: connection(),
      templates: () => STARTER_MESSAGES.map((draft) =>
        ({...starter(draft, "APPROVED"), language: "hi"}))});
    await getOrganizerMessagingSetupHandler(h.request({}), h.deps);
    assert.equal(h.offered.length, 4);
  });

test("one refused message stops no other, and is tried again an hour later",
  async () => {
    let now = NOW;
    let refused = "guest_refund_receipt";
    const taken: MetaTemplateSnapshot[] = [];
    const h = harness({connection: connection({status: "testing"}),
      now: () => now, templates: () => taken,
      takes: (name) => name !== refused});
    const read = () => getOrganizerMessagingSetupHandler(
      h.request({}), h.deps);
    const result = await read();
    assert.equal(result.templates.length, 3);
    assert.equal(result.connection?.templateSyncStatus, "current");
    assert.deepEqual(h.db.get(connectionPath)?.starterMessages,
      {...states("added"), [refused]: "failed"});
    taken.push(...STARTER_MESSAGES.filter(({name}) => name !== refused)
      .map((draft) => starter(draft, "APPROVED")));

    now += 10 * 60 * 1000;
    await read();
    assert.equal(h.offered.length, 4);
    const tried = refused;
    refused = "";
    now += HOUR;
    await read();
    assert.deepEqual(h.offered.slice(4).map(({template: {name}}) => name),
      [tried]);
    assert.deepEqual(h.db.get(connectionPath)?.starterMessages,
      states("added"));
  });

test("a starter message the organizer deleted stays deleted, reconnecting " +
  "included", async () => {
  const h = harness({takes: () => true, templates: () => [],
    connection: {...connection(), starterMessages: states("added")} as
      ReturnType<typeof connection>});
  await getOrganizerMessagingSetupHandler(h.request({}), h.deps);
  await completeOrganizerWhatsappConnectionHandler(h.request({
    authorizationCode: "sample-code-00000000000001", wabaId}), h.deps);
  assert.deepEqual(h.offered, []);
});
