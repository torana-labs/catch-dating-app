import assert from "node:assert/strict";
import {createRequire} from "node:module";
import type {EventPaymentTerms} from
  "../../formats/eventSetupPreferences/types";
import {eventPaymentTermsHash} from
  "../../formats/eventSetupPreferences/resolve";
import test, {type TestContext} from "node:test";
import {
  EventOffer, eventOfferId, OfferActionReceipt, OfferDomainError,
} from "./eventOfferDomain";
import {
  commitEventOffers, mutateEventOffer, OfferApplication, OfferAuditEntry,
  OfferBatchInput, OfferBatchReceiptRecord, OfferContact, OfferEvent,
  OfferOrigin,
  OfferRepository, OfferSourceState, OfferTransaction, previewEventOffers,
  prepareEventOfferHandoff,
} from "./eventOfferService";
import {parseStoredEventOffer} from "./eventOfferFirestoreRepository";
import {BRAND} from "../../../platform/generated/brand";
import {
  type AttestedPayment, attestedPaymentId,
} from "../../payments/attestedPayments/attestedPayment";

const now = 1_800_000_000_000;
const actor = {uid: "manager-one"};
const row = {organizerId: "organizer-one", eventId: "saturday",
  applicationId: "application-one", contactId: "contact-one",
  expiresAtMillis: now + 600_000, organizerPaymentLink: null};
const input: OfferBatchInput = {organizerId: row.organizerId,
  eventId: row.eventId, mode: "offer", rows: [row]};

type State = {
  managers: Set<string>;
  applications: Map<string, OfferApplication>;
  sources: Map<string, OfferSourceState>;
  contacts: Map<string, OfferContact>;
  origins: Map<string, OfferOrigin>;
  events: Map<string, OfferEvent>;
  paymentTerms: Map<string, EventPaymentTerms>;
  offers: Map<string, EventOffer>;
  receipts: Map<string, OfferActionReceipt>;
  batches: Map<string, OfferBatchReceiptRecord>;
  audit: OfferAuditEntry[];
  organizerSetups: Map<string, {countryIsoCode: string | null;
    defaultTransferRail: string | null}>;
  attested: Map<string, AttestedPayment>;
};

function copy(state: State): State {
  return {managers: new Set(state.managers),
    applications: new Map(state.applications),
    sources: new Map(state.sources), contacts: new Map(state.contacts),
    origins: new Map(state.origins), events: new Map(state.events),
    paymentTerms: new Map(state.paymentTerms),
    offers: new Map(state.offers), receipts: new Map(state.receipts),
    batches: new Map(state.batches), audit: [...state.audit],
    organizerSetups: new Map(state.organizerSetups),
    attested: new Map(state.attested)};
}

class AtomicStore implements OfferRepository {
  state: State;
  clockMillis = now;
  handoffPermission: "available" | "optedOut" | "unavailable" =
    "available";
  private queue: Promise<void> = Promise.resolve();

  constructor() {
    this.state = {managers: new Set(["organizer-one|manager-one"]),
      applications: new Map([[row.applicationId, {
        sourceKind: "application",
        organizerId: row.organizerId, applicationId: row.applicationId,
        contactId: row.contactId, latestResponseId: "response-one",
        reviewStatus: "approved", revision: 1, targetKind: "event",
        targetId: row.eventId,
      }]]),
      sources: new Map([[row.applicationId, "submittedFormResponse"]]),
      contacts: new Map([[row.contactId, {organizerId: row.organizerId,
        contactId: row.contactId, deleted: false, hidden: false,
        mergedIntoContactId: null, revision: 1}]]),
      origins: new Map([[row.applicationId, {organizerId: row.organizerId,
        sourceResponseId: "response-one", currentContactId: row.contactId,
        originContactId: row.contactId}]]),
      events: new Map([[row.eventId, {organizerId: row.organizerId,
        eventId: row.eventId, startsAtMillis: now + 3_600_000,
        cancelled: false, sourceRevision: now}]]),
      paymentTerms: new Map([[row.eventId, {revision: 1,
        preferredCollection: null,
        paymentLink: {enabled: false, url: null},
        paymentInstructions: null, expectedAmountMinor: 0,
        currency: "INR", offerValidityMinutes: 30,
        offerMessageTemplate: null, sourceDefaultsRevision: 1,
        sourceDefaultsHash: "a".repeat(64), fieldSources: {}}]]),
      offers: new Map(),
      receipts: new Map(),
      batches: new Map(), audit: [],
      organizerSetups: new Map([[row.organizerId,
        {countryIsoCode: "IN", defaultTransferRail: null}]]),
      attested: new Map()};
  }

