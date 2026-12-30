import {seedDoc} from
  "../../../platform/testing/storedRecord";
import {getEmulatorFirestore} from "../../../platform/testing/emulatorFirestore";
import assert from "node:assert/strict";
import test from "node:test";
import {randomUUID} from "node:crypto";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {eventChatMembershipId, updateEventChatAccessHandler} from
  "./eventChatAccess";
import {alertEventChatMembers, eventChatQuietMillis} from
  "./eventChatAlerts";
import {blockDocId} from "../../safety/blocking";
import {buildFcmMessage, type FcmParams} from "../../../platform/push/notifications";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;

/** One open room with a host and two guests who can be alerted. */
async function room() {
  assert.match(emulator!, /^(127\.0\.0\.1|localhost):[0-9]+$/u);
  const suffix = randomUUID();
  const eventId = `event-${suffix}`;
  const organizerId = `org-${suffix}`;
  const [host, sara, omar] = ["host", "sara", "omar"].map((name) =>
    `${name}-${suffix}`);
  const app = initializeApp({projectId: "demo-catch-form-payments"}, suffix);
  const db = getEmulatorFirestore(app);
  const ref = (collection: string, id: string) =>
    db.collection(collection).doc(id);
  const change = (uid: string, action: string, revision: number) =>
    updateEventChatAccessHandler({auth: {uid,
      token: {phone_number: "+919000000001"}}, data: {expectedUid: uid,
      eventId, action, expectedRevision: revision, requestId: randomUUID(),
      termsVersion: action === "join" ? "event-chat-v1" : null,
    }} as CallableRequest<unknown>, {db: () => db,
      now: () => Timestamp.now(), rateLimit: async () => undefined});
  await seedDoc(ref("events", eventId), {organizerId, name: "Supper at Six",
    status: "active"});
  await seedDoc(ref("organizers", organizerId), {ownerUserId: host,
    hostUserId: host, hostUserIds: [], hostProfiles: []});
  for (const uid of [host, sara, omar]) {
    await seedDoc(ref("users", uid), {displayName: uid.split("-")[0],
      profileComplete: true});
    await seedDoc(ref("users", uid).collection("pushInstallations").doc("phone"), {
      appRole: uid === host ? "host" : "consumer", token: `token-${uid}`});
    if (uid === host) continue;
    await seedDoc(ref("eventBookings", `${eventId}_${uid}`), {eventId, organizerId,
      uid, status: "signedUp"});
  }
  await change(host, "open", 0);
  for (const uid of [host, sara, omar]) await change(uid, "join", 0);

  const sent: FcmParams[] = [];
  let sequence = 0;
  let clock = Date.now();
  const deps = {db: () => db, nowMillis: () => clock,
    send: async (params: FcmParams) => {
      sent.push(params);
    }};
  const post = async (uid: string, overrides: object = {}) => {
    const id = `message-${randomUUID()}`;
    await seedDoc(ref("eventChatMessages", id), {eventId, organizerId, uid,
      sequence: ++sequence, text: "Private message body", kind: "text",
      replyToMessageId: null, status: "visible", payloadHash: "a".repeat(64),
      reactionCounts: {like: 0, love: 0, laugh: 0, wow: 0, sad: 0, thanks: 0},
      createdAt: Timestamp.fromMillis(clock), removedAt: null, ...overrides});
    return id;
  };
  /** Who a message alerts, with what each phone shows. */
  const alerted = async (messageId: string, send = deps.send) => {
    sent.length = 0;
    await alertEventChatMembers(messageId, {...deps, send});
    return Object.fromEntries(sent.map((push) =>
      [push.recipientUid!.split("-")[0], push.body]));
  };
  return {db, ref, eventId, organizerId, host, sara, omar, change, post,
    alerted, sent, wait: (millis: number) => {
      clock += millis;
    }, close: () => deleteApp(app)};
}
const announcement = "New announcement from the organizer.";
const reply = "Someone replied to your message.";
const news = "New messages in the event chat.";

