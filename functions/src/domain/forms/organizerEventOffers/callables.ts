import {validatePreviewEventOfferPreferencesCallableResponse} from
  "../../../platform/generated/validators/previewEventOfferPreferencesOutput";
import {issueOfferRecipientInvitation} from
  "../organizerEventOfferRecipients/recipientGrant";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit, RateLimitConfig} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validatePreviewEventOffersCallablePayload} from
  "../../../platform/generated/validators/previewEventOffersInput";
import {validateCommitEventOffersCallablePayload} from
  "../../../platform/generated/validators/commitEventOffersInput";
import {validateMutateEventOfferCallablePayload} from
  "../../../platform/generated/validators/mutateEventOfferInput";
import {validateEventOfferPreviewCallableResponse} from
  "../../../platform/generated/validators/eventOfferPreviewOutput";
import {validateEventOfferCommitCallableResponse} from
  "../../../platform/generated/validators/eventOfferCommitOutput";
import {validateEventOfferMutationCallableResponse} from
  "../../../platform/generated/validators/eventOfferMutationOutput";
import {FirestoreEventOfferRepository} from "./eventOfferFirestoreRepository";
import {OfferDomainError} from "./eventOfferDomain";
import {
  commitEventOffers as commit, mutateEventOffer as mutate,
  previewEventOffers as preview, OfferRepository,
  prepareEventOfferHandoff as prepareHandoff,
} from "./eventOfferService";

import {organizerHasTransferAddress} from
  "../organizerEventOfferRecipients/transferDetails";
import {validatePrepareEventOfferHandoffCallablePayload} from
  "../../../platform/generated/validators/prepareEventOfferHandoffInput";
import {validateEventOfferHandoffCallableResponse} from
  "../../../platform/generated/validators/eventOfferHandoffOutput";

import {configureEventOfferPreferences as configurePreferences} from
  "./eventOfferConfigurationService";
import {validateConfigureEventOfferPreferencesCallablePayload} from
  "../../../platform/generated/validators/configureEventOfferPreferencesInput";
import {validateConfigureEventOfferPreferencesCallableResponse} from
  "../../../platform/generated/validators/configureEventOfferPreferencesOutput";
import {BRAND} from "../../../platform/generated/brand";
import {eventManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface OfferCallableDependencies {
  firestore: () => FirebaseFirestore.Firestore;
  repository: (db: FirebaseFirestore.Firestore) => OfferRepository;
  checkRateLimit: typeof checkRateLimit;
  issueInvitation?: Parameters<typeof prepareHandoff>[0]["issueInvitation"];
  hasTransferAddress?:
    Parameters<typeof prepareHandoff>[0]["hasTransferAddress"];
}
const defaultDeps: OfferCallableDependencies = {
  firestore: () => admin.firestore(),
  repository: (db) => new FirestoreEventOfferRepository(db),
  checkRateLimit,
  issueInvitation: async (input) => {
    const invitation = await issueOfferRecipientInvitation({
      db: admin.firestore(), actorUid: input.actorUid,
      scope: {organizerId: input.organizerId, eventId: input.eventId,
        offerId: input.offerId, responseId: input.responseId},
      expectedOfferGeneration: input.expectedOfferGeneration,
      expectedOfferRevision: input.expectedOfferRevision});
    return `${BRAND.web.origin}/offer#${invitation.token}`;
  },
  hasTransferAddress: (organizerId, currency) =>
    organizerHasTransferAddress(admin.firestore(), organizerId, currency),
};

async function execute<T>(params: {
  uid: string;
  action: string;
  limit: RateLimitConfig;
  deps: OfferCallableDependencies;
  run: (repository: OfferRepository) => Promise<T>;
  validate: (value: unknown) => boolean;
}): Promise<T> {
  const {uid, action, limit, deps, run, validate} = params;
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, action, limit);
  try {
    const result = await run(deps.repository(db));
    if (!validate(result)) {
      throw new HttpsError("internal", "Invalid event offer result.");
    }
    return result;
  } catch (error) {
    if (error instanceof OfferDomainError) {
      const codes = {invalid: "invalid-argument", denied: "permission-denied",
        conflict: "failed-precondition"} as const;
      throw new HttpsError(codes[error.code], error.message,
        error.code === "conflict" ? {reason: "offer_review_required"} :
          undefined);
    }
    throw error;
  }
}

