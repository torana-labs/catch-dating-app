import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import type {OrganizerSenderConnectionDocument as Connection} from
  "../../shared/generated/organizerSenderConnectionDocument";
import {ProgressFirestore} from "./groupProgressTestFixtures";
import {WHATSAPP_CONSENT_VERSION} from "./whatsappConsent";
import {WHATSAPP_PERMISSIONS, whatsappPermissionId} from
  "./whatsappPermissionRecords";
import {WhatsappPreferenceStore} from "./whatsappPreferenceStore";
import {WHATSAPP_POLICIES} from "./whatsappTemplate";
import {readWhatsappMessagePermission} from "./messagePermissionReader";
import {permissionFromEventGrant} from "./eventContactGrants";
import {readEventContactPermission} from
  "../../shared/eventContactPermissions";

// Event-day consent lives in users/{uid}/contactPermissions/event_{eventId}
// and the send gate reads only that (issue #2494).
const start = Date.parse("2026-09-07T12:00:00Z");
const context = {mode: "live" as const, organizerId: "organizer-one",
  eventId: "event-one"};
const actor = {uid: "guest-one", phone: "+919999999999"};
const senderId = "sender-one";
const eventPath = "users/guest-one/contactPermissions/event_event-one";
const senderPath = "organizerSenderConnections/" + senderId;

async function harness() {
  const fake = new ProgressFirestore();
  const db = fake as unknown as Firestore;
  const clock = {now: start};
  const stamp = {_seconds: start / 1000, _nanoseconds: 0};
  fake.write("events/event-one", {organizerId: context.organizerId,
    status: "active", name: "Test event",
    endTime: {seconds: (start + 3_600_000) / 1000, nanoseconds: 0}});
  const row = (id: string) => fake.write(`eventAttendees/${id}`, {
    organizerId: context.organizerId, eventId: context.eventId,
    linkedUid: actor.uid, phoneE164: actor.phone, status: "registered",
    createdAt: {seconds: start / 1000, nanoseconds: 5}});
  row("attendee-one");
  fake.write(senderPath, {organizerId: context.organizerId,
    channel: "whatsapp", provider: "metaCloudApi", status: "active",
    wabaId: "700123", phoneNumberId: "800123", businessId: "900123",
    displayPhoneNumber: "+918888888888", verifiedName: "Fixture organizer",
    secretVersionResource: "projects/demo/secrets/FIXTURE_WA/versions/1",
    qualityRating: "GREEN", messagingLimitTier: null,
    templateSyncStatus: "current", webhookStatus: "subscribed",
    testStatus: "delivered", testProviderMessageId: "wamid.fixture-test",
    testRecipientHash: null, connectedByUid: "manager-1", revision: 1,
    createdAt: stamp, updatedAt: stamp, disconnectedAt: null});
  fake.write(WHATSAPP_POLICIES + "/" + senderId, {schemaVersion: 1, senderId,
    organizerId: context.organizerId, revision: 1, status: "ready",
    providerAccountId: "700123", providerPhoneNumberId: "800123",
    maxTemplateAgeSeconds: 900, activation: {approvalId: "fixture-review",
      approvedAt: start - 1000, validUntil: start + 86_400_000},
    quote: {revision: 1, currency: "INR", recipientPrefixes: ["+91"],
      maxMicrosPerMessage: 500_000, validUntil: start + 86_400_000},
    templates: [{templateDocumentId: "fixture-template",
      purpose: "joiningUpdate", templateHash: "a".repeat(64), variables: [
        {providerName: "instruction", source: "instruction",
          maxCharacters: 500},
        {providerName: "responseUrl", source: "responseUrl",
          maxCharacters: 160},
      ], quickReplies: []}]});
  const store = new WhatsappPreferenceStore(db, () => clock.now);
  const scope = {eventId: context.eventId, attendeeId: "attendee-one",
    senderId};
  const decide = async (kind: "grant" | "revoke", requestId: string) => {
    const view = (await store.get(actor, scope)).view;
    return store.set(actor, {...scope, requestId,
      expectedRevision: view.revision, decision: kind === "grant" ?
        {kind, copyVersion: WHATSAPP_CONSENT_VERSION,
          reviewHash: view.reviewHash,
          senderHash: view.sender!.bindingHash,
          stopRecordHash: view.stopRecordHash ?? null} : {kind}});
  };
  const gate = (attendeeId = "attendee-one", sender = senderId,
    now = clock.now + 1) => db.runTransaction(async (tx) =>
    readWhatsappMessagePermission(db, tx, {context, attendeeId,
      senderId: sender}, fake.read(senderPath) as unknown as Connection, now));
  return {fake, db, clock, row, decide, gate};
}