  async transaction<T>(callback: (tx: OfferTransaction) => Promise<T>):
    Promise<T> {
    const previous = this.queue;
    let release!: () => void;
    this.queue = new Promise<void>((resolve) => {
      release = resolve;
    });
    await previous;
    const next = copy(this.state);
    let applicationWasRead = false;
    // Like Firestore, every read comes before the first write.
    let wrote = false;
    const attestedRead = new Set<string>();
    const tx: OfferTransaction = {
      nowMillis: () => this.clockMillis,
      managerAuthorized: async (organizerId, uid) =>
        next.managers.has(`${organizerId}|${uid}`),
      application: async (id, sourceKind) => {
        await Promise.resolve();
        applicationWasRead = true;
        const found = next.applications.get(id);
        return found?.sourceKind === sourceKind ? found : null;
      },
      sourceState: async (id) => {
        assert.equal(applicationWasRead, true,
          "source resolution follows the delayed application read");
        return next.sources.get(id) ?? "revokedParticipantGrant";
      },
      contact: async (id) => next.contacts.get(id) ?? null,
      origin: async (id) => next.origins.get(id) ?? null,
      event: async (id) => next.events.get(id) ?? null,
      eventPaymentTerms: async (id) => next.paymentTerms.get(id) ?? null,
      eventPreferences: async (id) => {
        const paymentTerms = next.paymentTerms.get(id);
        return paymentTerms ? {revision: paymentTerms.revision,
          preferences: {} as import(
            "../../formats/eventSetupPreferences/types"
          ).ResolvedEventPreferences, paymentTerms} : null;
      },
      handoffPresentation: async (offer) => ({
        event: {eventId: offer.eventId, title: "Saturday Social",
          startsAtMillis: now + 3_600_000,
          timeZone: "Asia/Kolkata", lifecycle:
            next.events.get(offer.eventId)?.cancelled ?
              "canceled" as const : "current" as const},
        recipient: {contactId: offer.contactId,
          displayName: "Asha", phoneE164: "+919876543210",
          whatsappPermission: this.handoffPermission,
          sourceCurrent: true,
          contactCurrent: !next.contacts.get(offer.contactId)?.deleted},
      }),
      offer: async (id) => next.offers.get(id) ?? null,
      actionReceipt: async (id, requestId) =>
        next.receipts.get(`${id}|${requestId}`) ?? null,
      batchReceipt: async (id, requestId, requestHash) => {
        const stored = next.batches.get(`${id}|${requestId}`);
        if (!stored) return {kind: "none" as const};
        return stored.requestHash === requestHash ?
          {kind: "replay" as const, results: stored.results} :
          {kind: "conflict" as const};
      },
      hasMergedContactOffer: async (organizerId, eventId,
        canonicalContactId) =>
        [...next.origins.values()].some((origin) =>
          origin.organizerId === organizerId &&
          origin.currentContactId === canonicalContactId &&
          origin.originContactId !== canonicalContactId &&
          next.offers.has(eventOfferId({organizerId, eventId,
            contactId: origin.originContactId}))),
      organizerPaymentSetup: async (organizerId) => {
        assert.equal(wrote, false, "reads come before writes");
        return next.organizerSetups.get(organizerId) ??
          {countryIsoCode: null, defaultTransferRail: null};
      },
      attestedPayment: async (paymentId) => {
        assert.equal(wrote, false, "reads come before writes");
        attestedRead.add(paymentId);
        return next.attested.get(paymentId) ?? null;
      },
      putOffer: (offer) => {
        wrote = true;
        next.offers.set(offer.offerId, offer);
      },
      putAttestedPayment: (paymentId, payment) => {
        assert.equal(attestedRead.has(paymentId), true,
          "an attested record is read before it is written");
        wrote = true;
        next.attested.set(paymentId, payment);
      },
      createActionReceipt: (receipt) => {
        const key = `${receipt.offerId}|${receipt.requestId}`;
        assert.equal(next.receipts.has(key), false);
        next.receipts.set(key, receipt);
      },
      createBatchReceipt: (receipt) => {
        const key = `${receipt.organizerId}|${receipt.requestId}`;
        assert.equal(next.batches.has(key), false);
        next.batches.set(key, receipt);
      },
      appendAudit: (entry) => {
        next.audit.push(entry);
      },
    };
    try {
      const result = await callback(tx);
      this.state = next;
      return result;
    } finally {
      release();
    }
  }
}

function assertCode(error: unknown, code: OfferDomainError["code"]):
  boolean {
  return error instanceof OfferDomainError && error.code === code;
}

test("bulk preview and commit create only chosen event offers", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  assert.equal(store.state.offers.size, 0);
  const receipt = await commitEventOffers({repository: store, actor,
    input: {...input, requestId: "batch-request-one",
      planDigest: preview.planDigest}});
  assert.equal(receipt.results.length, 1);
  assert.equal(store.state.offers.size, 1);
  assert.equal([...store.state.offers.values()][0].status, "offered");
  assert.equal(store.state.audit.length, 2);
  assert.equal(store.state.audit[0].kind, "createDraft");
  assert.equal(store.state.audit[1].kind, "offer");
  assert.equal("attendeeId" in receipt, false);
});

test("an event's payment link reaches the offer snapshot", async () => {
  const store = new AtomicStore();
  const terms = store.state.paymentTerms.get(row.eventId)!;
  const url = "https://payments.example.com/riverside-social";
  store.state.paymentTerms.set(row.eventId, {...terms,
    preferredCollection: "reusablePage", expectedAmountMinor: 1500,
    paymentLink: {enabled: true, url}});
  const draft = await mutateEventOffer({repository: store, actor, row,
    action: {kind: "createDraft", requestId: "payment-link-draft",
      expectedRevision: 0, terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: null}}});
  assert.equal(draft.offer.paymentSnapshot.reusablePaymentPageUrl, url);
  assert.equal("paymentLinkUrl" in draft.offer.paymentSnapshot, false);
  assert.equal(draft.offer.paymentSnapshot.collectionMode, "reusablePage");
  assert.equal(draft.offer.paymentSnapshot.collectionMethod, "paymentLink");
  const off = new AtomicStore();
  off.state.paymentTerms.set(row.eventId, {...terms,
    preferredCollection: "reusablePage", expectedAmountMinor: 1500});
  await assert.rejects(() => mutateEventOffer({repository: off, actor, row,
    action: {kind: "createDraft", requestId: "payment-link-off",
      expectedRevision: 0, terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: null}}}),
  (error) => assertCode(error, "conflict"));
});

test("review digest and draft issuance fence changed event payment terms",
  async () => {
    const store = new AtomicStore();
    const preview = await previewEventOffers({repository: store,
      actor, input});
    const oldTerms = store.state.paymentTerms.get(row.eventId)!;
    store.state.paymentTerms.set(row.eventId, {...oldTerms, revision: 2,
      preferredCollection: "manualInstructions",
      paymentInstructions: "Pay by bank transfer", expectedAmountMinor: 1500});
    await assert.rejects(() => commitEventOffers({repository: store,
      actor, input: {...input, requestId: "stale-terms-batch",
        planDigest: preview.planDigest}}),
    (error) => assertCode(error, "conflict"));
    assert.equal(store.state.offers.size, 0);

    const draft = await mutateEventOffer({repository: store, actor, row,
      action: {kind: "createDraft", requestId: "terms-draft-create",
        expectedRevision: 0, terms: {expiresAtMillis: row.expiresAtMillis,
          organizerPaymentLink: null}}});
    assert.equal(draft.offer.paymentSnapshot.expectedAmountMinor, 1500);
    assert.equal(draft.offer.paymentSnapshot.collectionMethod,
      "localTransfer");
    store.state.paymentTerms.set(row.eventId, {...oldTerms, revision: 3,
      preferredCollection: "manualInstructions",
      paymentInstructions: "Pay by bank transfer", expectedAmountMinor: 2000});
    await assert.rejects(() => mutateEventOffer({repository: store,
      actor, row, action: {kind: "offer", requestId: "terms-draft-offer",
        expectedRevision: draft.offer.revision,
        expectedGeneration: draft.offer.generation}}),
    (error) => assertCode(error, "conflict"));
    const refreshed = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "reissueDraft",
        requestId: "terms-draft-refresh",
        expectedRevision: draft.offer.revision,
        expectedGeneration: draft.offer.generation,
        terms: {expiresAtMillis: row.expiresAtMillis,
          organizerPaymentLink: null}}});
    assert.equal(refreshed.offer.paymentSnapshot.eventPaymentRevision, 3);
    assert.equal(refreshed.offer.paymentSnapshot.expectedAmountMinor, 2000);
  });

