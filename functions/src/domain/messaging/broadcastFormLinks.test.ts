/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {CallableRequest} from "firebase-functions/v2/https";
import {BRAND} from "../../platform/generated/brand";
import {recordLinkOpen, untrackFormLinks, type LinkMessageReaders} from "../../platform/links/siteLinks";
import {contactPermissionDocument, contactPermissionPath, optedInGrant} from "../../platform/testing/contactPermissionFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {readProgramAudience, readProgramGuestPhone} from "../programmes/campaignAudience";
import {seedWorkspaceFieldAssertions} from "../programmes/workspaces/workspaceFieldFixture";
import {formBroadcastLinkMessage} from "./broadcastFormLinks";
import {dispatchCampaign} from "./organizerCampaignDispatcher";
import {approveOrganizerCampaignHandler, previewOrganizerCampaignHandler, upsertOrganizerCampaignHandler, validateAutomationCampaignRecipe} from "./organizerCampaigns";

// A broadcast that links to a form, from approval to the message each contact gets.

const NOW = admin.firestore.Timestamp.fromMillis(1_800_000_000_000);
const sender = {kind: "organizer" as const, organizerId: "org-1"};
const people = ["1", "2", "3"].map((n) => ({contactId: `contact-${n}`, uid: `guest-${n}`, phone: `+91980000000${n}`}));

