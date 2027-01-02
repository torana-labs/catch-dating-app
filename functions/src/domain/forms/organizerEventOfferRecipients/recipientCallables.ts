import {currencyFor} from "../../../platform/locations/marketConfig";
import {isCatchCheckoutCurrency} from "../../../platform/payments/paymentRoutes";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";
import {findRecipientAdmission} from "./recipientAdmission";
import {createHash} from "node:crypto";
import {offerCollectionMethod} from
  "../../formats/eventSetupPreferences/offerCollectionMethod";
import {commitOrganizerFormAdmission, previewOrganizerFormAdmission} from
  "../organizerFormAdmission/admissionService";
import * as admin from "firebase-admin";
import {stripeSecretKey} from "../../payments/stripe";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {ManageEventOfferCheckoutCallablePayload as Input} from
  "../../../platform/generated/manageEventOfferCheckoutCallablePayload";
import type {ManageEventOfferCheckoutCallableResponse as Response} from
  "../../../platform/generated/manageEventOfferCheckoutCallableResponse";
import {validateManageEventOfferCheckoutCallablePayload as validateInput} from
  "../../../platform/generated/validators/manageEventOfferCheckoutInput";
import {validateManageEventOfferCheckoutCallableResponse as validateResponse}
  from "../../../platform/generated/validators/manageEventOfferCheckoutOutput";
import {prepareCollectionRouting} from
  "../../payments/collectionRouting";
import {offerPaymentId, OFFER_PAYMENT_COLLECTION, parseOfferPayment,
  reserveOfferPayment} from "../offerPayments/offerPaymentReservation";
import {offerPaymentExecutionFor} from
  "../offerPayments/offerPaymentRuntime";
import {projectOfferPayment} from
  "../offerPayments/offerPaymentProjection";
import {claimOfferRecipientInvitation,
  readVerifiedOfferRecipient, offerRecipientGrantId} from "./recipientGrant";

import {offerCancellationPolicy} from
  "../offerPayments/offerCancellationPolicy";
import {cancelPaidOfferForCancelledEvent} from
  "../offerPayments/offerPaymentCancellation";
import {eventLocationName} from "../../events/eventPublicationAccess";
import {readTransferDetails} from "./transferDetails";
import {recordOwner} from "../../../platform/callables/policies";
import {callableWithSecrets} from "../../../platform/callables/callable";

export const recipientCallableDefaults = {
  db: () => admin.firestore(), rateLimit: checkRateLimit,
  now: Date.now,
  claim: claimOfferRecipientInvitation,
  readRecipient: readVerifiedOfferRecipient,
  prepareRouting: prepareCollectionRouting,
  reserve: reserveOfferPayment, execution: offerPaymentExecutionFor,
  project: projectOfferPayment, cancel: cancelPaidOfferForCancelledEvent,
  previewAdmission: previewOrganizerFormAdmission,
  commitAdmission: commitOrganizerFormAdmission,
  readTransfer: readTransferDetails,
};
type Deps = typeof recipientCallableDefaults;

