import assert from "node:assert/strict";
import test from "node:test";
import {AudienceTestStore} from "../../audience/organizerAudienceTestStore";
import {eventPaymentTermsFromPreferences} from
  "../../formats/eventSetupPreferences/resolve";
import type {ResolvedEventPreferences} from
  "../../formats/eventSetupPreferences/types";
import {formConversionReceiptId} from
  "../organizerFormAdmissionIdentity";
import {organizerContactOriginId} from
  "../../../platform/contact/organizerContactOrigins";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";
import {hashEndpoint} from "../../../platform/delivery/endpointHash";
import {whatsappStopId} from "../../../platform/contact/organizerWhatsappStops";
import {FirestoreEventOfferRepository, offerBatchReceiptRef,
  offerBatchReceiptResult} from "./eventOfferFirestoreRepository";
import {eventOfferId} from "./eventOfferDomain";
import {buildCommandReceipt} from "../../../platform/records/commandReceipts";
import {commitEventOffers, mutateEventOffer, prepareEventOfferHandoff,
  previewEventOffers} from "./eventOfferService";
import {attestedPaymentId} from
  "../../payments/attestedPayments/attestedPayment";
import {seededRecord} from "../../../platform/testing/storedRecord";

const now = 1_800_000_000_000;
const organizerId = "organizer-one";
const eventId = "saturday";
const responseId = "registration-response";
const contactId = "crm-contact";
const actor = {uid: "manager-one"};
const row = {organizerId, eventId, contactId,
  applicationId: responseId, sourceKind: "formResponse" as const,
  expiresAtMillis: now + 600_000, organizerPaymentLink: null};
const input = {organizerId, eventId, mode: "offer" as const, rows: [row]};
const time = (millis: number) => ({toMillis: () => millis});
const cleared = {value: null, source: "cleared" as const};
const preferences: ResolvedEventPreferences = {
  defaultsRevision: 1, defaultsHash: "a".repeat(64),
  usualDurationMinutes: cleared, preferredVenueId: cleared,
  offerValidityMinutes: {value: 30, source: "event"},
  admissionPreset: cleared, collectionPreference: cleared,
  currency: {value: "INR", source: "event"},
  offerMessageTemplate: cleared, paymentInstructions: cleared,
  reusablePaymentPage: cleared,
  expectedAmountMinor: {value: 0, source: "event"},
};

function fixture(conversionStatus: "completed" | "pending" = "completed",
  resultId = contactId): AudienceTestStore {
  const originId = organizerContactOriginId({organizerId,
    sourceKind: "hostForm", sourceEntityKind: "hostFormResponse",
    sourceEntityId: responseId});
  const receiptId = formConversionReceiptId(responseId, "crmContact");
  return new AudienceTestStore({
    [`organizers/${organizerId}`]: {ownerUserId: actor.uid,
      hostUserId: null, hostUserIds: [], hostProfiles: []},
    [`organizerFormResponses/${responseId}`]: {organizerId,
      formId: "registration-form", versionId: "version-one",
      status: "submitted"},
    "organizerFormVersions/version-one": {organizerId,
      formId: "registration-form", version: 1,
      definition: {purpose: "registration", defaultTargetKind: "event",
        defaultTargetId: eventId}},
    [`organizerFormConversionReceipts/${receiptId}`]: {
      organizerId, formId: "registration-form", responseId,
      kind: "crmContact", status: conversionStatus, resultId},
    [`organizerContactOrigins/${originId}`]: {organizerId,
      sourceEntityId: responseId, sourceEntityKind: "hostFormResponse",
      currentContactId: contactId, originContactId: contactId},
    [`organizerContacts/${contactId}`]: {organizerId, revision: 1,
      deletedAt: null, hiddenAt: null, mergedIntoContactId: null},
    [`eventSetupPreferences/${eventId}`]: {organizerId, eventId,
      revision: 1, paymentTerms: eventPaymentTermsFromPreferences(
        preferences, 1), preferences},
    [`events/${eventId}`]: {organizerId, status: "active",
      publicationState: "published", setupRevision: 1,
      startTime: time(now + 3_600_000)},
  });
}

test("actual adapter maps reviewed registration and buffers all writes",
  async () => {
    const store = fixture();
    const repository = new FirestoreEventOfferRepository(
      store.asFirestore(), () => now);
    const preview = await previewEventOffers({repository, actor, input});
    assert.equal(preview.rows.length, 1);
    const receipt = await commitEventOffers({repository, actor,
      input: {...input, requestId: "registration-batch-one",
        planDigest: preview.planDigest}});
    assert.equal(receipt.results.length, 1);
    const stored = store.docs[
      `organizerEventOffers/${receipt.results[0].offerId}`];
    assert.equal(stored.status, "offered");
    assert.equal(Object.keys(store.docs).filter((path) =>
      path.startsWith("commandReceipts/mutateEventOffer_")).length, 2);
    const batchReceipt = store.docs[offerBatchReceiptRef(store.asFirestore(),
      organizerId, "registration-batch-one").path];
    assert.deepEqual(Object.keys(batchReceipt.result as object), ["results"]);
    assert.equal(Object.keys(store.docs).filter((path) =>
      path.startsWith("organizerEventOfferAudits/")).length, 2);
    const replay = await commitEventOffers({repository, actor,
      input: {...input, requestId: "registration-batch-one",
        planDigest: preview.planDigest}});
    assert.deepEqual(replay, receipt);
  });