function world(identityPolicy = "phoneVerified") {
  return new FakeFirestore(seedWorkspaceFieldAssertions({
    "organizers/org-1": {ownerUserId: "owner-1", hostUserIds: [], hostProfiles: []},
    "organizerAudienceSummaries/org-1": {organizerId: "org-1", sourceCoverage: "exact"},
    "organizerForms/form-1": {organizerId: "org-1", status: "published", publicFormId: "public-1", activeVersionId: "form-1_v1"},
    "organizerFormVersions/form-1_v1": {organizerId: "org-1", formId: "form-1", definition: {identityPolicy}},
    "organizerSenderConnections/conn-1": {organizerId: "org-1", provider: "metaCloudApi", status: "active",
      secretVersionResource: "projects/p/secrets/s/versions/1", phoneNumberId: "110000000000001", wabaId: "110000000000002", revision: 1},
    "organizerMessageTemplates/tpl-1": {organizerId: "org-1", connectionId: "conn-1", status: "APPROVED",
      variableNames: ["form_url", "form_token"], parameterBindings: []},
    "organizerCampaigns/campaign-1": {organizerId: "org-1", name: "Tell us", status: "draft", revision: 1, eventId: null, formId: "form-1",
      messageClass: "organizerUpdate", recipientSource: null, savedAudienceId: null, segmentIds: ["regular"], connectionId: "conn-1",
      templateId: "tpl-1", templateVariables: {}, inviteDestinationKind: null, scheduledAt: null, leaseExpiresAt: null,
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

const store = (db: FakeFirestore) => db as unknown as FirebaseFirestore.Firestore;
const deps = (db: FakeFirestore) => ({readProgramAudience, firestore: () => store(db), checkRateLimit: async () => undefined, now: () => NOW});
const asOwner = (data: Record<string, unknown>) => ({auth: {uid: "owner-1"}, data, rawRequest: {}}) as unknown as CallableRequest<unknown>;
const action = asOwner({organizerId: "org-1", campaignId: "campaign-1", expectedRevision: null});
const patch = (db: FakeFirestore, path: string, change: Record<string, unknown>) => db.docs.set(path, {...db.docs.get(path)!, ...change});
const docs = (db: FakeFirestore, collection: string) =>
  [...db.docs.entries()].filter(([path]) => path.split("/").length === 2 && path.startsWith(`${collection}/`)).map(([, doc]) => doc);

async function approve(db: FakeFirestore) {
  await previewOrganizerCampaignHandler(action, deps(db));
  return approveOrganizerCampaignHandler(action, deps(db));
}

async function sent(db: FakeFirestore) {
  const messages: string[] = [];
  await dispatchCampaign({db: store(db), organizerId: "org-1", campaignId: "campaign-1", expectedRevision: null, deps: {
    ...deps(db), tokenStore: {accessBound: async () => "test-token"} as never, readProgramGuestPhone,
    provider: () => ({sendTemplate: async (input: unknown) => {
      messages.push(JSON.stringify(input));
      return {providerMessageId: `wamid-${messages.length}`};
    }}) as never,
  }});
  return messages;
}

test("a form that knows who answers gives each person their own link", async () => {
  const db = world();
  await approve(db);
  const links = docs(db, "trackedLinks");
  assert.deepEqual(links.map((link) => (link.subject as {id: string}).id).sort(), people.map(({contactId}) => contactId));
  assert.ok(links.every((link) => link.audience === "personal" && link.purpose === "formBroadcast"));
  assert.deepEqual(links[0].destination, {kind: "form", id: "public-1"});
  assert.equal(docs(db, "eventInviteLinks").length, 0);
  const messages = await sent(db);
  assert.equal(messages.length, 3);
  for (const {token} of links) {
    // Once in the address and once for a button built on /go/{{1}}.
    const mine = messages.filter((text) => text.includes(`${BRAND.web.origin}/go/${token}`));
    assert.equal(mine.length, 1);
    assert.equal(mine[0].split(String(token)).length, 3);
  }
});

test("an anonymous form sends everyone the same link and names no one", async () => {
  const db = world("anonymous");
  await approve(db);
  const [link, ...others] = docs(db, "trackedLinks");
  assert.equal(others.length, 0);
  assert.equal(link.audience, "anonymous");
  assert.doesNotMatch(JSON.stringify(link), /contact-|guest-|ocrec_/u);
  assert.equal((await sent(db)).filter((text) => text.includes(`/go/${link.token}`)).length, 3);
});

test("an open joins that person's history only while the message still names them", async () => {
  const db = world();
  await approve(db);
  await sent(db);
  const link = docs(db, "trackedLinks")[0];
  const readers = {formBroadcast: formBroadcastLinkMessage} as unknown as LinkMessageReaders;
  const open = () => recordLinkOpen(store(db), link.linkId as string,
    {method: "GET", purpose: null, userAgent: "Mozilla/5.0 (iPhone) AppleWebKit/605.1.15"}, readers, new Date(NOW.toMillis() + 60_000));
  assert.equal(await open(), "recorded");
  patch(db, `organizerCampaignRecipients/${link.messageKey}`, {contactId: "contact-9"});
  assert.equal(await open(), "ignored");
  db.docs.delete(`organizerCampaignRecipients/${link.messageKey}`);
  assert.equal(await open(), "ignored");
});

test("a form that isn't taking answers can't be approved, and stops a broadcast already approved", async () => {
  for (const change of [{status: "paused"}, {organizerId: "org-2"}, {activeVersionId: null}]) {
    const db = world();
    patch(db, "organizerForms/form-1", change);
    const preview = await previewOrganizerCampaignHandler(action, deps(db));
    assert.deepEqual([preview.canApprove, preview.blockers], [false, ["formUnavailable"]], JSON.stringify(change));
    await assert.rejects(approveOrganizerCampaignHandler(action, deps(db)), /can’t be approved yet/u);
    assert.equal(docs(db, "trackedLinks").length, 0);
  }
  const db = world();
  await approve(db);
  patch(db, "organizerForms/form-1", {status: "paused"});
  assert.deepEqual(await sent(db), []);
  assert.ok(docs(db, "organizerCampaignRecipients").every((row) => row.status === "suppressed"));
});

test("a form made anonymous between approval and sending still sends, and nothing names who got it", async () => {
  const db = world();
  await approve(db);
  await untrackFormLinks(store(db), "public-1", NOW.toDate());
  assert.ok(docs(db, "trackedLinks").every((link) => link.audience === "untracked" && !("subject" in link)));
  assert.equal((await sent(db)).length, 3);
});

test("a message links to an event or a form, and an automation can't use a form yet", async () => {
  const db = world();
  const draft = {organizerId: "org-1", requestId: "request-1", name: "Tell us", messageClass: "organizerUpdate", savedAudienceId: "audience-1",
    connectionId: "conn-1", templateId: "tpl-1", templateVariables: {}, formId: "form-1"};
  await assert.rejects(upsertOrganizerCampaignHandler(asOwner({...draft, eventId: "event-1"}), deps(db)), /an event or a form, not both/u);
  await assert.rejects(upsertOrganizerCampaignHandler(asOwner({...draft, savedAudienceId: null,
    recipientSource: {kind: "programSelection", programId: "program-1"}}), deps(db)), /can’t link to a form yet/u);
  patch(db, "organizerCampaigns/campaign-1", {savedAudienceId: "audience-1"});
  await assert.rejects(validateAutomationCampaignRecipe(store(db), "org-1", "campaign-1", 1, NOW), /automation can’t send/u);
});
