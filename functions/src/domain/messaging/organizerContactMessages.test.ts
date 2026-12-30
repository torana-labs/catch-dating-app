import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {listOrganizerContactMessagesHandler} from
  "./organizerContactMessages";
import {organizerFollowerReceiptId} from "./organizerPostDelivery";
import {seededRecords} from
  "../../platform/testing/storedRecord";

type Docs = Record<string, Record<string, unknown>>;
const at = Timestamp.fromMillis;

const person: Docs = seededRecords({
  "organizers/org-1": {name: "Sunday Table", ownerUserId: "host-1",
    hostUserIds: ["host-1"], hostProfiles: []},
  "organizerContacts/ana": {organizerId: "org-1", linkedUid: "uid-ana",
    identityState: "verified", deletedAt: null, mergedIntoContactId: null},
});

const broadcast = (over: Record<string, unknown> = {}) => ({
  organizerId: "org-1", broadcastId: "b1", eventId: "e1",
  eventName: "Supper", recipientCount: 12, sentAt: at(100),
  recipientContactIds: ["ana"], recipientDeliveryStates: {ana: "available"},
  ...over,
});

const campaignRecipient = (over: Record<string, unknown> = {}) => ({
  organizerId: "org-1", contactId: "ana", campaignId: "c1", status: "read",
  createdAt: at(190), sentAt: at(200), ...over,
});

const moment = (over: Record<string, unknown> = {}) => ({
  momentId: "m1", scope: {kind: "event", eventId: "e1"}, name: "Day before",
  initiation: {kind: "scheduled",
    anchor: "scopeStart", offsetMinutes: -1440},
  sense: "individual", audience: {kind: "subject"},
  action: {kind: "push", notificationType: "eventReminder",
    preferenceKey: "eventReminders"},
  status: "armed", approval: null, origin: "systemDefault", revision: 1,
  ...over,
});

const send = (over: Record<string, unknown> = {}) => ({
  momentId: "m1", recipientKey: "uid:uid-ana", decision: "sent", reason: null,
  dayKey: "2026-12-01", createdAtMillis: 300, actionKind: "push", ...over,
});

const event = {organizerId: "org-1", title: "Supper", status: "active",
  meetingLocation: {name: "Lakeside"}, startTime: at(1), endTime: at(2)};

async function read(
  docs: Docs,
  who: Record<string, unknown> = {contactId: "ana"},
  options: {uid?: string; broken?: string} = {}
) {
  const store = new AudienceTestStore({...person, ...docs});
  const collection = store.collection.bind(store);
  store.collection = (name) => {
    if (name === options.broken) throw new Error("unavailable");
    return collection(name);
  };
  return listOrganizerContactMessagesHandler({
    auth: {uid: options.uid ?? "host-1"},
    data: {organizerId: "org-1", ...who},
  } as CallableRequest<unknown>, {firestore: () => store.asFirestore(),
    checkRateLimit: async () => undefined});
}

test("event updates carry their words, reach and how they landed", async () => {
  const result = await read(seededRecords({
    "organizerBroadcastSummaries/b1": broadcast(),
    "eventBroadcasts/b1": {body: "Doors open at 7."},
    "organizerBroadcastSummaries/b2": broadcast({broadcastId: "b2",
      sentAt: at(150), recipientDeliveryStates: {ana: "failed"}}),
    "organizerBroadcastSummaries/b3": broadcast({broadcastId: "b3",
      organizerId: "org-2"}),
  }));
  assert.equal(result.partial, false);
  assert.deepEqual(result.messages, [
    {messageId: "eventUpdate:b1", kind: "eventUpdate", channel: "app",
      name: "Supper", text: "Doors open at 7.", recipientCount: 12,
      delivery: "sent", sentAtMillis: 100},
    // Its words have expired, so none are shown.
    {messageId: "eventUpdate:b2", kind: "eventUpdate", channel: "app",
      name: "Supper", text: null, recipientCount: 12,
      delivery: "failed", sentAtMillis: 150},
  ]);
});

test("a WhatsApp sender nobody has named was sent nothing", async () => {
  assert.deepEqual(await read({}, {contactId: `unknown_${"a".repeat(40)}`}),
    {organizerId: "org-1", messages: [], partial: false});
  await assert.rejects(read({}, {contactId: "nobody"}), /not found/u);
});

test("a campaign is listed once it went out, by name", async () => {
  const campaign = {organizerId: "org-1", name: "January list",
    organizerPostId: null, audienceCounts: {reachable: 40}};
  const result = await read(seededRecords({
    "organizerCampaignRecipients/r1": campaignRecipient(),
    "organizerCampaigns/c1": campaign,
    "organizerCampaignRecipients/r2": campaignRecipient({campaignId: "c2",
      status: "suppressed"}),
    "organizerCampaigns/c2": campaign,
  }));
  assert.deepEqual(result.messages, [{messageId: "campaign:c1",
    kind: "campaign", channel: "whatsapp", name: "January list", text: null,
    recipientCount: 40, delivery: "sent", sentAtMillis: 200}]);
});