test("a full 25-row batch result fits the command receipt bound", () => {
  // Offer ids are fixed-length digests; revisions at the safe-integer limit
  // are the largest a stored row can hold.
  const results = Array.from({length: 25}, (_, index) => ({
    offerId: eventOfferId({organizerId: "o".repeat(180),
      eventId: "e".repeat(180), contactId: `contact-${index}`}),
    revision: Number.MAX_SAFE_INTEGER,
    generation: Number.MAX_SAFE_INTEGER}));
  const result = offerBatchReceiptResult(results);
  assert.ok(Buffer.byteLength(JSON.stringify(result)) < 4096);
  assert.doesNotThrow(() => buildCommandReceipt({
    command: "commitEventOffers", retention: "request",
    requestHash: "a".repeat(64), result, nowMillis: now}));
});

test("a setup change invalidates an already reviewed offer plan",
  async () => {
    const store = fixture();
    const repository = new FirestoreEventOfferRepository(
      store.asFirestore(), () => now);
    const first = await previewEventOffers({repository, actor, input});
    store.docs[`events/${eventId}`] = seededRecord(`events/${eventId}`, {...store.docs[`events/${eventId}`],
      setupRevision: 2});
    await assert.rejects(() => commitEventOffers({repository, actor,
      input: {...input, requestId: "stale-setup-offer",
        planDigest: first.planDigest}}));
    assert.equal(Object.keys(store.docs).filter((path) =>
      path.startsWith("organizerEventOffers/")).length, 0);
    const refreshed = await previewEventOffers({repository, actor, input});
    assert.notEqual(refreshed.planDigest, first.planDigest);
    const saved = await commitEventOffers({repository, actor,
      input: {...input, requestId: "fresh-setup-offer",
        planDigest: refreshed.planDigest}});
    assert.equal(saved.results.length, 1);
  });

test("actual adapter requires completed matching CRM conversion receipt",
  async () => {
    for (const store of [fixture("pending"),
      fixture("completed", "another-contact")]) {
      const repository = new FirestoreEventOfferRepository(
        store.asFirestore(), () => now);
      await assert.rejects(() => previewEventOffers({repository,
        actor, input}));
      assert.equal(Object.keys(store.docs).filter((path) =>
        path.startsWith("organizerEventOffers/")).length, 0);
    }
    const missing = fixture();
    delete missing.docs[`organizerFormConversionReceipts/${
      formConversionReceiptId(responseId, "crmContact")}`];
    await assert.rejects(() => previewEventOffers({repository:
      new FirestoreEventOfferRepository(missing.asFirestore(), () => now),
    actor, input}));
  });

test("private payment projection rejects malformed or foreign snapshots",
  async () => {
    const missing = fixture();
    const path = `eventSetupPreferences/${eventId}`;
    missing.docs[path] = {...missing.docs[path], preferences: {}};
    await assert.rejects(() => previewEventOffers({repository:
      new FirestoreEventOfferRepository(missing.asFirestore(), () => now),
    actor, input}));
    const foreign = fixture();
    foreign.docs[`events/${eventId}`] = seededRecord(`events/${eventId}`, {...foreign.docs[`events/${eventId}`],
      organizerId: "another-organizer"});
    await assert.rejects(() => previewEventOffers({repository:
      new FirestoreEventOfferRepository(foreign.asFirestore(), () => now),
    actor, input}));
    const setupOnly = fixture();
    setupOnly.docs[`events/${eventId}`] = seededRecord(`events/${eventId}`, {
      ...setupOnly.docs[`events/${eventId}`], setupRevision: 3});
    const preview = await previewEventOffers({repository:
      new FirestoreEventOfferRepository(setupOnly.asFirestore(), () => now),
    actor, input});
    assert.equal(preview.rows.length, 1);
  });