export async function previewEventOffersHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const uid = requireAuth(request);
  const input = validateCallableWithAjv(request,
    validatePreviewEventOffersCallablePayload);
  return execute({uid, action: "previewEventOffers", deps,
    limit: {maxRequests: 20, windowMs: 60 * 1000},
    run: (repository) => preview({repository, actor: {uid}, input}),
    validate: validateEventOfferPreviewCallableResponse});
}

export async function commitEventOffersHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const uid = requireAuth(request);
  const input = validateCallableWithAjv(request,
    validateCommitEventOffersCallablePayload);
  return execute({uid, action: "commitEventOffers", deps,
    limit: {maxRequests: 10, windowMs: 60 * 1000},
    run: (repository) => commit({repository, actor: {uid}, input}),
    validate: validateEventOfferCommitCallableResponse});
}

export async function mutateEventOfferHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const uid = requireAuth(request);
  const input = validateCallableWithAjv(request,
    validateMutateEventOfferCallablePayload);
  return execute({uid, action: "mutateEventOffer", deps,
    limit: {maxRequests: 30, windowMs: 60 * 1000},
    run: (repository) => mutate({repository, actor: {uid}, ...input}),
    validate: validateEventOfferMutationCallableResponse});
}

export const previewEventOffers = callable({
  name: "previewEventOffers",
  policy: eventManagers,
  input: validatePreviewEventOffersCallablePayload,
  handler: (request) => previewEventOffersHandler(request),
});
export const commitEventOffers = callable({
  name: "commitEventOffers",
  policy: eventManagers,
  input: validateCommitEventOffersCallablePayload,
  handler: (request) => commitEventOffersHandler(request),
});
export const mutateEventOffer = callable({
  name: "mutateEventOffer",
  policy: eventManagers,
  input: validateMutateEventOfferCallablePayload,
  handler: (request) => mutateEventOfferHandler(request),
});

/** Prepares editable text only; never sends or records delivery. */
export async function prepareEventOfferHandoffHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const uid = requireAuth(request);
  const input = validateCallableWithAjv(request,
    validatePrepareEventOfferHandoffCallablePayload);
  return execute({uid, action: "prepareEventOfferHandoff", deps,
    limit: {maxRequests: 30, windowMs: 60 * 1000},
    run: (repository) => prepareHandoff({repository, actor: {uid}, ...input,
      issueInvitation: deps.issueInvitation,
      hasTransferAddress: deps.hasTransferAddress}),
    validate: validateEventOfferHandoffCallableResponse});
}
export const prepareEventOfferHandoff = callable({
  name: "prepareEventOfferHandoff",
  policy: eventManagers,
  input: validatePrepareEventOfferHandoffCallablePayload,
  handler: (request) => prepareEventOfferHandoffHandler(request),
});

/** Changes future offer defaults; issued offer snapshots remain immutable. */
export async function configureEventOfferPreferencesHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateConfigureEventOfferPreferencesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "configureEventOfferPreferences", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const result = await configurePreferences({actorUid, command, deps: {
    db,
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    nowMillis: () => Date.now(),
  }});
  if (!validateConfigureEventOfferPreferencesCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid event preference result.");
  }
  return result;
}
export const configureEventOfferPreferences = callable({
  name: "configureEventOfferPreferences",
  policy: eventManagers,
  input: validateConfigureEventOfferPreferencesCallablePayload,
  handler: (request) => configureEventOfferPreferencesHandler(request),
});

/** Read-only review uses exactly the same resolver and fences as saving. */
export async function previewEventOfferPreferencesHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateConfigureEventOfferPreferencesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "previewEventOfferPreferences", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const result = await configurePreferences({actorUid, command,
    previewOnly: true, deps: {db,
      serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
      nowMillis: () => Date.now()}});
  if (!validatePreviewEventOfferPreferencesCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid event preference preview.");
  }
  return result;
}
export const previewEventOfferPreferences = callable({
  name: "previewEventOfferPreferences",
  policy: eventManagers,
  input: validateConfigureEventOfferPreferencesCallablePayload,
  handler: (request) => previewEventOfferPreferencesHandler(request),
});