test("handoff uses issued snapshot after terms change without writing",
  async () => {
    const store = new AtomicStore();
    const terms = store.state.paymentTerms.get(row.eventId)!;
    store.state.paymentTerms.set(row.eventId, {...terms,
      preferredCollection: "personalRequest", expectedAmountMinor: 1800});
    const personalRow = {...row,
      organizerPaymentLink: "https://pay.example.test/asha"};
    const issued = await mutateEventOffer({repository: store, actor,
      row: personalRow, action: {kind: "createDraft",
        requestId: "personal-draft", expectedRevision: 0,
        terms: {expiresAtMillis: row.expiresAtMillis,
          organizerPaymentLink: personalRow.organizerPaymentLink}}});
    assert.equal(issued.offer.paymentSnapshot.collectionMode,
      "personalRequest");
    assert.equal(issued.offer.paymentSnapshot.collectionMethod,
      "paymentLink");
    const offered = await mutateEventOffer({repository: store, actor,
      row: personalRow, action: {kind: "offer",
        requestId: "personal-issued",
        expectedRevision: issued.offer.revision,
        expectedGeneration: issued.offer.generation}});
    store.state.paymentTerms.set(row.eventId, {...terms, revision: 2,
      preferredCollection: "manualInstructions",
      paymentInstructions: "New instructions", expectedAmountMinor: 5000});
    const before = store.state.audit.length;
    const result = await prepareEventOfferHandoff({repository: store,
      actor, organizerId: row.organizerId, eventId: row.eventId,
      contactId: row.contactId, expectedOfferRevision: offered.offer.revision,
      expectedGeneration: offered.offer.generation});
    assert.equal(result.kind, "prepared");
    if (result.kind === "prepared") {
      assert.match(result.editableText, /https:\/\/pay\.example\.test\/asha/u);
      assert.equal(result.editableText.includes("New instructions"), false);
      assert.equal(new URL(result.whatsappUrl).searchParams.get("text"),
        result.copyText);
    }
    store.state.paymentTerms.delete(row.eventId);
    const historical = await prepareEventOfferHandoff({repository: store,
      actor, organizerId: row.organizerId, eventId: row.eventId,
      contactId: row.contactId, expectedOfferRevision: offered.offer.revision,
      expectedGeneration: offered.offer.generation});
    assert.equal(historical.kind, "prepared");
    assert.equal(store.state.audit.length, before);
    assert.equal(store.state.offers.get(offered.offer.offerId)?.revision,
      offered.offer.revision);
  });

test("handoff rechecks manager, source, contact, event, offer and permission",
  async () => {
    const store = new AtomicStore();
    const preview = await previewEventOffers({repository: store,
      actor, input});
    await commitEventOffers({repository: store, actor,
      input: {...input, requestId: "handoff-offer-batch",
        planDigest: preview.planDigest}});
    const offer = [...store.state.offers.values()][0];
    const prepare = () => prepareEventOfferHandoff({repository: store,
      actor, organizerId: row.organizerId, eventId: row.eventId,
      contactId: row.contactId, expectedOfferRevision: offer.revision,
      expectedGeneration: offer.generation});
    store.handoffPermission = "optedOut";
    const optedOut = await prepare();
    assert.equal(optedOut.kind, "blocked");
    if (optedOut.kind === "blocked") {
      assert.ok(optedOut.blockers.includes("contactOptedOut"));
    }
    store.handoffPermission = "available";
    store.state.managers.clear();
    await assert.rejects(prepare, (error) => assertCode(error, "denied"));
    store.state.managers.add("organizer-one|manager-one");
    store.state.sources.set(row.applicationId, "revokedParticipantGrant");
    const revoked = await prepare();
    assert.equal(revoked.kind, "blocked");
    if (revoked.kind === "blocked") {
      assert.ok(revoked.blockers.includes("sourceRevoked"));
    }
    store.state.sources.set(row.applicationId, "submittedFormResponse");
    store.state.contacts.get(row.contactId)!.mergedIntoContactId =
      "survivor";
    await assert.rejects(prepare, (error) => assertCode(error, "denied"));
    store.state.contacts.get(row.contactId)!.mergedIntoContactId = null;
    store.state.events.get(row.eventId)!.cancelled = true;
    const canceled = await prepare();
    assert.equal(canceled.kind, "blocked");
    if (canceled.kind === "blocked") {
      assert.ok(canceled.blockers.includes("eventCanceled"));
    }
    store.state.events.get(row.eventId)!.cancelled = false;
    await assert.rejects(() => prepareEventOfferHandoff({repository: store,
      actor, organizerId: row.organizerId, eventId: row.eventId,
      contactId: "foreign-contact", expectedOfferRevision: offer.revision,
      expectedGeneration: offer.generation}),
    (error) => assertCode(error, "conflict"));
    store.clockMillis = row.expiresAtMillis;
    const expired = await prepare();
    assert.equal(expired.kind, "blocked");
    if (expired.kind === "blocked") {
      assert.ok(expired.blockers.includes("offerExpired"));
    }
    store.clockMillis = now;
    store.state.offers.set(offer.offerId, {...offer, status: "withdrawn"});
    const withdrawn = await prepare();
    assert.equal(withdrawn.kind, "blocked");
    if (withdrawn.kind === "blocked") {
      assert.ok(withdrawn.blockers.includes("offerWithdrawn"));
    }
    assert.equal(store.state.audit.length, 2);
  });

test("stored offer parser rejects missing lifecycle evidence", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  await commitEventOffers({repository: store, actor,
    input: {...input, requestId: "batch-parse-test",
      planDigest: preview.planDigest}});
  const offer = [...store.state.offers.values()][0];
  assert.equal(parseStoredEventOffer(offer, offer.offerId).revision, 2);
  assertCode(() => parseStoredEventOffer({...offer,
    offeredAtMillis: undefined}, offer.offerId), "conflict");
  assertCode(() => parseStoredEventOffer({...offer,
    manualPayment: {...offer.manualPayment,
      bankReceiptChecked: undefined}}, offer.offerId), "conflict");
  assertCode(() => parseStoredEventOffer({...offer,
    contactId: "another-contact"}, offer.offerId), "conflict");
  assertCode(() => parseStoredEventOffer({...offer,
    status: "draft"}, offer.offerId), "conflict");
  assertCode(() => parseStoredEventOffer({...offer,
    manualPayment: {...offer.manualPayment,
      status: "hostAttestedReceived", evidenceReference: "bank-reference",
      evidenceRecordedAtMillis: now, reviewedByUid: actor.uid,
      reviewedAtMillis: now + 1, reviewNote: "Checked statement",
      bankReceiptChecked: false}}, offer.offerId), "conflict");
});

