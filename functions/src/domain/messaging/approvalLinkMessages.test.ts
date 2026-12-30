/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {LinkTestDb} from "../../platform/links/linkTestDb";
import {recordLinkOpen, type LinkMessageReaders} from "../../platform/links/siteLinks";
import {contractValidator} from "../../platform/testing/contractTestValidators";
import {APPROVAL_SITE_LINKS_ENABLED, LINK_NOT_MADE_MESSAGE, approvalLinkMessage, approvalMessageUrl} from "./approvalLinkMessages";
import {eventUrl, type Intent} from "./approvalNotifications/model";
import {seededRecord} from
  "../../platform/testing/storedRecord";

const now = new Date("2026-12-25T10:00:00.000Z");
const messageId = `outbox:${"a".repeat(64)}`;
const intent = (lane: "phone" | "email" = "phone") => ({lane, context: {eventId: "event-1", uid: "guest-1"}}) as unknown as Intent;
const attempt = (kind: string) => ({createdAt: now.getTime(), state: {kind, at: now.getTime() + 60_000,
    ...["accepted", "delivered", "read"].includes(kind) ? {messageId: "m"} : {}}});
const unread = async () => ({record: false, sendState: "unconfirmed" as const, sentAt: null});
const readers: LinkMessageReaders = {salesOutreach: unread, broadcast: unread, referral: unread, approval: approvalLinkMessage};

function world() {
  const db = new LinkTestDb();
  const failures: string[][] = [];
  const make = (lane?: "phone" | "email", from = db.firestore) => approvalMessageUrl(from, messageId, intent(lane), true, now,
    {limitMs: 20, failure: (message, code) => failures.push([message, code])});
  const message = (uid: string, ...kinds: string[]) => db.docs.set(`deliveryMessages/${messageId}`,
    seededRecord(`deliveryMessages/${messageId}`, {intent: {context: {uid}}, attempts: kinds.map(attempt)}));
  const open = () => recordLinkOpen(db.firestore, db.under("trackedLinks")[0].linkId as string,
    {method: "GET", purpose: null, userAgent: "Mozilla/5.0 (iPhone) AppleWebKit/605.1.15"}, readers, new Date(now.getTime() + 3_600_000));
  return {db, failures, make, message, open, history: () => db.under("trackedLinkEvents")};
}

test("approval links are on", () => {
  assert.equal(APPROVAL_SITE_LINKS_ENABLED, true);
});

test("with links off, an approval shows the event page and stores nothing", async () => {
  const {db} = world();
  assert.equal(await approvalMessageUrl(db.firestore, messageId, intent(), false, now), eventUrl("event-1"));
  assert.equal(db.docs.size, 0);
});

test("one approval message has one link, for the guest it went to", async () => {
  const {db, make} = world();
  const url = await make();
  assert.match(url, /\/go\/[A-Za-z0-9]{12}$/u);
  assert.equal(await make(), url, "a retry, or the SMS after WhatsApp fails");
  const [link, ...others] = db.under("trackedLinks");
  assert.equal(others.length, 0);
  assert.deepEqual([link.purpose, link.audience, link.subject, link.destination, link.channel],
    ["approval", "personal", {kind: "appUser", id: "guest-1"}, {kind: "event", id: "event-1"}, "message"]);
  const validate = contractValidator("TrackedLinkDocument");
  assert.equal(validate(JSON.parse(JSON.stringify(link))), true, JSON.stringify(validate.errors));
  const email = world();
  await email.make("email");
  assert.equal(email.db.under("trackedLinks")[0].channel, "email");
});

test("a link that fails or takes too long never holds the message up, and the log names no one", async () => {
  const {failures, make} = world();
  const failing = (work: () => Promise<never>) => ({runTransaction: work}) as unknown as FirebaseFirestore.Firestore;
  const refused = failing(async () => {
    throw Object.assign(new Error("guest-1 event-1"), {code: 14});
  });
  assert.equal(await make("phone", refused), eventUrl("event-1"));
  assert.equal(await make("phone", failing(() => new Promise(() => undefined))), eventUrl("event-1"));
  assert.deepEqual(failures, [[LINK_NOT_MADE_MESSAGE, "unavailable"], [LINK_NOT_MADE_MESSAGE, "deadline-exceeded"]]);
});

test("an open counts from when the message was sent, not from its delivery report", async () => {
  const {db, make, message, open, history} = world();
  await make();
  message("guest-1", "failed", "delivered");
  assert.equal(await open(), "recorded");
  const [event] = history();
  assert.deepEqual([event.purpose, event.sendState, event.secondsSinceSend], ["approval", "confirmed", 3600]);
  const validate = contractValidator("TrackedLinkEventDocument");
  assert.equal(validate(JSON.parse(JSON.stringify(event))), true, JSON.stringify(validate.errors));
  assert.equal(db.under("deliveryMessages").length, 1);
});

test("an open is unconfirmed until a provider takes the message, and isn't kept for anyone else", async () => {
  for (const kinds of [[], ["unknown"], ["failed"], ["notDispatched"]]) {
    const {make, message, open, history} = world();
    await make();
    message("guest-1", ...kinds);
    assert.equal(await open(), "recorded");
    assert.equal(history()[0].sendState, "unconfirmed", kinds.join());
  }
  const {make, message, open, history} = world();
  await make();
  assert.equal(await open(), "ignored", "no such message");
  message("guest-2", "accepted");
  assert.equal(await open(), "ignored");
  assert.equal(history().length, 0);
});
