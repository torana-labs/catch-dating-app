import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {OrganizerMessagingWebhookEventDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {validateOrganizerContactChannelStateDocument} from
  "../../platform/generated/validators/organizerContactChannelStateDocument";
import {validateOrganizerMessagingWebhookEventDocument} from
  "../../platform/generated/validators/organizerMessagingWebhookEventDocument";
import {hashEndpoint} from "../../platform/delivery/endpointHash";
import {WHATSAPP_ENDPOINT_STOPS} from
  "../../platform/contact/organizerWhatsappStops";
import {organizerContactChannelStateId} from
  "../audience/contactChannelState";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {organizerWhatsappThreadId, sendOrganizerWhatsappReplyHandler} from
  "./organizerWhatsappThreads";
import {hostWhatsappThreadView} from
  "../../surfaces/host/hostReadModels/whatsappThreadViewStore";
import {ingestMetaWhatsappWebhook, processOrganizerMessagingWebhookEvent} from
  "./organizerWhatsappWebhook";
import {seededRecords} from "../../platform/testing/storedRecord";

const appSecret = "sample-signing-secret";
const now = Timestamp.fromMillis(1_720_000_001_000);
const phone = "+919999999999";
const endpointHash = hashEndpoint(phone);
const unknownId = `unknown_${endpointHash.slice(0, 40)}`;

function contact(change: Record<string, unknown> = {}) {
  return {organizerId: "org-1", displayName: "Asha", phoneE164: phone,
    displayNameOverride: null, linkedUid: null, identityState: "unlinked",
    deletedAt: null, hiddenAt: null, mergedIntoContactId: null, ...change};
}

function store(docs: Record<string, Record<string, unknown>> = {}) {
  return new AudienceTestStore({
    "organizerSenderConnections/sender-1": {provider: "metaCloudApi",
      phoneNumberId: "123456", wabaId: "700123", organizerId: "org-1",
      channel: "whatsapp", status: "active"}, ...docs});
}

const programs = {recordHouseholdStop: async () => undefined,
  routeInbound: async () => ({kind: "notProgramme" as const})};

/** Delivers one signed message the way WhatsApp does, then processes it. */
async function deliver(db: AudienceTestStore, message:
  Record<string, unknown> = {}, edit?: (event: Record<string, unknown>) =>
  void) {
  const rawBody = Buffer.from(JSON.stringify({entry: [{id: "700123", changes: [
    {value: {metadata: {phone_number_id: "123456"}, messages: [{
      id: "wamid.in.1", from: "919999999999", timestamp: "1720000000",
      type: "text", text: {body: "Is parking free?"}, ...message}]}}]}]}));
  const added = await ingestMetaWhatsappWebhook({db: db.asFirestore(), rawBody,
    signatureHeader: "sha256=" + createHmac("sha256", appSecret)
      .update(rawBody).digest("hex"), appSecret, now});
  for (const {id, event} of rows(db, "organizerMessagingWebhookEvents")
    .map(({id, data}) => ({id, event: data}))) {
    edit?.(event);
    assert.ok(validateOrganizerMessagingWebhookEventDocument(event));
    await processOrganizerMessagingWebhookEvent({db: db.asFirestore(),
      eventId: id, event: event as unknown as
        OrganizerMessagingWebhookEventDocument, now, programs});
  }
  return added;
}

function rows(db: AudienceTestStore, collection: string) {
  return Object.entries(db.docs)
    .filter(([path]) => path.startsWith(`${collection}/`))
    .map(([path, data]) => ({id: path.slice(collection.length + 1), data}));
}
const threads = (db: AudienceTestStore) =>
  rows(db, "organizerWhatsappThreads").map(({data}) => data);
const states = (db: AudienceTestStore) =>
  rows(db, "organizerContactChannelStates").map(({data}) => data);
const consents = (db: AudienceTestStore) => Object.keys(db.docs).filter(
  (path) => /ermission|consent/iu.test(path));

test("a guest who has only had a receipt reaches the inbox as themselves",
  async () => {
    const db = store(seededRecords({"organizerContacts/asha": contact(),
      "organizerContacts/asha-elsewhere": contact({organizerId: "org-2"}),
      "organizerContacts/asha-deleted": contact({deletedAt: now}),
      "organizerContacts/asha-hidden": contact({hiddenAt: now}),
      "organizerContacts/asha-merged": contact({identityState: "merged",
        mergedIntoContactId: "asha"})}));
    await deliver(db);
    const [thread, ...others] = threads(db);
    assert.equal(others.length, 0);
    assert.equal(thread.contactId, "asha");
    assert.equal(thread.lastMessageBody, "Is parking free?");
    // The reply is on record, and is no permission to market to them.
    const [state] = states(db);
    assert.ok(validateOrganizerContactChannelStateDocument(state));
    assert.equal(state.contactId, "asha");
    assert.equal(state.suppressionStatus, "none");
    assert.deepEqual(consents(db), []);
  });

test("a number no one or several people hold reaches the inbox as unknown",
  async () => {
    for (const people of [
      seededRecords({"organizerContacts/asha-elsewhere": contact({organizerId: "org-2"})}),
      seededRecords({"organizerContacts/asha-deleted": contact({deletedAt: now})}),
      seededRecords({"organizerContacts/asha": contact(),
        "organizerContacts/her-brother": contact({displayName: "Dev"})}),
    ] as Record<string, Record<string, unknown>>[]) {
      const db = store(people);
      await deliver(db);
      const [thread, ...others] = threads(db);
      assert.equal(others.length, 0);
      assert.equal(thread.organizerId, "org-1");
      assert.equal(thread.contactId, unknownId);
      assert.equal(thread.threadId,
        organizerWhatsappThreadId("org-1", unknownId));
      // Nobody is created, matched or given permission by writing in.
      assert.deepEqual(states(db), []);
      assert.deepEqual(consents(db), []);
      assert.deepEqual(rows(db, "organizerContacts").length,
        Object.keys(people).length);
    }
  });

test("two people already on one number do not hide its messages", async () => {
  const state = (contactId: string) => (seededRecords({
    [`organizerContactChannelStates/${
      organizerContactChannelStateId("org-1", contactId)}`]:
      {organizerId: "org-1", contactId, endpointHash,
        suppressionStatus: "none"}}));
  const db = store(seededRecords({"organizerContacts/asha": contact(),
    "organizerContacts/dev": contact(), ...state("asha"), ...state("dev")}));
  await deliver(db);
  assert.deepEqual(threads(db).map((thread) => thread.contactId), [unknownId]);
});

test("a repeated message is kept once, and the next joins its conversation",
  async () => {
    for (const people of [{}, seededRecords({"organizerContacts/asha": contact()})] as
      Record<string, Record<string, unknown>>[]) {
      const db = store(people);
      assert.equal(await deliver(db), 1);
      assert.equal(await deliver(db), 0);
      await deliver(db, {id: "wamid.in.2", text: {body: "Thanks!"},
        timestamp: "1720000060"});
      const [thread, ...others] = threads(db);
      assert.equal(others.length, 0);
      assert.equal(thread.messageCount, 2);
      assert.equal(thread.lastMessageBody, "Thanks!");
    }
  });

test("a STOP opts out the person it matches and opens no unknown thread",
  async () => {
    const known = store(seededRecords({"organizerContacts/asha": contact()}));
    await deliver(known, {text: {body: "STOP"}});
    assert.deepEqual(states(known).map((state) => [state.contactId,
      state.suppressionStatus, state.suppressionSource]),
    [["asha", "optedOut", "inboundStop"]]);
    const unknown = store();
    await deliver(unknown, {text: {body: "STOP"}});
    assert.deepEqual(threads(unknown), []);
    for (const db of [known, unknown]) {
      assert.equal(rows(db, WHATSAPP_ENDPOINT_STOPS).length, 1);
    }
  });

test("a photo, voice note or file reaches the inbox as one plain line",
  async () => {
    for (const [message, line] of [
      [{type: "image", image: {id: "9001", mime_type: "image/jpeg"}},
        "Sent a photo. Open WhatsApp to see it."],
      [{type: "image", image: {id: "9001", caption: " Paid for two "}},
        "Sent a photo. Open WhatsApp to see it.\nPaid for two"],
      [{type: "audio", audio: {id: "9001", voice: true}},
        "Sent a voice note. Open WhatsApp to hear it."],
      [{type: "audio", audio: {id: "9001"}},
        "Sent a file. Open WhatsApp to see it."],
      [{type: "document", document: {id: "9001", filename: "receipt.pdf"}},
        "Sent a file. Open WhatsApp to see it."],
      [{type: "video", video: {id: "9001"}},
        "Sent a video. Open WhatsApp to see it."],
    ] as [Record<string, unknown>, string][]) {
      for (const people of [{}, seededRecords({"organizerContacts/asha": contact()})] as
        Record<string, Record<string, unknown>>[]) {
        const db = store(people);
        await deliver(db, {text: undefined, ...message});
        const [thread, ...others] = threads(db);
        assert.equal(others.length, 0);
        assert.equal(thread.lastMessageBody, line);
        assert.equal(thread.contactId,
          "organizerContacts/asha" in people ? "asha" : unknownId);
        // Nothing that could fetch the file, and no number, is left behind.
        const [{data}] = rows(db, "organizerMessagingWebhookEvents");
        assert.equal(data.senderPhoneE164, null);
        assert.doesNotMatch(JSON.stringify(db.docs), /9001|receipt\.pdf/u);
      }
    }
  });

test("STOP written under a photo stops messages like STOP on its own",
  async () => {
    const db = store(seededRecords({"organizerContacts/asha": contact()}));
    await deliver(db, {type: "image", text: undefined,
      image: {id: "9001", caption: "Stop"}});
    assert.equal(rows(db, WHATSAPP_ENDPOINT_STOPS).length, 1);
    assert.deepEqual(states(db).map((state) => state.suppressionStatus),
      ["optedOut"]);
  });

test("the number is held only until the message has been placed", async () => {
  for (const people of [{}, seededRecords({"organizerContacts/asha": contact()})] as
    Record<string, Record<string, unknown>>[]) {
    const db = store(people);
    let waiting: unknown;
    await deliver(db, {}, (event) => {
      waiting = event.senderPhoneE164;
    });
    assert.equal(waiting, phone);
    const [{data}] = rows(db, "organizerMessagingWebhookEvents");
    assert.equal(data.processingStatus, "processed");
    assert.equal(data.senderPhoneE164, null);
  }
  // A number whose event stops belonging to an organizer is forgotten too.
  const lost = store();
  await deliver(lost, {}, (event) => {
    event.connectionId = null;
  });
  const [{data}] = rows(lost, "organizerMessagingWebhookEvents");
  assert.equal(data.processingStatus, "unmatched");
  assert.equal(data.senderPhoneE164, null);
});

test("a message queued before numbers were kept still reaches the inbox",
  async () => {
    const db = store(seededRecords({"organizerContacts/asha": contact()}));
    await deliver(db, {}, (event) => {
      delete event.senderPhoneE164;
    });
    assert.deepEqual(threads(db).map((thread) => thread.contactId),
      [unknownId]);
  });

test("a button tapped on an event message stays with the event", async () => {
  const db = store();
  let waiting: unknown;
  await deliver(db, {type: "button",
    button: {payload: "event-choice:one", text: "On my way"}}, (event) => {
    waiting = event.senderPhoneE164;
  });
  assert.equal(waiting, null);
  assert.deepEqual(threads(db), []);
});

/** The host answers the one conversation; what reached WhatsApp. */
async function answer(db: AudienceTestStore, millis = now.toMillis()) {
  const [thread] = threads(db);
  const sent: {toE164: string; body: string}[] = [];
  const deps = {firestore: () => db.asFirestore(),
    now: () => Timestamp.fromMillis(millis),
    checkRateLimit: async () => undefined,
    tokenStore: {access: async () => "token"},
    provider: () => ({sendText: async (message:
      {toE164: string; body: string}) => {
      sent.push({toE164: message.toE164, body: message.body});
      return {providerMessageId: "wamid.out.1"};
    }})} as unknown as Parameters<
      typeof sendOrganizerWhatsappReplyHandler>[1];
  let refused: string | null = null;
  await sendOrganizerWhatsappReplyHandler({auth: {uid: "host-1", token: {}},
    rawRequest: {}, data: {organizerId: "org-1", threadId: thread.threadId,
      body: "Yes, it is.", idempotencyKey: "reply-key-1",
      expectedLastInboundAtMillis:
        (thread.lastInboundAt as Timestamp).toMillis()}} as unknown as
      CallableRequest<unknown>, deps).catch((error: Error) => {
    refused = error.message;
  });
  return {sent, refused};
}

const answerable = seededRecords({"organizers/org-1": {name: "Sunday Table",
  ownerUserId: "host-1", hostUserIds: ["host-1"], hostProfiles: []},
"organizerSenderConnections/sender-1": {provider: "metaCloudApi",
  phoneNumberId: "123456", wabaId: "700123", organizerId: "org-1",
  channel: "whatsapp", status: "active", secretVersionResource: "projects/demo/secrets/sender/versions/1"}});

test("a host sees an unknown number and answers it within the day",
  async () => {
    const db = store(answerable);
    await deliver(db);
    const [thread] = threads(db);
    assert.equal(thread.senderPhoneE164, phone);
    assert.equal(hostWhatsappThreadView(String(thread.threadId), thread,
      undefined, now.toMillis())?.displayName, phone);
    assert.deepEqual(await answer(db, now.toMillis() + 25 * 60 * 60 * 1000),
      {sent: [], refused: "The WhatsApp customer-service window is closed. " +
        "Use an approved template instead."});
    assert.deepEqual(await answer(db),
      {sent: [{toE164: phone, body: "Yes, it is."}], refused: null});
  });

test("a contact's number is never copied to their conversation", async () => {
  const db = store(seededRecords({"organizerContacts/asha": contact()}));
  await deliver(db);
  assert.equal("senderPhoneE164" in threads(db)[0], false);
});

test("an unknown number that said STOP is never answered", async () => {
  const db = store(answerable);
  await deliver(db);
  await deliver(db, {id: "wamid.in.2", text: {body: "Stop"}});
  assert.deepEqual(await answer(db), {sent: [],
    refused: "WhatsApp messages to this number are stopped."});
});

for (const [name, blocked] of [
  ["staff blocked", {adminSuppressed: true, suppressionStatus: "none"}],
  ["who opted out", {adminSuppressed: false, suppressionStatus: "optedOut"}],
] as const) {
  test(`a shared number with someone ${name} is never answered`, async () => {
    const db = store(seededRecords({...answerable, "organizerContacts/asha": contact(),
      "organizerContacts/dev": contact()}));
    await deliver(db);
    const [thread] = threads(db);
    Object.assign(db.docs, seededRecords({"organizerContactChannelStates/dev": {
      organizerId: "org-1", contactId: "dev", channel: "whatsapp",
      endpointHash: thread.endpointHash, ...blocked}}));
    assert.deepEqual(await answer(db), {sent: [],
      refused: "WhatsApp messages to this number are stopped."});
  });
}

test("a number shared by more people than we read is never answered",
  async () => {
    const db = store(answerable);
    await deliver(db);
    const [thread] = threads(db);
    for (let i = 0; i < 50; i++) {
      Object.assign(db.docs, seededRecords({[`organizerContactChannelStates/p${i}`]: {
        organizerId: "org-1", contactId: `p${i}`, channel: "whatsapp",
        endpointHash: thread.endpointHash, adminSuppressed: false,
        suppressionStatus: "none"}}));
    }
    assert.deepEqual(await answer(db), {sent: [],
      refused: "WhatsApp messages to this number are stopped."});
  });

test("an unknown number we did not keep sends the host to WhatsApp",
  async () => {
    const db = store(answerable);
    await deliver(db, {}, (event) => {
      delete event.senderPhoneE164;
    });
    assert.deepEqual(await answer(db), {sent: [],
      refused: "We don’t have this number. Answer them in WhatsApp."});
    // Their next message brings it.
    await deliver(db, {id: "wamid.in.2"});
    assert.equal((await answer(db)).sent[0].toE164, phone);
  });

test("a campaign reply stays on the guest the campaign was sent to",
  async () => {
    const db = store(seededRecords({"organizerContacts/asha": contact(),
      "organizerContacts/dev": contact(),
      "organizerCampaigns/campaign-1": {organizerId: "org-1",
        eventId: "event-1", deliveryCounts: {sent: 1}},
      "organizerCampaignRecipients/recipient-1": {organizerId: "org-1",
        campaignId: "campaign-1", contactId: "dev", status: "sent",
        providerMessageId: "wamid.campaign", programRecipient: null}}));
    await deliver(db, {context: {id: "wamid.campaign"}});
    assert.deepEqual(threads(db).map(({contactId, eventIds}) =>
      ({contactId, eventIds})), [{contactId: "dev", eventIds: ["event-1"]}]);
    assert.equal(db.docs["organizerCampaignRecipients/recipient-1"].status,
      "replied");
  });