test("submitted registration with CRM origin needs no application approval",
  async () => {
    const store = new AtomicStore();
    const registration = {...row, sourceKind: "formResponse" as const,
      applicationId: "registration-response"};
    store.state.applications.set(registration.applicationId, {
      sourceKind: "formResponse", organizerId: row.organizerId,
      applicationId: registration.applicationId, contactId: null,
      latestResponseId: registration.applicationId,
      conversionContactId: row.contactId,
      conversionStatus: "completed",
      reviewStatus: "submitted", revision: 1,
      targetKind: "event", targetId: row.eventId});
    store.state.sources.set(registration.applicationId,
      "submittedFormResponse");
    store.state.origins.set(registration.applicationId, {
      organizerId: row.organizerId,
      sourceResponseId: registration.applicationId,
      currentContactId: row.contactId,
      originContactId: row.contactId});
    const batch = {...input, rows: [registration]};
    const preview = await previewEventOffers({repository: store,
      actor, input: batch});
    const result = await commitEventOffers({repository: store, actor,
      input: {...batch, requestId: "registration-offer-batch",
        planDigest: preview.planDigest}});
    assert.equal(result.results.length, 1);
    assert.equal([...store.state.offers.values()][0].sourceKind,
      "formResponse");
  });

test("registration offer rejects absent, pending or wrong CRM conversion",
  async () => {
    for (const conversion of [
      {conversionStatus: null, conversionContactId: null},
      {conversionStatus: "pending" as const,
        conversionContactId: row.contactId},
      {conversionStatus: "completed" as const,
        conversionContactId: "another-contact"},
    ]) {
      const store = new AtomicStore();
      const registration = {...row, sourceKind: "formResponse" as const,
        applicationId: "registration-response"};
      store.state.applications.set(registration.applicationId, {
        sourceKind: "formResponse", organizerId: row.organizerId,
        applicationId: registration.applicationId, contactId: null,
        latestResponseId: registration.applicationId,
        reviewStatus: "submitted", revision: 1,
        targetKind: "event", targetId: row.eventId, ...conversion});
      store.state.sources.set(registration.applicationId,
        "submittedFormResponse");
      store.state.origins.set(registration.applicationId, {
        organizerId: row.organizerId,
        sourceResponseId: registration.applicationId,
        currentContactId: row.contactId,
        originContactId: row.contactId});
      await assert.rejects(() => previewEventOffers({repository: store,
        actor, input: {...input, rows: [registration]}}),
      (error) => assertCode(error, "denied"));
      assert.equal(store.state.offers.size, 0);
    }
  });

test("batch replay is idempotent and altered request conflicts", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  const command = {repository: store, actor,
    input: {...input, requestId: "batch-replay-one",
      planDigest: preview.planDigest}};
  const first = await commitEventOffers(command);
  const offered = [...store.state.offers.values()][0];
  await mutateEventOffer({repository: store, actor, row,
    action: {kind: "withdraw", requestId: "withdraw-after-batch",
      expectedRevision: offered.revision,
      expectedGeneration: offered.generation}});
  const replay = await commitEventOffers(command);
  assert.deepEqual(replay, first);
  assert.equal(store.state.audit.length, 3);
  assert.equal([...store.state.offers.values()][0].status, "withdrawn");
  await assert.rejects(() => commitEventOffers({...command,
    input: {...command.input, mode: "draft"}}),
  (error) => assertCode(error, "conflict"));
  // The stored record keeps only results; the response is rebuilt.
  const stored = [...store.state.batches.values()][0];
  assert.deepEqual(Object.keys(stored).sort(),
    ["organizerId", "requestHash", "requestId", "results"]);
  assert.notEqual(stored.requestHash, first.requestHash);
  // A second manager reusing the request ID conflicts rather than replaying.
  store.state.managers.add(`${row.organizerId}|manager-two`);
  await assert.rejects(() => commitEventOffers({...command,
    actor: {uid: "manager-two"}}),
  (error) => assertCode(error, "conflict"));
});

test("approval, target, contact and source are rechecked", async () => {
  const variations: Array<(store: AtomicStore) => void> = [
    (s) => {
 s.state.applications.get(row.applicationId)!
   .reviewStatus = "submitted";
    },
    (s) => {
 s.state.applications.get(row.applicationId)!
   .targetId = "sunday";
    },
    (s) => {
 s.state.origins.get(row.applicationId)!
   .currentContactId = "merged-contact";
    },
    (s) => {
      s.state.sources.set(row.applicationId,
        "revokedParticipantGrant");
    },
    (s) => {
 s.state.contacts.get(row.contactId)!
   .mergedIntoContactId = "merged-contact";
    },
    (s) => {
 s.state.events.get(row.eventId)!.cancelled = true;
    },
  ];
  for (const change of variations) {
    const store = new AtomicStore();
    change(store);
    await assert.rejects(() => previewEventOffers({repository: store,
      actor, input}), (error) =>
      assertCode(error, "denied") || assertCode(error, "conflict"));
    assert.equal(store.state.offers.size, 0);
  }
});

test("manager and tenant checks fail closed with no writes", async () => {
  const store = new AtomicStore();
  await assert.rejects(() => previewEventOffers({repository: store,
    actor: {uid: "outsider"}, input}),
  (error) => assertCode(error, "denied"));
  store.state.contacts.get(row.contactId)!.organizerId = "other-organizer";
  await assert.rejects(() => previewEventOffers({repository: store,
    actor, input}),
  (error) => assertCode(error, "denied"));
  assert.equal(store.state.audit.length, 0);
});

test("stale row rolls back the entire bulk commit", async () => {
  const store = new AtomicStore();
  const second = {...row, applicationId: "application-two",
    contactId: "contact-two"};
  store.state.applications.set(second.applicationId, {
    ...store.state.applications.get(row.applicationId)!,
    applicationId: second.applicationId, contactId: second.contactId,
    latestResponseId: "response-two"});
  store.state.sources.set(second.applicationId, "organizerImported");
  store.state.contacts.set(second.contactId, {
    ...store.state.contacts.get(row.contactId)!, contactId: second.contactId});
  store.state.origins.set(second.applicationId, {
    organizerId: row.organizerId, sourceResponseId: "response-two",
    currentContactId: second.contactId,
    originContactId: second.contactId});
  const batch = {...input, rows: [row, second]};
  const preview = await previewEventOffers({repository: store,
    actor, input: batch});
  store.state.sources.set(second.applicationId, "revokedParticipantGrant");
  await assert.rejects(() => commitEventOffers({repository: store,
    actor, input: {...batch, requestId: "batch-stale-one",
      planDigest: preview.planDigest}}),
  (error) => assertCode(error, "denied"));
  assert.equal(store.state.offers.size, 0);
  assert.equal(store.state.audit.length, 0);
});

