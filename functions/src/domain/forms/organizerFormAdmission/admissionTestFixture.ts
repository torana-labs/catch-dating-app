import {organizerContactOriginId} from
  "../../../platform/contact/organizerContactOrigins";
import {eventOfferId} from
  "../organizerEventOffers/eventOfferDomain";
import {formConversionReceiptId} from
  "../organizerFormAdmissionIdentity";
import {genericFormApplicationId} from
  "../organizerApplicationAccess";

import {decideAttestedPayment, pendingAttestedPayment} from
  "../../payments/attestedPayments/attestedPayment";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";

import {commitOrganizerFormAdmission} from "./admissionService";
import {actorUid, eventId, org, type Row, seatFixtureStore, type Store, ts}
  from "../../bookings/seatAuthority/seatTestFixture";

export {actorUid, eventId, hash, org, type Row, Store, ts} from
  "../../bookings/seatAuthority/seatTestFixture";
export const responseId = "response1";
export const contactId = "contact1";
export const requestId = "request1";
export const offerId = eventOfferId({organizerId: org, eventId, contactId});
export function fixture() {
  const store = seatFixtureStore();
  store.put(`organizerFormResponses/${responseId}`, {
    organizerId: org, formId: "form1", versionId: "version1",
    publicFormId: "publicformabcdefghijklmnop", draftId: "draft1",
    status: "submitted", withdrawnAt: null, identityKind: "anonymous",
    respondentUid: null, withdrawalTokenHash: null, answers: {},
    answerSnapshots: [], consentVersion: "v1", sourceLinkId: null,
    completionMillis: 1000, submittedAt: ts(1100),
    identity: {displayName: "Ada Guest", email: null, phoneE164: null,
      searchName: "ada guest", origin: "anonymous"}});
  store.put("organizerForms/form1", {organizerId: org,
    purpose: "registration", status: "published"});
  store.put("organizerFormVersions/version1", {organizerId: org,
    formId: "form1", version: 1, sourceDraftRevision: 1,
    createdByUid: actorUid, createdAt: ts(1000), publishedAt: ts(1050),
    definition: {title: "Registration", description: null,
      purpose: "registration", defaultTargetKind: "event",
      defaultTargetId: eventId, identityPolicy: "anonymous",
      sections: [{sectionId: "section1", title: "Details",
        description: null, pageBreak: false, questions: []}],
      logicRules: [],
      appearance: {preset: "minimal", logoAssetId: null,
        coverAssetId: null, activityKind: null},
      availability: {opensAt: null, closesAt: null,
        responseLimit: null, closedMessage: null},
      consent: {consentCopy: "I consent to sharing my answers.",
        consentVersion: "v1", retentionCopy: "Response retained."},
      completion: {title: "Thanks", message: null, actionKind: "none",
        actionLabel: null, actionUrl: null}}});
  store.put(`organizerFormConversionReceipts/${formConversionReceiptId(
    responseId, "crmContact")}`, {organizerId: org, formId: "form1",
    responseId, kind: "crmContact", status: "completed",
    resultId: contactId});
  const originId = organizerContactOriginId({organizerId: org,
    sourceKind: "hostForm", sourceEntityKind: "hostFormResponse",
    sourceEntityId: responseId});
  store.put(`organizerContactOrigins/${originId}`, {
    organizerId: org, currentContactId: contactId,
    originContactId: contactId, sourceKind: "hostForm",
    sourceEntityKind: "hostFormResponse", sourceEntityId: responseId,
    eventId: null, formId: "form1", responseId});
  store.put(`organizerContacts/${contactId}`, {organizerId: org,
    displayName: "Ada Guest", searchName: "ada guest",
    linkedUid: null, phoneE164: null, email: null,
    identityState: "unlinked", ambiguousCandidateContactIds: [],
    deletedAt: null, hiddenAt: null, mergedIntoContactId: null});
  store.put(`organizerEventOffers/${offerId}`, {offerId, organizerId: org,
    eventId, contactId, applicationId: responseId,
    sourceKind: "formResponse", status: "offered", generation: 1,
    revision: 2, expiresAtMillis: 4_000_000, organizerPaymentLink: null,
    paymentSnapshot: {eventPaymentRevision: 1,
      eventPaymentHash: "a".repeat(64), expectedAmountMinor: 0,
      currency: "INR", collectionMode: null,
      reusablePaymentPageUrl: null, personalPaymentLink: null,
      paymentInstructions: null, messageTemplate: null,
      expiresAtMillis: 4_000_000},
    manualPayment: {status: "none", evidenceReference: null,
      evidenceRecordedAtMillis: null, reviewedByUid: null,
      reviewedAtMillis: null, reviewNote: null,
      bankReceiptChecked: false, attestedAmountMinor: null,
      attestedCurrency: null, attestedEventPaymentRevision: null,
      attestedEventPaymentHash: null},
    offeredAtMillis: 1500, createdAtMillis: 1000,
    updatedAtMillis: 1500});
  const payload = {organizerId: org, eventId, responseId, contactId,
    offerId, expectedOfferRevision: 2, expectedOfferGeneration: 1,
    expectedLedgerRevision: 3, requestId};
  const commit = (overrides: Partial<typeof payload> = {}) =>
    commitOrganizerFormAdmission({db: store.db(), actorUid,
      payload: {...payload, ...overrides}, nowMillis: () => 2000,
      loadCurrentAuthUser: async (uid) => ({uid,
        phoneNumber: "+919999999999"})});
  return {store, payload, commit, originId};
}