test("a busy room alerts each person once an hour", {skip: !emulator},
  async () => {
    const r = await room();
    try {
      const first = await r.post(r.host);
      assert.deepEqual(await r.alerted(first), {sara: news, omar: news});
      const push = r.sent.find((item) => item.recipientUid === r.sara)!;
      assert.equal(push.title, "Supper at Six");
      assert.equal(JSON.stringify(r.sent).includes("Private message"), false);
      assert.deepEqual(buildFcmMessage(push).data, {type: "eventChatMessage",
        eventId: r.eventId, organizerId: r.organizerId, messageId: first,
        notificationId: push.notificationId, recipientUid: r.sara,
        appRole: "consumer"});
      // A retried event, and a second message, stay quiet.
      assert.deepEqual(await r.alerted(first), {});
      assert.deepEqual(await r.alerted(await r.post(r.host)), {});
      // Someone who has heard nothing yet still does.
      assert.deepEqual(await r.alerted(await r.post(r.sara)), {host: news});
      r.wait(eventChatQuietMillis);
      assert.deepEqual(await r.alerted(await r.post(r.sara)),
        {host: news, omar: news});
    } finally {
      await r.close();
    }
  });

test("announcements and replies are heard through the quiet hour",
  {skip: !emulator}, async () => {
    const r = await room();
    try {
      const question = await r.post(r.sara);
      await r.alerted(question);
      const answer = await r.post(r.omar, {replyToMessageId: question});
      assert.deepEqual(await r.alerted(answer), {sara: reply});
      assert.deepEqual(await r.alerted(answer), {});
      const notice = await r.post(r.host, {kind: "announcement"});
      assert.deepEqual(await r.alerted(notice),
        {sara: announcement, omar: announcement});
      assert.deepEqual(await r.alerted(notice), {});
    } finally {
      await r.close();
    }
  });

test("nobody is alerted about what they cannot or do not want to read",
  {skip: !emulator}, async () => {
    const r = await room();
    const notify = async () => {
      const id = await r.post(r.host, {kind: "announcement"});
      return Object.keys(await r.alerted(id));
    };
    const omar = r.ref("users", r.omar);
    const member = r.ref("eventChatMemberships",
      eventChatMembershipId(r.eventId, r.omar));
    try {
      const block = r.ref("blocks", blockDocId(r.omar, r.host));
      await seedDoc(block, {blockerUserId: r.omar, blockedUserId: r.host,
        createdAt: Timestamp.now(), source: "chat"});
      assert.deepEqual(await notify(), ["sara"]);
      await block.delete();
      await omar.update({prefsMessages: false});
      assert.deepEqual(await notify(), ["sara"]);
      await omar.update({prefsMessages: true, deleted: true});
      assert.deepEqual(await notify(), ["sara"]);
      await omar.update({deleted: false});
      await r.change(r.omar, "mute", 1);
      assert.deepEqual(await notify(), ["sara"]);
      await r.change(r.omar, "unmute", 2);
      const booking = r.ref("eventBookings", `${r.eventId}_${r.omar}`);
      await booking.update({status: "cancelled"});
      assert.deepEqual(await notify(), ["sara"]);
      await booking.update({status: "signedUp"});
      await member.update({status: "removed"});
      assert.deepEqual(await notify(), ["sara"]);
      await member.update({status: "joined"});
      assert.deepEqual((await notify()).sort(), ["omar", "sara"]);

      const removed = await r.post(r.host, {status: "removed"});
      assert.deepEqual(await r.alerted(removed), {});
      const late = await r.post(r.host, {kind: "announcement"});
      r.wait(16 * 60 * 1000);
      assert.deepEqual(await r.alerted(late), {});
      await r.change(r.host, "close", 1);
      assert.deepEqual(await notify(), []);
    } finally {
      await r.close();
    }
  });

test("one unreachable phone does not stop the others", {skip: !emulator},
  async () => {
    const r = await room();
    try {
      const reached: string[] = [];
      const id = await r.post(r.host);
      await r.alerted(id, async (push) => {
        if (push.recipientUid === r.sara) throw new Error("unregistered");
        reached.push(push.recipientUid!);
      });
      assert.deepEqual(reached, [r.omar]);
    } finally {
      await r.close();
    }
  });