test("preview digest fences a still-approved replacement source", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  const application = store.state.applications.get(row.applicationId)!;
  application.latestResponseId = "response-replaced";
  application.revision++;
  store.state.origins.get(row.applicationId)!.sourceResponseId =
    "response-replaced";
  await assert.rejects(() => commitEventOffers({repository: store,
    actor, input: {...input, requestId: "batch-stale-source",
      planDigest: preview.planDigest}}),
  (error) => assertCode(error, "conflict"));
  assert.equal(store.state.offers.size, 0);
});

test("canonical CRM merge cannot create a second event offer", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  await commitEventOffers({repository: store, actor,
    input: {...input, requestId: "batch-before-merge",
      planDigest: preview.planDigest}});
  store.state.contacts.get(row.contactId)!.mergedIntoContactId =
    "survivor-contact";
  store.state.contacts.set("survivor-contact", {
    ...store.state.contacts.get(row.contactId)!,
    contactId: "survivor-contact", mergedIntoContactId: null});
  store.state.origins.get(row.applicationId)!.currentContactId =
    "survivor-contact";
  const survivorRow = {...row, contactId: "survivor-contact"};
  await assert.rejects(() => previewEventOffers({repository: store,
    actor, input: {...input, rows: [survivorRow]}}),
  (error) => assertCode(error, "conflict"));
  await assert.rejects(() => mutateEventOffer({repository: store,
    actor, row: survivorRow, action: {kind: "createDraft",
      requestId: "single-after-merge", expectedRevision: 0,
      terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: null}}}),
  (error) => assertCode(error, "conflict"));
  assert.equal(store.state.offers.size, 1);
});

test("exact action retry survives revoked source without resurrecting offer",
  async () => {
    const store = new AtomicStore();
    const action = {kind: "createDraft" as const,
      requestId: "single-replay-after-revoke", expectedRevision: 0,
      terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: null}};
    const created = await mutateEventOffer({repository: store,
      actor, row, action});
    store.state.sources.set(row.applicationId,
      "revokedParticipantGrant");
    const replay = await mutateEventOffer({repository: store,
      actor, row, action});
    assert.equal(replay.replayed, true);
    assert.deepEqual(replay.receipt, created.receipt);
    assert.equal(store.state.audit.length, 1);
    await assert.rejects(() => mutateEventOffer({repository: store,
      actor, row, action: {...action, terms: {...action.terms,
        expiresAtMillis: row.expiresAtMillis + 1}}}),
    (error) => assertCode(error, "conflict"));
  });

test("parallel same-contact commits serialize to one offer", async () => {
  const store = new AtomicStore();
  const preview = await previewEventOffers({repository: store,
    actor, input});
  const results = await Promise.allSettled(["batch-racer-one",
    "batch-racer-two"].map((requestId) => commitEventOffers({
    repository: store, actor, input: {...input, requestId,
      planDigest: preview.planDigest}})));
  assert.equal(results.filter((result) => result.status === "fulfilled")
    .length, 1);
  assert.equal(results.filter((result) => result.status === "rejected")
    .length, 1);
  assert.equal(store.state.offers.size, 1);
  assert.equal(store.state.audit.length, 2);
});

test("transaction retry after expiry cannot issue from request-start time",
  async () => {
    const store = new AtomicStore();
    const preview = await previewEventOffers({repository: store,
      actor, input});
    const retrying: OfferRepository = {transaction: async (callback) => {
      await assert.rejects(() => store.transaction(async (tx) => {
        await callback(tx);
        throw new Error("retry transaction");
      }), /retry transaction/u);
      store.clockMillis = row.expiresAtMillis;
      return store.transaction(callback);
    }};
    await assert.rejects(() => commitEventOffers({repository: retrying,
      actor, input: {...input, requestId: "batch-retried-after-expiry",
        planDigest: preview.planDigest}}),
    (error) => assertCode(error, "invalid"));
    assert.equal(store.state.offers.size, 0);
    assert.equal(store.state.audit.length, 0);
  });

test("mutations append audited manual decisions without accepting evidence",
  async () => {
    const store = new AtomicStore();
    const preview = await previewEventOffers({repository: store,
      actor, input});
    await commitEventOffers({repository: store, actor,
      input: {...input, requestId: "batch-payment-one",
        planDigest: preview.planDigest}});
    const offered = [...store.state.offers.values()][0];
    const evidence = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "recordEvidence",
        requestId: "evidence-request-one",
        expectedRevision: offered.revision,
        expectedGeneration: offered.generation,
        evidenceReference: "bank-reference-123"}});
    assert.equal(evidence.offer.manualPayment.status, "evidenceSubmitted");
    const reviewed = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "reconcileEvidence",
        requestId: "review-request-one",
        expectedRevision: evidence.offer.revision,
        expectedGeneration: evidence.offer.generation,
        decision: "hostAttestedReceived", reviewNote: "Statement checked",
        bankReceiptChecked: true}});
    assert.equal(reviewed.offer.manualPayment.reviewedByUid, actor.uid);
    assert.equal(store.state.audit.at(-1)!.paymentStatus,
      "hostAttestedReceived");
    assert.equal("evidenceReference" in store.state.audit.at(-1)!, false);
    await assert.rejects(() => mutateEventOffer({repository: store,
      actor: {uid: "outsider"}, row,
      action: {kind: "withdraw", requestId: "outsider-withdraw",
        expectedRevision: reviewed.offer.revision,
        expectedGeneration: reviewed.offer.generation}}),
    (error) => assertCode(error, "denied"));
  });

test("closure and payment review survive CRM merge and source revocation",
  async () => {
    const store = new AtomicStore();
    const preview = await previewEventOffers({repository: store,
      actor, input});
    await commitEventOffers({repository: store, actor,
      input: {...input, requestId: "batch-close-after-merge",
        planDigest: preview.planDigest}});
    const offered = [...store.state.offers.values()][0];
    store.state.origins.get(row.applicationId)!.currentContactId =
      "merged-contact";
    store.state.contacts.get(row.contactId)!.mergedIntoContactId =
      "merged-contact";
    store.state.sources.set(row.applicationId,
      "revokedParticipantGrant");
    const evidence = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "recordEvidence",
        requestId: "late-reference-after-merge",
        expectedRevision: offered.revision,
        expectedGeneration: offered.generation,
        evidenceReference: "bank-reference"}});
    const closed = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "withdraw",
        requestId: "withdraw-after-merge",
        expectedRevision: evidence.offer.revision,
        expectedGeneration: evidence.offer.generation}});
    const reviewed = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "reconcileEvidence",
        requestId: "review-after-merge",
        expectedRevision: closed.offer.revision,
        expectedGeneration: closed.offer.generation,
        decision: "rejected", reviewNote: "No matching bank credit",
        bankReceiptChecked: false}});
    assert.equal(reviewed.offer.status, "withdrawn");
    assert.equal(reviewed.offer.manualPayment.status, "rejected");
    assert.equal(store.state.audit.length, 5);
  });

