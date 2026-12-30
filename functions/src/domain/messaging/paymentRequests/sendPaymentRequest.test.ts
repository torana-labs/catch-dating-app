import {seededRecord} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import test from "node:test";
import {eventPaymentTermsFromPreferences} from
  "../../formats/eventSetupPreferences/resolve";
import type {ResolvedEventPreferences} from
  "../../formats/eventSetupPreferences/types";
import {FirestoreEventOfferRepository} from
  "../../forms/organizerEventOffers/eventOfferFirestoreRepository";
import {commitEventOffers, mutateEventOffer, previewEventOffers} from
  "../../forms/organizerEventOffers/eventOfferService";
import {AudienceTestStore} from
  "../../audience/organizerAudienceTestStore";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";
import {organizerContactOriginId} from
  "../../../platform/contact/organizerContactOrigins";
import {contactPermissionRef} from "../../../platform/contact/contactPermissions";
import {formConversionReceiptId} from
  "../../forms/organizerFormAdmissionIdentity";
import {runCallable} from "../../../platform/callables/callable";
import {request} from "../../../platform/testing/programFixtures";
import type {BridgeConfig} from "../transactional/config";
import {messages, parseMessage} from "../transactional/model";
import {sendEventOfferPaymentRequestSpec} from "./sendPaymentRequest";

const now = 1_800_000_000_000;
const ids = {organizerId: "organizer-one", eventId: "saturday",
  contactId: "crm-contact"};
const responseId = "registration-response";
const manager = "manager-one";
const contactPath = `organizerContacts/${ids.contactId}`;
const row = {...ids, applicationId: responseId,
  sourceKind: "formResponse" as const, expiresAtMillis: now + 600_000,
  organizerPaymentLink: null};
const time = (millis: number) => ({toMillis: () => millis});
const cleared = {value: null, source: "cleared" as const};
const byLink: Partial<ResolvedEventPreferences> = {
  collectionPreference: {value: "reusablePage", source: "event"},
  reusablePaymentPage: {source: "event",
    value: {url: "https://pay.example.com/lantern-walks",
      reusableForEvents: true}}};
const byInstructions: Partial<ResolvedEventPreferences> = {
  collectionPreference: {value: "manualInstructions", source: "event"},
  paymentInstructions: {value: "Transfer to Lantern Walks",
    source: "event"}};

const config = (email: boolean, whatsapp: boolean): BridgeConfig => ({
  lanes: {guestPaymentReceipt: {email: false, whatsapp: false},
    hostMembershipRenewalReminder: {email: false, whatsapp: false},
    paymentRequest: {email, whatsapp},
    eventRunUpdate: {email: false, whatsapp: false}},
  catchWhatsapp: {wabaId: "100", phoneNumberId: "200"}});