export async function manageEventOfferCheckoutHandler(
  request: CallableRequest<unknown>, deps: Deps = recipientCallableDefaults):
  Promise<Response> {
  const uid = requireAuth(request);
  const phone = request.auth?.token.phone_number;
  if (typeof phone !== "string" || !/^\+[1-9][0-9]{7,14}$/u.test(phone)) {
    throw new HttpsError("unauthenticated", "Verify your phone to continue.");
  }
  const data = validateCallableWithAjv<Input>(request, validateInput);
  const db = deps.db();
  await deps.rateLimit(db, uid, "manageEventOfferCheckout", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const result: Response = {grant: null, payment: null,
    serverTimeMillis: deps.now()};
  const respond = () => checkedResponse(result, deps.now(),
    data.includeEventAccess === true);
  if (data.action === "claim") {
    // A returning payer can recover history even after the offer expires.
    const grantId = offerRecipientGrantId(data.token);
    result.admission = await findRecipientAdmission(db, uid, grantId);
    if (result.admission) return respond();
    delete result.admission;
    result.payment = await findOwnedPayment(db, uid, grantId, deps);
    if (result.payment) return respond();
    const claimed = await deps.claim({db, uid, token: data.token,
      authTokenPhoneNumber: phone, nowMillis: deps.now});
    result.grant = await currentGrant(db, uid, claimed.grantId, deps,
      data.includeEventDetails === true);
  } else if (data.action === "find") {
    result.admission = await findRecipientAdmission(db, uid, data.grantId);
    if (result.admission) return respond();
    delete result.admission;
    result.payment = await findOwnedPayment(db, uid, data.grantId, deps);
    if (!result.payment) {
      result.grant = await currentGrant(db, uid, data.grantId, deps,
        data.includeEventDetails === true);
    }
  } else if (data.action === "acceptFree") {
    const {grant} = await db.runTransaction((tx) => deps.readRecipient({
      db, tx, grantId: data.grantId, uid, nowMillis: deps.now()}));
    const receipt = await deps.commitAdmission({db, actorUid: uid,
      recipientGrantId: data.grantId, nowMillis: deps.now,
      payload: {organizerId: grant.organizerId, eventId: grant.eventId,
        responseId: grant.responseId, contactId: grant.contactId,
        offerId: grant.offerId,
        requestId: "free_" + createHash("sha256")
          .update(`${uid}:${data.grantId}:${data.requestId}`).digest("hex"),
        expectedOfferGeneration: data.expectedOfferGeneration,
        expectedOfferRevision: data.expectedOfferRevision,
        expectedLedgerRevision: data.expectedLedgerRevision}});
    result.admission = {eventId: receipt.eventId,
      attendeeId: receipt.attendeeId};
  } else {
    const paymentId = data.action === "prepare" ?
      offerPaymentId(data.grantId, uid, data.requestId) : data.paymentId;
    const snap = await db.collection(OFFER_PAYMENT_COLLECTION)
      .doc(paymentId).get();
    let payment;
    if (snap.exists) {
      payment = parseOfferPayment(snap.data(), paymentId);
      if (payment.recipientUid !== uid || data.action === "prepare" &&
          payment.grantId !== data.grantId) unavailable();
    } else {
      if (data.action !== "prepare") unavailable();
      const {grant, source} = await db.runTransaction((tx) =>
        deps.readRecipient({db, tx, grantId: data.grantId,
          uid, nowMillis: deps.now()}));
      const terms = source.offer.paymentSnapshot;
      if (offerCollectionMethod(terms) !== "providerCheckout" ||
          !isCatchCheckoutCurrency(terms.currency) ||
          typeof terms.expectedAmountMinor !== "number" ||
          terms.expectedAmountMinor < 100) unavailable();
      const routing = await deps.prepareRouting({db,
        organizerId: grant.organizerId, purpose: "eventAdmission",
        connectionId: null,
        amountMinor: terms.expectedAmountMinor});
      payment = (await deps.reserve({db, grantId: data.grantId,
        uid, requestId: data.requestId, routing,
        cancellationPolicy: data.cancellationPolicy,
        nowMillis: deps.now})).payment;
    }
    if (data.action === "cancelAdmission") {
      const cancelled = await deps.cancel({db, paymentId, nowMillis: deps.now(),
        guest: {uid, expectedRefundAmountPaise:
          data.expectedRefundAmountPaise}});
      if (!cancelled) {
        throw new HttpsError("failed-precondition",
          "This booking can't be canceled. Refresh to see where it stands.");
      }
      payment = parseOfferPayment((await db.collection(OFFER_PAYMENT_COLLECTION)
        .doc(paymentId).get()).data(), paymentId);
    }
    // Ended history stays readable without provider readiness or activation.
    if (!payment.admissionReceiptId &&
        !["refunded", "reviewRequired"].includes(payment.status) &&
        !(payment.status === "expired" &&
          (data.action !== "status" || !data.callback))) {
      const processor = await deps.execution({db, paymentId});
      payment = data.action === "status" && data.callback ?
        await processor.verifyClientCallback({uid,
          providerPaymentId: data.callback.paymentId,
          signature: data.callback.signature}) :
        data.action === "prepare" ? await processor.ensureOrder() :
          await processor.reconcile();
    }
    result.payment = await deps.project({db, paymentId, payment,
      uid, nowMillis: deps.now()});
  }
  return respond();
}

function checkedResponse(result: Response, nowMillis: number,
  includeEventAccess: boolean): Response {
  if (result.payment && !includeEventAccess) delete result.payment.eventId;
  result.serverTimeMillis = nowMillis;
  if (!validateResponse(result)) {
    throw new HttpsError("internal", "Invalid checkout result.");
  }
  return result;
}

async function findOwnedPayment(db: FirebaseFirestore.Firestore, uid: string,
  grantId: string, deps: Deps): Promise<Response["payment"]> {
  const candidates = await db.collection(GUEST_PAYMENTS)
    .where("purpose", "==", "offer")
    .where("grantId", "==", grantId).where("recipientUid", "==", uid)
    .orderBy("createdAt", "desc").limit(1).get();
  const snap = candidates.docs[0];
  if (!snap) return null;
  const payment = parseOfferPayment(snap.data(), snap.id);
  if (payment.grantId !== grantId || payment.recipientUid !== uid) {
    unavailable();
  }
  return deps.project({db, paymentId: snap.id, payment,
    uid, nowMillis: deps.now()});
}

async function currentGrant(db: FirebaseFirestore.Firestore, uid: string,
  grantId: string, deps: Deps, includeEventDetails: boolean):
  Promise<NonNullable<Response["grant"]>> {
  const {grant, source} = await db.runTransaction((tx) => deps.readRecipient({
    db, tx, grantId: grantId, uid, nowMillis: deps.now()}));
  const terms = source.offer.paymentSnapshot;
  const free = terms.expectedAmountMinor === 0;
  const method = offerCollectionMethod(terms);
  if (!free && (typeof terms.expectedAmountMinor !== "number" ||
      terms.expectedAmountMinor < 100 ||
      method !== "localTransfer" && (method !== "providerCheckout" ||
        !isCatchCheckoutCurrency(terms.currency)))) unavailable();
  const preview = free ? await deps.previewAdmission({db, actorUid: uid,
    recipientGrantId: grantId, nowMillis: deps.now,
    payload: {organizerId: grant.organizerId, eventId: grant.eventId,
      responseId: grant.responseId, contactId: grant.contactId,
      offerId: grant.offerId}}) : null;
  if (preview && !preview.canCommit) unavailable();
  const eventName = (source.event.name?.trim() || "Your event").slice(0, 200);
  const currency = terms.currency ?? currencyFor({
    currency: source.event.currency,
    marketId: source.event.eventMarketId ?? source.event.discoveryMarketId});
  const transfer = free || method !== "localTransfer" ? null :
    await deps.readTransfer({db, organizerId: grant.organizerId,
      organizerName: source.organizer.name.slice(0, 200), eventName,
      amountMinor: terms.expectedAmountMinor!, currency,
      instructions: terms.paymentInstructions});
  if (!free && method === "localTransfer" && !transfer) unavailable();
  const organizerName = source.organizer.name?.trim().slice(0, 200);
  const locationName = eventLocationName(source.event);
  return {grantId: grantId, eventId: source.offer.eventId, eventName,
    ...(includeEventDetails && organizerName ? {organizerName} : {}),
    ...(includeEventDetails && locationName ? {locationName} : {}),
    startTimeMillis: source.event.startTime.toMillis(),
    amountPaise: terms.expectedAmountMinor!,
    currency,
    ...(transfer ? {transfer} : {}),
    ...(preview ? {freeAdmission: {
      expectedOfferGeneration: preview.expectedOfferGeneration!,
      expectedOfferRevision: preview.expectedOfferRevision!,
      expectedLedgerRevision: preview.expectedLedgerRevision!}} : {}),
    expiresAtMillis: source.offer.expiresAtMillis,
    cancellationPolicy: offerCancellationPolicy(source.event)};
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "This invitation is unavailable.");
}
// A checkout runs its saved route, which may be Stripe.
export const manageEventOfferCheckout = callableWithSecrets(
  [stripeSecretKey],
  {timeoutSeconds: 120,
    maxInstances: 10, concurrency: 10},
  {
    name: "manageEventOfferCheckout",
    policy: recordOwner,
    input: validateInput,
    handler: (request) => manageEventOfferCheckoutHandler(request),
  },
);