test("late manual attestation uses historical terms, not current terms",
  async () => {
    const store = new AtomicStore();
    const prior = store.state.paymentTerms.get(row.eventId)!;
    store.state.paymentTerms.set(row.eventId, {...prior,
      preferredCollection: "manualInstructions",
      paymentInstructions: "Pay by bank transfer", expectedAmountMinor: 1200});
    const preview = await previewEventOffers({repository: store,
      actor, input});
    await commitEventOffers({repository: store, actor,
      input: {...input, requestId: "historical-offer-batch",
        planDigest: preview.planDigest}});
    const offer = [...store.state.offers.values()][0];
    store.state.paymentTerms.set(row.eventId, {...prior,
      revision: 2, expectedAmountMinor: 5000});
    store.clockMillis = row.expiresAtMillis + 1;
    const evidence = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "recordEvidence",
        requestId: "historical-evidence", expectedRevision: offer.revision,
        expectedGeneration: offer.generation,
        evidenceReference: "bank-credit-1200"}});
    const reviewed = await mutateEventOffer({repository: store, actor,
      row, action: {kind: "reconcileEvidence",
        requestId: "historical-review",
        expectedRevision: evidence.offer.revision,
        expectedGeneration: evidence.offer.generation,
        decision: "hostAttestedReceived", reviewNote: "Statement checked",
        bankReceiptChecked: true}});
    assert.equal(reviewed.offer.paymentSnapshot.expectedAmountMinor, 1200);
    assert.equal(reviewed.offer.manualPayment.attestedAmountMinor, 1200);
    assert.equal(reviewed.offer.manualPayment.attestedCurrency, "INR");
    assert.equal(reviewed.offer.manualPayment.attestedEventPaymentRevision, 1);
    assert.equal(reviewed.offer.manualPayment.attestedEventPaymentHash,
      offer.paymentSnapshot.eventPaymentHash);
    assert.equal("admitted" in reviewed.offer, false);
    assert.equal("providerReceipt" in reviewed.offer.manualPayment, false);
  });

for (const free of [false, true]) {
  test(`communication checked before ${free ? "free" : "paid"} invitation`,
    async () => {
      const store = new AtomicStore();
      store.state.paymentTerms.set(row.eventId, {
        ...store.state.paymentTerms.get(row.eventId)!,
        preferredCollection: free ? null : "catchCheckout",
        expectedAmountMinor: free ? 0 : 1800,
        currency: "INR",
      });
      const preview = await previewEventOffers({
        repository: store, actor, input});
      await commitEventOffers({repository: store, actor,
        input: {...input, requestId: "automatic-handoff-offer",
          planDigest: preview.planDigest}});
      const offer = [...store.state.offers.values()][0];
      assert.equal(offer.paymentSnapshot.collectionMethod,
        free ? null : "providerCheckout");
      // An offer stored before collectionMethod still takes the recipient
      // checkout flow from its collectionMode.
      delete offer.paymentSnapshot.collectionMethod;
      const calls: unknown[] = [];
      const prepare = () => prepareEventOfferHandoff({repository: store, actor,
        organizerId: row.organizerId, eventId: row.eventId,
        contactId: row.contactId, expectedOfferRevision: offer.revision,
        expectedGeneration: offer.generation,
        issueInvitation: async (scope) => {
          calls.push(scope);
          return `${BRAND.web.origin}/offer#${"a".repeat(43)}`;
        }});
      store.handoffPermission = "optedOut";
      assert.equal((await prepare()).kind, "blocked");
      assert.equal(calls.length, 0);
      store.handoffPermission = "available";
      const prepared = await prepare();
      assert.equal(prepared.kind, "prepared");
      assert.deepEqual(calls, [{organizerId: row.organizerId,
        eventId: row.eventId, offerId: offer.offerId,
        responseId: "response-one", actorUid: actor.uid,
        expectedOfferGeneration: offer.generation,
        expectedOfferRevision: offer.revision}]);
      if (prepared.kind === "prepared") {
        assert.ok(prepared.copyText.includes(`${BRAND.web.origin}/offer#`));
      }
    });
}

test("a transfer offer links to the organizer's address when it can",
  async () => {
    const store = new AtomicStore();
    store.state.paymentTerms.set(row.eventId, {
      ...store.state.paymentTerms.get(row.eventId)!,
      preferredCollection: "manualInstructions",
      paymentInstructions: "Add your name.",
      expectedAmountMinor: 1800, currency: "INR"});
    const preview = await previewEventOffers({
      repository: store, actor, input});
    await commitEventOffers({repository: store, actor,
      input: {...input, requestId: "transfer-handoff-offer",
        planDigest: preview.planDigest}});
    const offer = [...store.state.offers.values()][0];
    const prepare = async (address: boolean, refusal?: string) => {
      const result = await prepareEventOfferHandoff({
        repository: store, actor, organizerId: row.organizerId,
        eventId: row.eventId, contactId: row.contactId,
        expectedOfferRevision: offer.revision,
        expectedGeneration: offer.generation,
        hasTransferAddress: async () => address,
        issueInvitation: async () => {
          if (refusal) throw Object.assign(new Error(), {code: refusal});
          return `${BRAND.web.origin}/offer#${"a".repeat(43)}`;
        }});
      assert.equal(result.kind, "prepared");
      const text = result.kind === "prepared" ? result.copyText : "";
      assert.ok(text.includes("Add your name."));
      return text.includes("/offer#");
    };
    assert.equal(await prepare(true), true);
    assert.equal(await prepare(false), false);
    assert.equal(await prepare(true, "failed-precondition"), false);
    await assert.rejects(prepare(true, "permission-denied"));
  });

/** Captures the structured warnings the currency rule logs. */
function captureWarnings(context: TestContext): unknown[][] {
  const logger = createRequire(__filename)("firebase-functions/logger") as
    {warn: (...args: unknown[]) => void};
  const seen: unknown[][] = [];
  context.mock.method(logger, "warn", (...args: unknown[]) => {
    seen.push(args);
  });
  return seen;
}