/** An offered spot made the way a host makes one, and the command. */
async function offered(patch: Partial<ResolvedEventPreferences> = byLink,
  amount = 50_000) {
  const preferences: ResolvedEventPreferences = {
    defaultsRevision: 1, defaultsHash: "a".repeat(64),
    usualDurationMinutes: cleared, preferredVenueId: cleared,
    offerValidityMinutes: {value: 30, source: "event"},
    admissionPreset: cleared, collectionPreference: cleared,
    currency: {value: "INR", source: "event"},
    offerMessageTemplate: cleared, paymentInstructions: cleared,
    reusablePaymentPage: cleared,
    expectedAmountMinor: {value: amount, source: "event"}, ...patch};
  const {organizerId, eventId, contactId} = ids;
  const originId = organizerContactOriginId({organizerId,
    sourceKind: "hostForm", sourceEntityKind: "hostFormResponse",
    sourceEntityId: responseId});
  const store = new AudienceTestStore({
    [`organizers/${organizerId}`]: {name: "Lantern Walks",
      ownerUserId: manager, hostUserId: null, hostUserIds: [],
      hostProfiles: []},
    [`organizerFormResponses/${responseId}`]: {organizerId,
      formId: "registration-form", versionId: "version-one",
      status: "submitted"},
    "organizerFormVersions/version-one": {organizerId,
      formId: "registration-form", version: 1,
      definition: {purpose: "registration", defaultTargetKind: "event",
        defaultTargetId: eventId}},
    [`organizerFormConversionReceipts/${formConversionReceiptId(responseId,
      "crmContact")}`]: {organizerId, formId: "registration-form",
      responseId, kind: "crmContact", status: "completed",
      resultId: contactId},
    [`organizerContactOrigins/${originId}`]: {organizerId,
      sourceEntityId: responseId, sourceEntityKind: "hostFormResponse",
      currentContactId: contactId, originContactId: contactId},
    [contactPath]: {organizerId, revision: 1, deletedAt: null,
      hiddenAt: null, mergedIntoContactId: null, displayName: "Asha Rao",
      identityState: "unlinked", linkedUid: null, whatsappStatus: "unknown",
      phoneE164: "+919800000001", email: "asha@example.com"},
    [`eventSetupPreferences/${eventId}`]: {organizerId, eventId,
      revision: 1, preferences,
      paymentTerms: eventPaymentTermsFromPreferences(preferences, 1)},
    [`events/${eventId}`]: {organizerId, status: "active",
      publicationState: "published", setupRevision: 1,
      name: "Lantern Evening", eventTimezone: "Asia/Kolkata",
      startTime: time(now + 3_600_000)},
  });
  const repository = new FirestoreEventOfferRepository(store.asFirestore(),
    () => now);
  const input = {organizerId, eventId, mode: "offer" as const, rows: [row]};
  const actor = {uid: manager};
  const preview = await previewEventOffers({repository, actor, input});
  const {results: [result]} = await commitEventOffers({repository, actor,
    input: {...input, requestId: "offer-batch-one",
      planDigest: preview.planDigest}});
  const delivered: string[][] = [];
  const send = (options: {uid?: string; config?: BridgeConfig;
    revision?: number; previewOnly?: boolean;
    deliver?: () => Promise<void>} = {}) =>
    runCallable(sendEventOfferPaymentRequestSpec({
      firestore: () => store.asFirestore(),
      checkRateLimit: async () => undefined,
      config: () => options.config ?? config(true, true),
      account: async () => null, now: () => now,
      deliver: options.deliver ?? (async (_, messageIds) => {
        delivered.push(messageIds);
      }),
    }), request({...ids,
      expectedOfferRevision: options.revision ?? result.revision,
      expectedGeneration: result.generation,
      ...(options.previewOnly && {previewOnly: true})},
    options.uid ?? manager));
  const queued = () => Object.entries(store.docs)
    .filter(([path]) => path.startsWith(`${messages}/`))
    .map(([, value]) => parseMessage(value).intent);
  return {store, repository, actor, result, send, queued, delivered};
}

const lanes = (email: string, whatsapp: string) => [
  {lane: "email", status: email}, {lane: "whatsapp", status: whatsapp}];
const details = (reason: string, blockers?: string[]) =>
  (error: {code: string; details?: unknown}) => {
    assert.equal(error.code, "failed-precondition");
    assert.deepEqual(error.details, {reason, ...(blockers && {blockers})});
    return true;
  };

test("a request is queued once per lane and never repeated", async () => {
  const {send, queued, delivered, result} = await offered();
  assert.deepEqual(await send(), {offerId: result.offerId,
    lanes: lanes("queued", "queued")});
  assert.deepEqual(queued().map(({lane}) => lane).sort(),
    ["email", "whatsapp"]);
  assert.equal(queued()[0].context.subjectId, `${result.offerId}:1`);
  assert.equal(delivered[0].length, 2);
  assert.deepEqual((await send()).lanes,
    lanes("alreadyRequested", "alreadyRequested"));
  assert.equal(queued().length, 2);
  assert.deepEqual(delivered[1], []);
});

test("a preview shows the words and the lanes, and sends nothing", async () => {
  const {send, queued, delivered, result} = await offered();
  const preview = await send({previewOnly: true});
  assert.deepEqual(preview.lanes, lanes("ready", "ready"));
  assert.equal(preview.offerId, result.offerId);
  assert.match(preview.message ?? "",
    /Lantern Walks is offering you a spot at Lantern Evening/u);
  assert.deepEqual([queued(), delivered], [[], []]);

  // Only the lanes that are on have a say in it.
  const whatsappOnly = await send({previewOnly: true,
    config: config(false, true)});
  assert.deepEqual(whatsappOnly.lanes, lanes("off", "ready"));
  assert.match(whatsappOnly.message ?? "", /on their behalf\.$/u);
  const off = await send({previewOnly: true, config: config(false, false)});
  assert.deepEqual([off.lanes, off.message], [lanes("off", "off"), null]);

  const sent = await send();
  assert.equal("message" in sent, false);
  assert.deepEqual((await send({previewOnly: true})).lanes,
    lanes("alreadyRequested", "alreadyRequested"));
  assert.equal(queued().length, 2);
});