export function approvedApplicationFixture() {
  const current = fixture();
  const {store} = current;
  const applicationId = genericFormApplicationId(responseId);
  store.rows.delete(`organizerFormConversionReceipts/${
    formConversionReceiptId(responseId, "crmContact")}`);
  store.get("organizerForms/form1")!.purpose = "application";
  (store.get("organizerFormVersions/version1")!.definition as Row)
    .purpose = "application";
  Object.assign(store.get(`organizerEventOffers/${offerId}`)!,
    {sourceKind: "application", applicationId});
  const source = {kind: "native", providerId: null, externalFormId: null,
    externalResponseId: responseId, importReceiptId: null};
  store.put(`organizerApplications/${applicationId}`, {organizerId: org,
    formId: "form1", formVersionId: "version1", targetKind: "event",
    targetId: eventId, linkedUid: null, contactId,
    applicantDisplayName: "Ada Guest",
    applicantDisplayNameNormalized: "ada guest",
    reviewStatus: "approved", latestResponseId: responseId, source,
    assignedReviewerUid: actorUid, reviewNote: "Accepted", revision: 2,
    submittedAt: ts(1100), updatedAt: ts(1500), reviewedAt: ts(1500)});
  return {...current, applicationId};
}

/**
 * Gives the fixture offer a 500 INR price that the organizer reviewed and
 * marked received, the way the offer service stores it.
 * @param {Store} store The fixture store.
 * @return {Row} The offer.
 */
export function paidOffer(store: Store): Row {
  const offer = store.get(`organizerEventOffers/${offerId}`)!;
  offer.paymentSnapshot = {...offer.paymentSnapshot as Row,
    expectedAmountMinor: 500, collectionMode: "manualInstructions",
    paymentInstructions: "Pay at the counter"};
  offer.manualPayment = {status: "hostAttestedReceived",
    evidenceReference: "bank-123", evidenceRecordedAtMillis: 1600,
    reviewedByUid: actorUid, reviewedAtMillis: 1800,
    reviewNote: "Checked bank statement", bankReceiptChecked: true,
    attestedAmountMinor: 500, attestedCurrency: "INR",
    attestedEventPaymentRevision: 1,
    attestedEventPaymentHash: "a".repeat(64)};
  return offer;
}

/**
 * Stores the fixture offer's attested payment record, received unless told
 * otherwise, for 500 INR unless told otherwise.
 * @param {Store} store The fixture store.
 * @param {object} options The record's status, amount and currency.
 * @return {string} The record's id.
 */
export function putAttestedRecord(store: Store, options: {
  status?: "pending" | "received" | "rejected";
  amountMinor?: number; currency?: string;
} = {}): string {
  const now = ts(1700);
  const {paymentId, payment} = pendingAttestedPayment({offerId,
    generation: 1, organizerId: org, eventId, contactId, responseId,
    countryIsoCode: "IN", method: "localTransfer", rail: "upi",
    reference: {kind: "transfer", value: "412345678901"},
    amountMinor: options.amountMinor ?? 500,
    currency: options.currency ?? "INR", termsRevision: 1,
    termsHash: "a".repeat(64), recordedByUid: actorUid, note: null}, now);
  const status = options.status ?? "received";
  const stored = status === "pending" ? payment :
    decideAttestedPayment(payment, {status, byUid: actorUid,
      statementChecked: status === "received"}, ts(1800));
  store.put(`${GUEST_PAYMENTS}/${paymentId}`, stored as unknown as Row);
  return paymentId;
}
