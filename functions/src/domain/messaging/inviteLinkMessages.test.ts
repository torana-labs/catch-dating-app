import {Timestamp} from "firebase-admin/firestore";
import assert from "node:assert/strict";
import test from "node:test";
import {inviteSiteLinkRequest} from "../events/inviteLinkStore";
import {LinkTestDb} from "../../platform/links/linkTestDb";
import {issueLink, recordLinkOpen, type LinkMessageReaders} from "../../platform/links/siteLinks";
import {organizerCampaignRecipientId} from "./organizerCampaignModel";
import {broadcastLinkMessage, referralLinkMessage} from "./inviteLinkMessages";
import {seededRecord} from
  "../../platform/testing/storedRecord";

const unread = async () => ({record: false, sendState: "unconfirmed" as const, sentAt: null});
const readers: LinkMessageReaders = {broadcast: broadcastLinkMessage, referral: referralLinkMessage,
  salesOutreach: unread, approval: unread};
const phone = {method: "GET", purpose: null, userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15"};
const preview = {...phone, userAgent: "facebookexternalhit/1.1"};
const at = (iso: string) => Timestamp.fromDate(new Date(iso));

async function world(purpose: "broadcast" | "referral", secret: Record<string, unknown>) {
  const db = new LinkTestDb();
  db.docs.set("eventInviteLinks/invite-1", seededRecord("eventInviteLinks/invite-1", {disabledAt: null, openCount: 0, likelyHumanOpenCount: 0}));
  db.docs.set("eventInviteLinkSecrets/invite-1", seededRecord("eventInviteLinkSecrets/invite-1", {openCount: 0, likelyHumanOpenCount: 0, ...secret}));
  const recipientPath = `organizerCampaignRecipients/${organizerCampaignRecipientId("campaign-1", "contact-1")}`;
  db.docs.set(recipientPath, seededRecord(recipientPath,
    {sentAt: at("2026-12-24T10:00:00.000Z")}));
  const {linkId} = await db.firestore.runTransaction((tx) => issueLink(tx, db.firestore, inviteSiteLinkRequest({
    inviteLinkId: "invite-1", purpose, eventId: "event-1", event: {}, destinationKind: "catchEvent",
    recipient: purpose === "broadcast" ? {kind: "organizerContact", id: "contact-1"} : {kind: "appUser", id: "guest-1"},
  }), new Date("2026-12-24T09:00:00.000Z")));
  const open = (request = phone) => recordLinkOpen(db.firestore, linkId, request, readers, new Date("2026-12-24T11:00:00.000Z"));
  const opens = (collection: string) => db.docs.get(`${collection}/invite-1`)!.openCount;
  return {db, open, opens, recipientPath, history: () => db.under("trackedLinkEvents")};
}

test("a broadcast open joins that person's history and its total stays server-only", async () => {
  const {open, opens, history} = await world("broadcast", {intendedRecipientContactId: "contact-1", campaignId: "campaign-1"});
  assert.equal(await open(), "recorded");
  assert.equal(await open(preview), "recorded");
  assert.deepEqual(history().map(({kind, sendState, secondsSinceSend}) => [kind, sendState, secondsSinceSend]),
    [["person_likely", "confirmed", 3600], ["automated", "confirmed", 3600]]);
  assert.equal(opens("eventInviteLinkSecrets"), 1, "a preview isn't counted");
  assert.equal(opens("eventInviteLinks"), 0, "managers never see one person's opens");
});

test("an automation invitation has no recipient row and still counts", async () => {
  const {open, history} = await world("broadcast", {intendedRecipientContactId: "contact-1", campaignId: null});
  assert.equal(await open(), "recorded");
  assert.deepEqual([history()[0].sendState, history()[0].secondsSinceSend], ["confirmed", null]);
});

test("nothing is kept once the invitation is off, gone or someone else's", async () => {
  const mine = {intendedRecipientContactId: "contact-1", campaignId: "campaign-1"};
  const changes: Array<(db: LinkTestDb, recipientPath: string) => void> = [
    (db) => db.docs.set("eventInviteLinks/invite-1", seededRecord("eventInviteLinks/invite-1", {disabledAt: at("2026-12-24T10:30:00.000Z")})),
    (db) => db.docs.delete("eventInviteLinks/invite-1"),
    (db) => db.docs.delete("eventInviteLinkSecrets/invite-1"),
    (db) => db.docs.set("eventInviteLinkSecrets/invite-1", seededRecord("eventInviteLinkSecrets/invite-1", {...mine, intendedRecipientContactId: "contact-2"})),
    (db, recipientPath) => db.docs.delete(recipientPath),
  ];
  for (const [index, change] of changes.entries()) {
    const {db, open, history, recipientPath} = await world("broadcast", mine);
    change(db, recipientPath);
    assert.equal(await open(), "ignored", `case ${index}`);
    assert.equal(history().length, 0);
  }
});

test("a referral open adds to the total organizers already see, and to nothing else", async () => {
  const {db, open, opens, history} = await world("referral", {ownerUid: "guest-1"});
  assert.equal(await open(), "counted");
  assert.equal(await open(preview), "counted");
  assert.deepEqual([opens("eventInviteLinks"), opens("eventInviteLinkSecrets"), history().length], [1, 0, 0]);
  // The owner deleted their account.
  db.docs.set("eventInviteLinkSecrets/invite-1", seededRecord("eventInviteLinkSecrets/invite-1", {ownerUid: null}));
  assert.equal(await open(), "ignored");
  assert.equal(opens("eventInviteLinks"), 1);
});