test("a follower update sent in the app and on WhatsApp is one message",
  async () => {
    const result = await read(seededRecords({
      "organizers/org-1/posts/p1": {text: "New dates are up.",
        status: "active", createdAt: at(180)},
      "organizers/org-1/posts/p2": {text: "Not for them", status: "active",
        createdAt: at(181)},
      [`organizerPostDeliveryRecipients/${
        organizerFollowerReceiptId("p1", "uid-ana")}`]: {
        organizerId: "org-1", postId: "p1", excluded: false,
        activityStatus: "created", createdAt: at(185)},
      "organizerCampaignRecipients/r1": campaignRecipient(),
      "organizerCampaigns/c1": {organizerId: "org-1", name: "Update",
        organizerPostId: "p1", audienceCounts: {reachable: 4}},
    }));
    assert.deepEqual(result.messages, [{messageId: "followerUpdate:p1",
      kind: "followerUpdate", channel: "app", name: null,
      text: "New dates are up.", recipientCount: null, delivery: "sent",
      sentAtMillis: 185}]);
  });

test("reminders show their words, automations their name", async () => {
  const result = await read(seededRecords({
    "events/e1": event,
    "organizerMoments/m1": moment(),
    "organizerMomentSends/s1": send(),
    "organizerMoments/m2": moment({momentId: "m2", name: "Welcome",
      scope: {kind: "organizer", organizerId: "org-1"},
      action: {kind: "sendTemplate", connectionId: "x", templateId: "t",
        variables: {}}}),
    "organizerMomentSends/s2": send({momentId: "m2",
      recipientKey: "contact:ana", actionKind: "sendTemplate",
      createdAtMillis: 400, deliveryState: "unknown"}),
    "organizerMomentSends/s3": send({decision: "suppressed"}),
  }));
  assert.deepEqual(result.messages.map(({messageId, name, channel, delivery}) =>
    [messageId, name, channel, delivery]), [
    ["automatic:s1", "Day before", "app", "sent"],
    ["automatic:s2", "Welcome", "whatsapp", "unconfirmed"],
  ]);
  assert.match(result.messages[0].text ?? "", /Lakeside/u);
  assert.equal(result.messages[1].text, null);
});

test("another organizer's reminders to the same account stay theirs",
  async () => {
    const result = await read(seededRecords({
      "events/e1": {...event, organizerId: "org-2"},
      "organizerMoments/m1": moment(),
      "organizerMomentSends/s1": send(),
      "organizerMoments/m2": moment({momentId: "m2",
        scope: {kind: "organizer", organizerId: "org-2"}}),
      "organizerMomentSends/s2": send({momentId: "m2"}),
    }));
    assert.deepEqual(result.messages, []);
  });

test("a conversation that knows only the app account finds the contact",
  async () => {
    const docs = seededRecords({"organizerBroadcastSummaries/b1": broadcast()});
    const linked = await read(docs, {linkedUid: "uid-ana"});
    assert.equal(linked.messages.length, 1);
    const unknown = await read(docs, {linkedUid: "uid-other"});
    assert.deepEqual(unknown.messages, []);
  });

test("a merged contact answers with the record that kept its history",
  async () => {
    const result = await read(seededRecords({
      "organizerBroadcastSummaries/b1": broadcast(),
      "organizerContacts/old": {organizerId: "org-1", linkedUid: null,
        deletedAt: null, identityState: "merged", mergedIntoContactId: "ana"},
    }), {contactId: "old"});
    assert.equal(result.messages.length, 1);
  });

test("a source that cannot be read leaves the others and says so", async () => {
  const result = await read(seededRecords({
    "organizerBroadcastSummaries/b1": broadcast(),
  }), {contactId: "ana"}, {broken: "organizerMomentSends"});
  assert.equal(result.messages.length, 1);
  assert.equal(result.partial, true);
});

test("other organizers' people and strangers are refused", async () => {
  const refused = (code: string) => (error: unknown) =>
    error instanceof HttpsError && error.code === code;
  await assert.rejects(read({"organizerContacts/else": {organizerId: "org-2",
    deletedAt: null}}, {contactId: "else"}), refused("not-found"));
  await assert.rejects(read({}, {contactId: "ana"}, {uid: "stranger"}),
    refused("permission-denied"));
  await assert.rejects(read({}, {}), refused("invalid-argument"));
});