test("each lane says why it was not sent", async () => {
  const off = await offered();
  assert.deepEqual((await off.send({config: config(false, false)})).lanes,
    lanes("off", "off"));
  assert.equal(off.queued().length, 0);
  // Off is not remembered as sent: switching the lane on sends it.
  assert.deepEqual((await off.send({config: config(true, false)})).lanes,
    lanes("queued", "off"));

  const written = await offered(byInstructions);
  assert.deepEqual((await written.send()).lanes,
    lanes("queued", "notSupported"));

  const noPhone = await offered();
  noPhone.store.docs[contactPath].phoneE164 = null;
  assert.deepEqual((await noPhone.send()).lanes,
    lanes("queued", "unreachable"));
});

test("a guest's own opt-out stops WhatsApp and not the email", async () => {
  const {store, send} = await offered();
  const uid = "guest-one";
  Object.assign(store.docs[contactPath],
    {linkedUid: uid, identityState: "verified"});
  const sender = {kind: "organizer" as const,
    organizerId: ids.organizerId};
  store.docs[contactPermissionRef(store.asFirestore(), uid, sender).path] = {
    uid, senderKind: "organizer", senderId: ids.organizerId, granted: [],
    grants: {"whatsapp:eventOperations": {status: "optedOut",
      endpointE164: "+919800000001", receiptId: null}}};
  assert.deepEqual((await send()).lanes, lanes("queued", "unreachable"));
});

test("a phone changed since the channel was recorded gets no WhatsApp",
  async () => {
    const {store, send} = await offered();
    store.docs["organizerContactChannelStates/" +
      organizerContactChannelStateId(ids.organizerId, ids.contactId)] =
      seededRecord("organizerContactChannelStates/x", {
        organizerId: ids.organizerId, contactId: ids.contactId,
        adminSuppressed: false, suppressionStatus: "none",
        endpointHash: "d".repeat(64)});
    assert.deepEqual((await send()).lanes, lanes("queued", "unreachable"));
  });

test("only a current manager may ask, for the offer they reviewed",
  async () => {
    const {send, queued, result} = await offered();
    await assert.rejects(send({uid: "someone-else"}),
      {code: "permission-denied"});
    await assert.rejects(send({revision: result.revision + 1}),
      details("offer_review_required"));
    assert.equal(queued().length, 0);
  });

test("free, withdrawn and paid offers are not requested", async () => {
  const free = await offered({}, 0);
  await assert.rejects(free.send(),
    details("offer_request_blocked", ["nothingToRequest"]));

  const withdrawn = await offered();
  const {result} = withdrawn;
  const after = await mutateEventOffer({repository: withdrawn.repository,
    actor: withdrawn.actor, row, action: {kind: "withdraw",
      requestId: "withdraw-one", expectedRevision: result.revision,
      expectedGeneration: result.generation}});
  await assert.rejects(withdrawn.send({revision: after.offer.revision}),
    details("offer_request_blocked", ["offerWithdrawn"]));

  const paid = await offered(byInstructions);
  const evidence = await mutateEventOffer({repository: paid.repository,
    actor: paid.actor, row, action: {kind: "recordEvidence",
      requestId: "evidence-one", expectedRevision: paid.result.revision,
      expectedGeneration: paid.result.generation,
      evidenceReference: "412345678901"}});
  await assert.rejects(paid.send({revision: evidence.offer.revision}),
    details("offer_request_blocked", ["alreadyPaid"]));
});

test("a failed send leaves the request queued for the sweep", async () => {
  const {send, queued} = await offered();
  const answer = await send({deliver: async () => {
    throw new Error("provider unavailable");
  }});
  assert.deepEqual(answer.lanes, lanes("queued", "queued"));
  assert.equal(queued().length, 2);
});