test("a grant writes the event document the gate rebuilds exactly",
  async () => {
    const h = await harness();
    assert.equal((await h.decide("grant", "grant-1")).outcome, "applied");
    const legacy = h.fake.read(WHATSAPP_PERMISSIONS + "/" +
      whatsappPermissionId(context, "attendee-one", senderId));
    const document = readEventContactPermission(h.fake.read(eventPath),
      context.eventId)!;
    assert.deepEqual(document.granted, ["whatsapp:eventService"]);
    const grant = document.grants["whatsapp:eventService"]!;
    assert.deepEqual(permissionFromEventGrant("whatsapp", actor.uid,
      document, grant), legacy);
    const receipt = h.fake.read(`contactPermissionReceipts/${grant.receiptId}`);
    assert.equal(receipt?.senderKind, "event");
    assert.equal(receipt?.decision, "optedIn");
    assert.equal(receipt?.supersedesReceiptId, null);
    const allowed = await h.gate();
    assert.equal(allowed.kind, "allowed");
  });

test("the gate refuses another row, another sender and an expired grant",
  async () => {
    const h = await harness();
    await h.decide("grant", "grant-1");
    // Another roster row linked to the same guest is not covered.
    h.row("attendee-two");
    assert.deepEqual(await h.gate("attendee-two"),
      {kind: "blocked", reason: "missingPermission"});
    // A grant for one sender never covers another.
    assert.deepEqual(await h.gate("attendee-one", "another-sender"),
      {kind: "blocked", reason: "missingPermission"});
    // Past expiresAt (event end plus one day).
    assert.deepEqual(await h.gate("attendee-one", senderId,
      start + 3_600_000 + 86_400_000),
    {kind: "blocked", reason: "missingPermission"});
  });

test("a later withdrawal wins over the earlier grant", async () => {
  const h = await harness();
  await h.decide("grant", "grant-1");
  assert.equal((await h.decide("revoke", "stop-1")).outcome, "applied");
  const document = readEventContactPermission(h.fake.read(eventPath),
    context.eventId)!;
  const grant = document.grants["whatsapp:eventService"]!;
  assert.equal(grant.status, "optedOut");
  assert.equal(grant.revision, 2);
  assert.notEqual(grant.evidence, null, "the withdrawal keeps its evidence");
  assert.deepEqual(document.granted, []);
  assert.equal(h.fake.read(`contactPermissionReceipts/${grant.receiptId}`)
    ?.supersedesReceiptId, grant.evidence!.receiptId);
  assert.deepEqual(await h.gate(), {kind: "blocked", reason: "suppressed"});
});

test("an unlinked row reads no one's permission document", async () => {
  const h = await harness();
  await h.decide("grant", "grant-1");
  h.fake.write("eventAttendees/attendee-one", {
    ...h.fake.read("eventAttendees/attendee-one"), linkedUid: null});
  const reads: string[] = [];
  h.fake.beforeRead = (path) => reads.push(path);
  assert.deepEqual(await h.gate(),
    {kind: "blocked", reason: "missingPermission"});
  assert.equal(reads.some((path) => path.startsWith("users/")), false);
});

test("a guest linked to two rows in the event cannot grant until merged",
  async () => {
    const h = await harness();
    h.row("attendee-two");
    await assert.rejects(h.decide("grant", "grant-1"), /two places/);
    assert.equal(h.fake.read(eventPath), undefined);
    // Withdrawal stays possible.
    assert.equal((await h.decide("revoke", "stop-1")).outcome, "applied");
    assert.equal(readEventContactPermission(h.fake.read(eventPath),
      context.eventId)?.grants["whatsapp:eventService"]?.status, "optedOut");
  });
