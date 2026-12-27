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
import {organizerWhatsappThreadId} from "./organizerWhatsappThreads";
import {ingestMetaWhatsappWebhook, processOrganizerMessagingWebhookEvent} from
  "./organizerWhatsappWebhook";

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
    const db = store({"organizerContacts/asha": contact(),
      "organizerContacts/asha-elsewhere": contact({organizerId: "org-2"}),
      "organizerContacts/asha-deleted": contact({deletedAt: now}),
      "organizerContacts/asha-hidden": contact({hiddenAt: now}),
      "organizerContacts/asha-merged": contact({identityState: "merged",
        mergedIntoContactId: "asha"})});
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
      {"organizerContacts/asha-elsewhere": contact({organizerId: "org-2"})},
      {"organizerContacts/asha-deleted": contact({deletedAt: now})},
      {"organizerContacts/asha": contact(),
        "organizerContacts/her-brother": contact({displayName: "Dev"})},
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
  const state = (contactId: string) => ({
    [`organizerContactChannelStates/${
      organizerContactChannelStateId("org-1", contactId)}`]:
      {organizerId: "org-1", contactId, endpointHash,
        suppressionStatus: "none"}});
  const db = store({"organizerContacts/asha": contact(),
    "organizerContacts/dev": contact(), ...state("asha"), ...state("dev")});
  await deliver(db);
  assert.deepEqual(threads(db).map((thread) => thread.contactId), [unknownId]);
});

test("a repeated message is kept once, and the next joins its conversation",
  async () => {
    for (const people of [{}, {"organizerContacts/asha": contact()}] as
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
    const known = store({"organizerContacts/asha": contact()});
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
      for (const people of [{}, {"organizerContacts/asha": contact()}] as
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
    const db = store({"organizerContacts/asha": contact()});
    await deliver(db, {type: "image", text: undefined,
      image: {id: "9001", caption: "Stop"}});
    assert.equal(rows(db, WHATSAPP_ENDPOINT_STOPS).length, 1);
    assert.deepEqual(states(db).map((state) => state.suppressionStatus),
      ["optedOut"]);
  });

test("the number is held only until the message has been placed", async () => {
  for (const people of [{}, {"organizerContacts/asha": contact()}] as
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
    const db = store({"organizerContacts/asha": contact()});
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

test("a campaign reply stays on the guest the campaign was sent to",
  async () => {
    const db = store({"organizerContacts/asha": contact(),
      "organizerContacts/dev": contact(),
      "organizerCampaigns/campaign-1": {organizerId: "org-1",
        eventId: "event-1", deliveryCounts: {sent: 1}},
      "organizerCampaignRecipients/recipient-1": {organizerId: "org-1",
        campaignId: "campaign-1", contactId: "dev", status: "sent",
        providerMessageId: "wamid.campaign", programRecipient: null}});
    await deliver(db, {context: {id: "wamid.campaign"}});
    assert.deepEqual(threads(db).map(({contactId, eventIds}) =>
      ({contactId, eventIds})), [{contactId: "dev", eventIds: ["event-1"]}]);
    assert.equal(db.docs["organizerCampaignRecipients/recipient-1"].status,
      "replied");
  });
