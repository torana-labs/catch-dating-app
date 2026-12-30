/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {readProgramAudience, readProgramGuestPhone} from "../programmes/campaignAudience";
import {BRAND} from "../../platform/generated/brand";
import {contactPermissionDocument, contactPermissionPath, optedInGrant} from "../../platform/testing/contactPermissionFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {seedWorkspaceFieldAssertions} from "../programmes/workspaces/workspaceFieldFixture";
import {dispatchCampaign} from "./organizerCampaignDispatcher";
import {approveOrganizerCampaignHandler, previewOrganizerCampaignHandler} from "./organizerCampaigns";

// A broadcast about an event, from approval to the message each contact gets.

const NOW = admin.firestore.Timestamp.fromMillis(1_800_000_000_000);
const sender = {kind: "organizer" as const, organizerId: "org-1"};
const people = ["1", "2", "3"].map((n) => ({contactId: `contact-${n}`, uid: `guest-${n}`, phone: `+91980000000${n}`}));

function world() {
  const later = (hours: number) => admin.firestore.Timestamp.fromMillis(NOW.toMillis() + hours * 3_600_000);
  return new FakeFirestore(seedWorkspaceFieldAssertions({
    "organizers/org-1": {ownerUserId: "owner-1", hostUserIds: [], hostProfiles: []},
    "organizerAudienceSummaries/org-1": {organizerId: "org-1", sourceCoverage: "exact"},
    "events/event-1": {organizerId: "org-1", status: "active", publicationState: "published", publicRegistrationEnabled: true, startTime: later(24), endTime: later(26)},
    "organizerSenderConnections/conn-1": {organizerId: "org-1", provider: "metaCloudApi", status: "active",
      secretVersionResource: "projects/p/secrets/s/versions/1", phoneNumberId: "110000000000001", wabaId: "110000000000002", revision: 1},
    "organizerMessageTemplates/tpl-1": {organizerId: "org-1", connectionId: "conn-1", status: "APPROVED",
      variableNames: ["invite_url", "invite_token"], parameterBindings: []},
    "organizerCampaigns/campaign-1": {organizerId: "org-1", name: "Sunday run", status: "draft", revision: 1, eventId: "event-1",
      messageClass: "organizerUpdate", recipientSource: null, savedAudienceId: null, segmentIds: ["regular"], connectionId: "conn-1",
      templateId: "tpl-1", templateVariables: {}, inviteDestinationKind: "catchEvent", scheduledAt: null, leaseExpiresAt: null,
      dispatchedAt: null, createdAt: NOW, updatedAt: NOW},
    ...Object.fromEntries(people.flatMap(({contactId, uid, phone}) => [
      [`organizerContacts/${contactId}`, {organizerId: "org-1", displayName: contactId, linkedUid: uid, phoneE164: phone,
        identityState: "verified", identityConfidence: "verified", mergedIntoContactId: null, deletedAt: null, hiddenAt: null}],
      [`organizerContactTraits/${contactId}`, {organizerId: "org-1", contactId, segmentIds: ["regular"]}],
      [contactPermissionPath(uid, sender), contactPermissionDocument(sender,
        {"whatsapp:marketing": optedInGrant(phone, {receiptId: `rcpt-${uid}`, updatedAt: NOW})}, NOW)],
    ])),
  }));
}

async function approve(db: FakeFirestore, siteLinks?: boolean) {
  const deps = {readProgramAudience, firestore: () => db as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined, now: () => NOW, siteLinks};
  const request = {auth: {uid: "owner-1"}, data: {organizerId: "org-1", campaignId: "campaign-1", expectedRevision: null},
    rawRequest: {}} as unknown as CallableRequest<unknown>;
  await previewOrganizerCampaignHandler(request, deps);
  await approveOrganizerCampaignHandler(request, deps);
}

/** What the provider is asked to send, one entry per contact. */
async function sent(db: FakeFirestore) {
  const messages: string[] = [];
  await dispatchCampaign({db: db as unknown as FirebaseFirestore.Firestore, organizerId: "org-1", campaignId: "campaign-1",
    expectedRevision: null, deps: {
      firestore: () => db as unknown as FirebaseFirestore.Firestore, checkRateLimit: async () => undefined,
      tokenStore: {accessBound: async () => "test-token"} as never, readProgramGuestPhone, now: () => NOW,
      provider: () => ({sendTemplate: async (input: unknown) => {
        messages.push(JSON.stringify(input));
        return {providerMessageId: `wamid-${messages.length}`};
      }}) as never,
    }});
  return messages;
}

const docs = (db: FakeFirestore, collection: string) =>
  [...db.docs.entries()].filter(([path]) => path.split("/").length === 2 && path.startsWith(`${collection}/`));

test("each contact gets their own invitation, and the rows managers read name none of them", async () => {
  const db = world();
  await approve(db);
  assert.equal(docs(db, "trackedLinks").length, 0, "site links are off");
  const secrets = docs(db, "eventInviteLinkSecrets").map(([, doc]) => doc);
  assert.deepEqual(secrets.map((doc) => doc.intendedRecipientContactId).sort(), people.map(({contactId}) => contactId));
  assert.ok(secrets.every((doc) => doc.campaignId === "campaign-1"));
  assert.doesNotMatch(JSON.stringify(docs(db, "eventInviteLinks")), /contact-|guest-/u);
  const messages = await sent(db);
  assert.equal(messages.length, 3);
  for (const {token} of secrets) {
    assert.equal(messages.filter((text) => text.includes(`${BRAND.web.origin}/invite/${token}`)).length, 1);
  }
});

test("with site links on, the message approved is the message sent", async () => {
  const db = world();
  await approve(db, true);
  const links = docs(db, "trackedLinks").map(([, doc]) => doc);
  assert.equal(links.length, 3);
  assert.deepEqual(links.map((link) => (link.subject as {id: string}).id).sort(), people.map(({contactId}) => contactId));
  assert.ok(links.every((link) => link.audience === "personal" && link.purpose === "broadcast"));
  const messages = await sent(db);
  assert.equal(messages.length, 3);
  for (const {token} of links) {
    const [message, ...others] = messages.filter((text) => text.includes(`${BRAND.web.origin}/go/${token}`));
    assert.ok(message && others.length === 0);
    // A template built on /invite/{{1}} gets the same short token.
    assert.equal(message.split(String(token)).length, 3);
    assert.doesNotMatch(message, /v2_/u);
  }
});