test("app-free manual handoff respects opt-out, admin suppression and STOP",
  async () => {
    const store = fixture();
    store.docs[`organizerContacts/${contactId}`] = seededRecord(`organizerContacts/${contactId}`, {
      ...store.docs[`organizerContacts/${contactId}`],
      identityState: "unlinked", displayName: "Asha",
      linkedUid: null, phoneE164: "+919876543210",
      whatsappStatus: "unknown"});
    store.docs[`events/${eventId}`] = seededRecord(`events/${eventId}`, {
      ...store.docs[`events/${eventId}`], name: "Saturday Social",
      eventTimezone: "Asia/Kolkata"});
    const repository = new FirestoreEventOfferRepository(
      store.asFirestore(), () => now);
    const preview = await previewEventOffers({repository, actor, input});
    const receipt = await commitEventOffers({repository, actor,
      input: {...input, requestId: "consent-handoff-batch",
        planDigest: preview.planDigest}});
    const request = {repository, actor, organizerId, eventId, contactId,
      expectedOfferRevision: receipt.results[0].revision,
      expectedGeneration: receipt.results[0].generation};
    const prepared = await prepareEventOfferHandoff(request);
    assert.equal(prepared.kind, "prepared");
    assert.equal("sent" in prepared, false);
    store.docs[`organizerContacts/${contactId}`].whatsappStatus = "optedOut";
    const optedOut = await prepareEventOfferHandoff(request);
    assert.equal(optedOut.kind, "blocked");
    if (optedOut.kind === "blocked") {
      assert.ok(optedOut.blockers.includes("contactOptedOut"));
    }
    store.docs[`organizerContacts/${contactId}`].whatsappStatus = "unknown";
    const channelId = organizerContactChannelStateId(organizerId,
      contactId);
    store.docs[`organizerContactChannelStates/${channelId}`] = seededRecord(`organizerContactChannelStates/${channelId}`, {
      organizerId, contactId, adminSuppressed: true,
      suppressionStatus: "adminSuppressed"});
    const suppressed = await prepareEventOfferHandoff(request);
    assert.equal(suppressed.kind, "blocked");
    if (suppressed.kind === "blocked") {
      assert.ok(suppressed.blockers.includes("permissionUnavailable"));
    }
    delete store.docs[`organizerContactChannelStates/${channelId}`];
    const stopId = whatsappStopId(organizerId,
      hashEndpoint("+919876543210"));
    store.docs[`organizerWhatsappEndpointStops/${stopId}`] =
      seededRecord(`organizerWhatsappEndpointStops/${stopId}`, {organizerId, endpointHash: hashEndpoint("+919876543210")});
    const stopped = await prepareEventOfferHandoff(request);
    assert.equal(stopped.kind, "blocked");
    if (stopped.kind === "blocked") {
      assert.ok(stopped.blockers.includes("permissionUnavailable"));
    }
  });


test("actual adapter writes the attested record beside the offer's review",
  async () => {
    const store = fixture();
    const paid: ResolvedEventPreferences = {...preferences,
      collectionPreference: {value: "manualInstructions", source: "event"},
      paymentInstructions: {value: "Pay the club by UPI", source: "event"},
      expectedAmountMinor: {value: 1200, source: "event"}};
    store.docs[`eventSetupPreferences/${eventId}`] = seededRecord(`eventSetupPreferences/${eventId}`, {organizerId, eventId,
      revision: 1, paymentTerms: eventPaymentTermsFromPreferences(paid, 1),
      preferences: paid});
    store.docs[`organizers/${organizerId}`] = seededRecord(`organizers/${organizerId}`, {
      ...store.docs[`organizers/${organizerId}`],
      locationMarketId: "in-mh-mumbai"});
    store.docs[`organizerEventSetupDefaults/${organizerId}`] = seededRecord(`organizerEventSetupDefaults/${organizerId}`, {organizerId,
      revision: 1, eventSetup: {collectionMethods: {
        paymentLink: {enabled: false, url: null},
        localTransfer: {enabled: true, rail: "upi",
          payee: "riverside@upi"},
        cash: {enabled: false}}}});
    const repository = new FirestoreEventOfferRepository(
      store.asFirestore(), () => now);
    const preview = await previewEventOffers({repository, actor, input});
    const receipt = await commitEventOffers({repository, actor,
      input: {...input, requestId: "attested-adapter-batch",
        planDigest: preview.planDigest}});
    const [{offerId, revision, generation}] = receipt.results;
    const evidence = await mutateEventOffer({repository, actor, row,
      action: {kind: "recordEvidence", requestId: "attested-adapter-evidence",
        expectedRevision: revision, expectedGeneration: generation,
        evidenceReference: "412345678901"}});
    const path = `guestPayments/${attestedPaymentId(offerId, generation)}`;
    assert.equal(store.docs[path].status, "pending");
    assert.equal(store.docs[path].rail, "upi");
    assert.equal(store.docs[path].responseId, responseId);
    const review = () => (store.docs[`organizerEventOffers/${offerId}`] as
      {manualPayment: {status: string}}).manualPayment.status;
    assert.equal(review(), "evidenceSubmitted");
    // Evidence recorded before the record existed is decided all the same.
    delete store.docs[path];
    await mutateEventOffer({repository, actor, row, action: {
      kind: "reconcileEvidence", requestId: "attested-adapter-review",
      expectedRevision: evidence.offer.revision,
      expectedGeneration: generation, decision: "hostAttestedReceived",
      reviewNote: "Statement checked", bankReceiptChecked: true}});
    assert.equal(store.docs[path].status, "received");
    assert.equal(store.docs[path].statementChecked, true);
    assert.equal(review(), "hostAttestedReceived");
  });
