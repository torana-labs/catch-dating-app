import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {createOrganizerFormHandler, publishOrganizerFormHandler} from
  "./organizerForms";

const now = Timestamp.fromDate(new Date("2026-09-24T00:00:00Z"));
const connectionId = `kpc_${"d".repeat(32)}`;

/** An organizer in Nepal whose form fee routes to their Khalti account. */
async function fixture(fee: {connectionId: string | null; currency: string},
  khaltiReady = true) {
  const store = new AudienceTestStore({
    "organizers/org1": {ownerUserId: "host1", hostUserIds: ["host1"],
      hostProfiles: []},
    "paymentRoutingPolicies/app": {scope: "app", organizerId: null,
      revision: 1, updatedAt: now, eventAdmission: null,
      formFee: {route: "nepalDirect", mode: "test", currency: "NPR",
        merchantCountry: "NP"}},
    ...(khaltiReady ? {[`organizerPaymentConnections/${connectionId}`]: {
      organizerId: "org1", provider: "khalti",
      connection: "apiKeys", mode: "test", status: "ready",
      accountId: null, publicToken: null,
      secretVersionResource:
        "projects/catch-test/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
      tokenExpiresAt: null, webhookId: null, webhookUrl: null,
      webhookVerifiedAt: null, connectedByUid: "host1", revision: 1,
      refreshLeaseUntil: null, createdAt: now, updatedAt: now,
      disconnectedAt: null, lastErrorCode: null}} : {}),
  });
  const deps = {firestore: () => store.asFirestore(),
    checkRateLimit: async () => undefined, timestamp: () => now,
    publicFormId: () => "public_form_12345678901234567890"};
  const request = (data: object) => ({auth: {uid: "host1", token: {}},
    data: {organizerId: "org1", ...data}} as CallableRequest<unknown>);
  const created = await createOrganizerFormHandler(request({
    templateId: "blank", requestId: "create1", title: "Membership",
    defaultTargetKind: "organizer", defaultTargetId: null}), deps);
  const {formId} = created.form;
  const draft = store.docs[`organizerFormDrafts/${formId}`] as {
    definition: Record<string, unknown>};
  Object.assign(draft.definition, {identityPolicy: "phoneVerified",
    sections: [{sectionId: "section", title: "Details", description: null,
      pageBreak: false, questions: [{questionId: "name", key: "name",
        label: "Name", helpText: null, kind: "shortText", required: true,
        options: [], canonicalFieldId: "displayName",
        privacyClass: "organizerCustom", prefillPolicy: "never",
        hostPresentation: "detailOnly", validation: {minLength: null,
          maxLength: 100, minNumber: null, maxNumber: null,
          earliestDate: null, latestDate: null, minSelections: null,
          maxSelections: null, maxFileCount: null, maxFileSizeBytes: null,
          allowedMimeTypes: [], patternPreset: null, customError: null}}]}],
    payment: {...fee, amountPaise: 50000, description: "Membership fee",
      refundPolicy: "Refunded if the club cancels."}});
  const publish = () => publishOrganizerFormHandler(request({formId,
    expectedRevision: 1}), deps);
  return {publish};
}

test("a Nepal form fee in NPR publishes once the organizer's Khalti " +
  "account is ready", async () => {
  const h = await fixture({connectionId: null, currency: "NPR"});
  assert.equal((await h.publish()).status, "published");
});

test("a Nepal form fee needs a ready Khalti account, NPR and no connection " +
  "of its own", async () => {
  await assert.rejects((await fixture({connectionId: null, currency: "NPR"},
    false)).publish(), /Connect Khalti/u);
  await assert.rejects((await fixture({connectionId: null, currency: "INR"}))
    .publish(), /Unsupported fee currency/u);
  await assert.rejects((await fixture({connectionId, currency: "NPR"}))
    .publish(), /Connect Khalti/u);
});