/** A store whose event is in one currency and whose terms name another. */
function pricedStore(eventCurrency: string | undefined,
  terms: Partial<EventPaymentTerms>): AtomicStore {
  const store = new AtomicStore();
  const event = store.state.events.get(row.eventId)!;
  store.state.events.set(row.eventId, eventCurrency === undefined ? event :
    {...event, currency: eventCurrency});
  store.state.paymentTerms.set(row.eventId, {
    ...store.state.paymentTerms.get(row.eventId)!,
    preferredCollection: "manualInstructions",
    paymentInstructions: "Pay at the door", expectedAmountMinor: 1500,
    ...terms});
  return store;
}

function draftOffer(store: AtomicStore, requestId: string) {
  return mutateEventOffer({repository: store, actor, row,
    action: {kind: "createDraft", requestId, expectedRevision: 0,
      terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: null}}});
}

test("a Nepal event whose terms say INR offers in NPR, warned",
  async (context) => {
    const seen = captureWarnings(context);
    const store = pricedStore("NPR", {currency: "INR"});
    const terms = store.state.paymentTerms.get(row.eventId)!;
    const draft = await draftOffer(store, "nepal-offer-draft");
    assert.equal(draft.offer.paymentSnapshot.currency, "NPR");
    assert.equal(draft.offer.paymentSnapshot.expectedAmountMinor, 1500);
    // The snapshot still pins the stored terms, which keep their currency.
    assert.equal(draft.offer.paymentSnapshot.eventPaymentHash,
      eventPaymentTermsHash(terms));
    assert.equal(store.state.paymentTerms.get(row.eventId)!.currency, "INR");
    assert.deepEqual(seen, [[
      "Event payment terms use the event's currency, not the defaults'",
      {eventId: row.eventId, termsCurrency: "INR", eventCurrency: "NPR"}]]);
    const offered = await mutateEventOffer({repository: store, actor, row,
      action: {kind: "offer", requestId: "nepal-offer-issue",
        expectedRevision: draft.offer.revision,
        expectedGeneration: draft.offer.generation}});
    assert.equal(offered.offer.status, "offered");
    assert.equal(offered.offer.paymentSnapshot.currency, "NPR");
  });

test("a Nepal personal request asks for NPR", async (context) => {
  captureWarnings(context);
  const store = pricedStore("NPR", {currency: "INR",
    preferredCollection: "personalRequest", paymentInstructions: null});
  const link = "https://payments.example.com/riverside-social/asha";
  const draft = await mutateEventOffer({repository: store, actor, row,
    action: {kind: "createDraft", requestId: "nepal-request-draft",
      expectedRevision: 0, terms: {expiresAtMillis: row.expiresAtMillis,
        organizerPaymentLink: link}}});
  assert.equal(draft.offer.paymentSnapshot.currency, "NPR");
  assert.equal(draft.offer.paymentSnapshot.personalPaymentLink, link);
});

test("an India event offers in INR, unwarned", async (context) => {
  const seen = captureWarnings(context);
  for (const [requestId, store] of [
    ["india-offer-draft", pricedStore("INR", {currency: "INR"})],
    ["unread-offer-draft", pricedStore(undefined, {currency: "INR"})],
  ] as const) {
    const draft = await draftOffer(store, requestId);
    assert.equal(draft.offer.paymentSnapshot.currency, "INR");
  }
  assert.deepEqual(seen, []);
});

test("terms in a currency with other decimal places are refused",
  async (context) => {
    const seen = captureWarnings(context);
    const store = pricedStore("JPY", {currency: "INR"});
    await assert.rejects(() => draftOffer(store, "yen-offer-draft"),
      (error) => assertCode(error, "conflict") &&
        (error as Error).message ===
          "Set this event's price in the currency of its city.");
    assert.equal(store.state.offers.size, 0);
    assert.deepEqual(seen, []);
  });

test("a free offer is never refused for its currency", async (context) => {
  const seen = captureWarnings(context);
  // Zero means the same in any currency, so other decimal places take the
  // event's currency instead of being refused.
  const yen = pricedStore("JPY", {currency: "INR", expectedAmountMinor: 0,
    preferredCollection: null, paymentInstructions: null});
  const draft = await draftOffer(yen, "free-yen-draft");
  assert.equal(draft.offer.paymentSnapshot.currency, "JPY");
  assert.equal(draft.offer.paymentSnapshot.expectedAmountMinor, 0);
  assert.equal(seen.length, 1);
});

test("an existing offer keeps the currency it was drafted in",
  async (context) => {
    const seen = captureWarnings(context);
    const store = pricedStore(undefined, {currency: "INR"});
    const draft = await draftOffer(store, "legacy-offer-draft");
    assert.equal(draft.offer.paymentSnapshot.currency, "INR");
    // The event's currency becomes readable after the draft was saved.
    const event = store.state.events.get(row.eventId)!;
    store.state.events.set(row.eventId, {...event, currency: "NPR"});
    const offered = await mutateEventOffer({repository: store, actor, row,
      action: {kind: "offer", requestId: "legacy-offer-issue",
        expectedRevision: draft.offer.revision,
        expectedGeneration: draft.offer.generation}});
    assert.equal(offered.offer.status, "offered");
    assert.deepEqual(offered.offer.paymentSnapshot,
      draft.offer.paymentSnapshot);
    assert.equal([...store.state.offers.values()][0].paymentSnapshot.currency,
      "INR");
    assert.deepEqual(seen, []);
  });

/**
 * A store with one offered offer on the given payment terms.
 * @param {Partial<EventPaymentTerms>} terms Terms over the free default.
 * @return {Promise<object>} The store and the offered offer.
 */
async function offeredOn(terms: Partial<EventPaymentTerms>):
  Promise<{store: AtomicStore; offer: EventOffer}> {
  const store = new AtomicStore();
  store.state.paymentTerms.set(row.eventId,
    {...store.state.paymentTerms.get(row.eventId)!, ...terms});
  const preview = await previewEventOffers({repository: store, actor, input});
  await commitEventOffers({repository: store, actor, input: {...input,
    requestId: "attested-offer-batch", planDigest: preview.planDigest}});
  return {store, offer: [...store.state.offers.values()][0]};
}

const paymentLinkTerms: Partial<EventPaymentTerms> = {
  preferredCollection: "reusablePage", expectedAmountMinor: 1500,
  paymentLink: {enabled: true,
    url: "https://payments.example.com/riverside-social"}};
const transferTerms: Partial<EventPaymentTerms> = {
  preferredCollection: "manualInstructions",
  paymentInstructions: "Pay the club by UPI", expectedAmountMinor: 1200};

const recordEvidence = (store: AtomicStore, offer: EventOffer,
  evidenceReference: string) => mutateEventOffer({repository: store, actor,
  row, action: {kind: "recordEvidence", requestId: "attested-evidence",
    expectedRevision: offer.revision, expectedGeneration: offer.generation,
    evidenceReference}});

const reconcile = (store: AtomicStore, offer: EventOffer,
  decision: "hostAttestedReceived" | "rejected") => mutateEventOffer({
  repository: store, actor, row, action: {kind: "reconcileEvidence",
    requestId: "attested-review", expectedRevision: offer.revision,
    expectedGeneration: offer.generation, decision,
    reviewNote: "  Statement checked  ",
    bankReceiptChecked: decision === "hostAttestedReceived"}});

test("recording evidence on a payment-link offer writes a pending record",
  async () => {
    const {store, offer} = await offeredOn(paymentLinkTerms);
    const evidence = await recordEvidence(store, offer, " PL-2231 ");
    const paymentId = attestedPaymentId(offer.offerId, offer.generation);
    assert.deepEqual([...store.state.attested.keys()], [paymentId]);
    const payment = store.state.attested.get(paymentId)!;
    assert.equal(payment.purpose, "attested");
    assert.equal(payment.status, "pending");
    assert.equal(payment.method, "paymentLink");
    assert.equal(payment.rail, null);
    assert.deepEqual(payment.reference,
      {kind: "paymentLink", value: "PL-2231"});
    assert.equal(payment.amountMinor, 1500);
    assert.equal(payment.currency, "INR");
    assert.deepEqual(payment.for,
      {kind: "offer", offerId: offer.offerId, generation: offer.generation});
    assert.equal(payment.termsRevision,
      offer.paymentSnapshot.eventPaymentRevision);
    assert.equal(payment.termsHash, offer.paymentSnapshot.eventPaymentHash);
    assert.equal(payment.contactId, row.contactId);
    assert.equal(payment.responseId, null);
    assert.equal(payment.recordedByUid, actor.uid);
    assert.equal(payment.recordedAtMillis, now);
    // The offer's own review is written exactly as before.
    assert.equal(evidence.offer.manualPayment.status, "evidenceSubmitted");
    assert.equal(evidence.offer.manualPayment.evidenceReference, "PL-2231");
    // An exact retry replays without a second write.
    await recordEvidence(store, offer, " PL-2231 ");
    assert.equal(store.state.attested.size, 1);
  });

test("recording evidence on a transfer offer in India names UPI",
  async () => {
    const {store, offer} = await offeredOn(transferTerms);
    await recordEvidence(store, offer, "412345678901");
    const payment = store.state.attested.get(
      attestedPaymentId(offer.offerId, offer.generation))!;
    assert.equal(payment.method, "localTransfer");
    assert.equal(payment.rail, "upi");
    assert.deepEqual(payment.reference,
      {kind: "transfer", value: "412345678901"});
    assert.equal(payment.amountMinor, 1200);
  });

test("a transfer offer in a country without rails names none",
  async () => {
    const {store, offer} = await offeredOn(transferTerms);
    store.state.organizerSetups.set(row.organizerId,
      {countryIsoCode: "US", defaultTransferRail: null});
    await recordEvidence(store, offer, "Bank transfer 4417");
    const payment = store.state.attested.get(
      attestedPaymentId(offer.offerId, offer.generation))!;
    assert.equal(payment.rail, null);
    assert.deepEqual(payment.reference,
      {kind: "transfer", value: "Bank transfer 4417"});
  });

test("a transfer for an organizer with no known country names no rail",
  async () => {
    const {store, offer} = await offeredOn(transferTerms);
    store.state.organizerSetups.set(row.organizerId,
      {countryIsoCode: null, defaultTransferRail: null});
    await recordEvidence(store, offer, "412345678901");
    assert.equal(store.state.offers.get(offer.offerId)!.manualPayment.status,
      "evidenceSubmitted");
    const payment = store.state.attested.get(
      attestedPaymentId(offer.offerId, offer.generation))!;
    assert.equal(payment.rail, null);
  });

test("any reference the offer keeps saves on the record in full", async () => {
  const {store, offer} = await offeredOn(transferTerms);
  // Free text past the old 180-character limit, up to the offer's 240.
  const reference = ("Paid cash to the door volunteer and will send a " +
    "screenshot of the transfer later. ").repeat(3).slice(0, 239) + ".";
  assert.equal(reference.length, 240);
  await recordEvidence(store, offer, reference);
  assert.equal(store.state.offers.get(offer.offerId)!.manualPayment
    .evidenceReference, reference);
  const payment = store.state.attested.get(
    attestedPaymentId(offer.offerId, offer.generation))!;
  assert.equal(payment.reference.value, reference);
});

test("the host's review marks the record received or rejected",
  async () => {
    for (const decision of ["hostAttestedReceived", "rejected"] as const) {
      const {store, offer} = await offeredOn(transferTerms);
      const evidence = await recordEvidence(store, offer, "412345678901");
      store.clockMillis = now + 60_000;
      const reviewed = await reconcile(store, evidence.offer, decision);
      const payment = store.state.attested.get(
        attestedPaymentId(offer.offerId, offer.generation))!;
      assert.equal(payment.status,
        decision === "rejected" ? "rejected" : "received");
      assert.equal(payment.statementChecked,
        decision === "hostAttestedReceived");
      assert.equal(payment.attestedByUid, actor.uid);
      assert.equal(payment.attestedAtMillis, now + 60_000);
      assert.equal(payment.note, "Statement checked");
      assert.equal(payment.recordedAtMillis, now);
      assert.equal(reviewed.offer.manualPayment.status, decision);
    }
  });

test("reviewing evidence recorded before the record existed creates it",
  async () => {
    const {store, offer} = await offeredOn(paymentLinkTerms);
    const evidence = await recordEvidence(store, offer, "PL-2231");
    store.state.attested.clear();
    store.clockMillis = now + 60_000;
    await reconcile(store, evidence.offer, "hostAttestedReceived");
    const payment = store.state.attested.get(
      attestedPaymentId(offer.offerId, offer.generation))!;
    assert.equal(payment.status, "received");
    assert.equal(payment.statementChecked, true);
    assert.deepEqual(payment.reference,
      {kind: "paymentLink", value: "PL-2231"});
    // Recorded when the offer's evidence was, decided now.
    assert.equal(payment.recordedAtMillis, now);
    assert.equal(payment.attestedAtMillis, now + 60_000);
  });

test("a checkout or free offer writes no attested record", async () => {
  for (const terms of [{preferredCollection: "catchCheckout" as const,
    expectedAmountMinor: 1800}, {}]) {
    const {store, offer} = await offeredOn(terms);
    const evidence = await recordEvidence(store, offer, "pay-reference-1");
    await reconcile(store, evidence.offer, "rejected");
    assert.equal(store.state.attested.size, 0);
    assert.equal(store.state.offers.get(offer.offerId)!.manualPayment.status,
      "rejected");
  }
});
