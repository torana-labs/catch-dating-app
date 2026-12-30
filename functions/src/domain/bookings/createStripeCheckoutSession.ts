import {catchCollectedProviderForCurrency, usesLegacyCatchStripe} from
  "../../platform/payments/paymentMarkets";
import {paymentsCatalog} from "../../platform/generated/paymentsCatalog";
import {currencyFor} from "../../platform/locations/marketConfig";
import {BOOKING_PAYMENT_PURPOSE, bookingPaymentRef} from "../payments/bookingPayments";
import {hasEventCommunityMembership} from
  "../payments/memberships/communityMembershipAuthority";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {EventDocument} from "../../platform/generated/firestoreAdminTypes";
import {hasBlockingRelationship} from "../safety/blocking";
import {assertNoUserEventScheduleConflict} from "../events/scheduleConflicts";
import {normalizePayloadStrings} from "../../platform/callables/callablePayloadNormalization";
import {requireCatchBookingAuthority} from "../events/eventOrigin";
import {requirePublicConfiguredEvent} from "../events/configuredEvent";
import {requireAuth} from "../../platform/access/auth";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {eventParticipationId} from "../../platform/access/relationshipDocuments";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {organizerOwnerUserId} from "../../platform/access/organizerHosts";
import {
  assertPolicyAllowsSignup,
  assertPolicyAllowsMembership,
  cohortIdForUser,
  eventPolicyFromEvent,
  hasAcceptedWaitlistOfferAccess,
  hasHostApprovedJoinRequest,
  hasValidInviteForEvent,
  quotePriceInPaise,
  rosterFromEvent,
  rosterWithReservedWaitlistOffers,
} from "../events/eventPolicy";
import {resolveInviteAttribution} from "../events/inviteLinks";
import type {RequireActivePairHold} from "./pairPlan";
import type {
  CreateStripeCheckoutSessionCallablePayload,
} from "../../platform/generated/createStripeCheckoutSessionCallablePayload";
import {
  validateCreateStripeCheckoutSessionCallablePayload,
} from
  "../../platform/generated/validators/createStripeCheckoutSessionInput";
import {
  createStripeClient,
  stripeCheckoutCancelUrlValue,
  stripeCheckoutSuccessUrlValue,
  stripeFeeAmountMinor,
  StripeClient,
  stripeSecretKey,
} from "../payments/stripe";
import {findOnboardedConnection, type PaymentMode, stripeModeFromKey} from
  "../payments/hostPaymentAccounts";
import {fetchEventWithCohortCounts} from
  "../events/eventCohortCounts";
import {BRAND} from "../../platform/generated/brand";
import {
  evaluateHostMembershipContext,
  hostMembershipRestrictionCopy,
  readHostMembershipContext,
} from "../payments/hostMemberships/entitlementReader";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateEventBookingDocument} from
  "../../platform/generated/validators/eventBookingDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";

export interface CreateStripeCheckoutSessionDeps {
  firestore: () => FirebaseFirestore.Firestore;
  stripe: () => StripeClient;
  serverTimestamp: () => unknown;
  checkRateLimit?: typeof checkRateLimit;
  readMembershipContext?: typeof readHostMembershipContext;
  nowMillis?: () => number;
  /** Test or live, from the configured Stripe key. */
  stripeMode?: () => PaymentMode;
  /** Connections: the hold a pair booking uses. */
  requirePairHold: RequireActivePairHold;
}

export const stripeCheckoutBookingDeps:
Omit<CreateStripeCheckoutSessionDeps, "requirePairHold"> = {
  firestore: () => admin.firestore(),
  stripe: createStripeClient,
  stripeMode: () => stripeModeFromKey(stripeSecretKey.value()),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit,
  readMembershipContext: readHostMembershipContext,
  nowMillis: Date.now,
};

export async function createStripeCheckoutSessionHandler(
  request: CallableRequest<unknown>,
  deps: CreateStripeCheckoutSessionDeps
) {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<
    CreateStripeCheckoutSessionCallablePayload
  >(
    request,
    validateCreateStripeCheckoutSessionCallablePayload,
    normalizeStripeCheckoutPayload
  );
  const {eventId, inviteCode, inviteLinkId, crossPathsPairHoldId} = payload;
  const db = deps.firestore();

  const [
    eventSnap,
    userSnap,
    participationSnap,
    activeParticipationsSnap,
  ] = await Promise.all([
    db.collection("events").doc(eventId).get(),
    db.collection("users").doc(uid).get(),
    db.collection("eventBookings")
      .doc(eventParticipationId(eventId, uid))
      .get(),
    db.collection("eventBookings")
      .where("eventId", "==", eventId)
      .where("status", "in", ["signedUp", "attended"])
      .get(),
  ]);

  if (!eventSnap.exists) {
    throw new HttpsError("not-found", "Event not found.");
  }
  if (!userSnap.exists) {
    throw new HttpsError("not-found", "User profile not found.");
  }

  const event = await fetchEventWithCohortCounts(db, eventId,
    requirePublicConfiguredEvent(readRecord(eventSnap, validateEventDocument)));
  requireCatchBookingAuthority(event);
  const user = readRecord(userSnap, validateUserProfileDocument);
  const currency = currencyFor({currency: event.currency,
    marketId: event.eventMarketId ??
      event.discoveryMarketId}).toUpperCase();
  // Catch's Stripe takes only currencies whose market has no split provider
  // of its own; the others book through that provider.
  if (!usesLegacyCatchStripe(currency)) {
    const provider = catchCollectedProviderForCurrency(currency);
    throw new HttpsError(
      "failed-precondition",
      `Use ${paymentsCatalog.providers[provider].label} for ${currency} ` +
        "paid bookings."
    );
  }

  const participation = participationSnap.exists ?
    readRecord(participationSnap, validateEventBookingDocument) :
    null;
  if (
    participation?.status === "signedUp" ||
    participation?.status === "attended"
  ) {
    throw new HttpsError(
      "already-exists",
      "You are already booked for this event."
    );
  }

  const signedUpCount = activeParticipationsSnap.docs
    .filter((doc) => doc.data().status === "signedUp")
    .length;
  if (!crossPathsPairHoldId &&
      (event.bookedCount ?? signedUpCount) >= event.capacityLimit) {
    throw new HttpsError(
      "failed-precondition",
      "This event is full. You can join the waitlist instead."
    );
  }

  await assertNoUserEventScheduleConflict(db, {
    uid,
    eventId,
    startTimeMillis: event.startTime.toMillis(),
    endTimeMillis: event.endTime.toMillis(),
  });

  const activeParticipantIds = activeParticipationsSnap.docs
    .map((doc) => doc.data().uid)
    .filter((participantUid) => typeof participantUid === "string");
  if (await hasBlockingRelationship(db, uid, activeParticipantIds)) {
    throw new HttpsError(
      "failed-precondition",
      "This event is unavailable."
    );
  }

  const policy = eventPolicyFromEvent(event);
  const cohortId = cohortIdForUser(user);
  const hasWaitlistOfferAccess =
    hasAcceptedWaitlistOfferAccess(participation);
  const hasValidInvite = await hasValidInviteForEvent({
    db,
    eventId,
    policy,
    inviteCode,
  });
  const pairHold = crossPathsPairHoldId ?
    await deps.requirePairHold({
      db,
      holdId: crossPathsPairHoldId,
      eventId,
      requesterUid: uid,
    }) : null;
  const admissionRoster = await rosterWithReservedWaitlistOffers(
    db,
    eventId,
    {
      ...rosterFromEvent(event),
      totalBooked: (event.bookedCount ?? signedUpCount) +
        Math.max(0, event.crossPathsPairHeldCount ?? 0),
    },
    {excludeUid: uid}
  );
  const hasActiveCommunityMembership = await hasEventCommunityMembership({
    db, organizerId: event.organizerId, uid, policy,
  });
  // Pair holds are inventory, never community entitlement.
  assertPolicyAllowsMembership({policy, hasActiveCommunityMembership});
  if (!pairHold) {
    assertPolicyAllowsSignup({
      hasActiveCommunityMembership,
      policy,
      cohortId,
      roster: admissionRoster,
      hasValidInvite: hasValidInvite || hasWaitlistOfferAccess,
      hasHostApproval: hasHostApprovedJoinRequest(participation),
    });
  }

  const amountMinor = pairHold?.requesterPriceInPaise ?? quotePriceInPaise({
    policy,
    cohortId,
    roster: rosterFromEvent(event),
  });
  if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
    throw new HttpsError(
      "invalid-argument",
      "Event price must be a positive integer."
    );
  }
  if (!event.organizerId) {
    throw new HttpsError("failed-precondition", "Event has no organizer.");
  }
  // Paid host-membership gates (members-only, early access) apply here as on
  // the free and website paths, through the same evaluator. The charge stays
  // at list price: member prices apply only in the membership's currency
  // (D-9 in the host memberships spec), and no membership bills through
  // Catch's Stripe today. Pair holds and accepted waitlist offers keep their
  // own access, as on the free path.
  if (!pairHold && !hasWaitlistOfferAccess) {
    const nowMillis = (deps.nowMillis ?? Date.now)();
    const readMembershipContext = deps.readMembershipContext ??
      readHostMembershipContext;
    const {admission} = evaluateHostMembershipContext(
      await readMembershipContext({
        db, organizerId: event.organizerId, uid, eventId, nowMillis,
      }),
      amountMinor,
      nowMillis,
      event
    );
    if (!admission.allowed) {
      throw new HttpsError("failed-precondition",
        hostMembershipRestrictionCopy[admission.reason]);
    }
  }
  const organizerRef = db.collection("organizers").doc(event.organizerId);
  const [organizerSnap] = await Promise.all([
    organizerRef.get(),
    deps.checkRateLimit?.(db, uid, "createStripeCheckoutSession", {
      maxRequests: 10, windowMs: 60 * 1000,
    }),
  ]);
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found", "Organizer not found.");
  }
  const hostUserId = organizerOwnerUserId(readRecord(organizerSnap,
    validateOrganizerDocument));
  if (!hostUserId) {
    throw new HttpsError(
      "failed-precondition",
      "This organizer has not claimed payouts yet."
    );
  }
  // The organizer's own Stripe Connect account, whoever on its team set it
  // up; the owner uid stays on the payment as the payout host of record.
  const {connection: stripeConnection} = await findOnboardedConnection(
    db,
    event.organizerId,
    "stripe",
    (deps.stripeMode ?? (() => stripeModeFromKey(stripeSecretKey.value())))()
  );
  if (!stripeConnection) {
    throw new HttpsError(
      "failed-precondition",
      "This host has not set up international payouts yet."
    );
  }
  const stripeAccountId = stripeConnection.accountId;
  if (
    !stripeAccountId ||
    stripeConnection.status !== "ready" ||
    !stripeConnection.onboarding.chargesEnabled ||
    !stripeConnection.onboarding.payoutsEnabled ||
    stripeConnection.onboarding.status !== "complete"
  ) {
    throw new HttpsError(
      "failed-precondition",
      "This host cannot accept international payments yet."
    );
  }

  const paymentRef = bookingPaymentRef(db);
  const applicationFeeAmount = stripeFeeAmountMinor(amountMinor);
  const inviteAttribution = await resolveInviteAttribution({
    db,
    eventId,
    inviteLinkId,
  });
  const session = await deps.stripe().createCheckoutSession({
    paymentId: paymentRef.id,
    eventId,
    organizerId: event.organizerId,
    userId: uid,
    hostUserId,
    stripeAccountId,
    eventTitle: checkoutEventTitle(event),
    amountMinor,
    currency,
    inviteVerified: policy.admission.inviteRequired === true &&
      (hasValidInvite === true || hasWaitlistOfferAccess === true),
    inviteLinkId: inviteAttribution?.inviteLinkId,
    inviteSource: inviteAttribution?.inviteSource,
    ...(pairHold && crossPathsPairHoldId ? {crossPathsPairHoldId} : {}),
    applicationFeeAmount,
    successUrl: successUrlForSession(eventId),
    cancelUrl: stripeCheckoutCancelUrlValue(),
  });
  if (session.url === null) {
    throw new HttpsError(
      "internal",
      "Stripe did not return a checkout URL."
    );
  }

  await paymentRef.set({
    purpose: BOOKING_PAYMENT_PURPOSE,
    userId: uid,
    orderId: session.id,
    paymentId: paymentRef.id,
    eventId,
    amount: amountMinor,
    amountMinor,
    currency,
    provider: "stripe",
    providerPaymentId: session.paymentIntentId,
    checkoutSessionId: session.id,
    hostUserId,
    stripeAccountId,
    applicationFeeAmount,
    status: "pending",
    ...(pairHold && crossPathsPairHoldId ? {crossPathsPairHoldId} : {}),
    signUpFailed: false,
    ...(inviteAttribution?.inviteLinkId ?
      {inviteLinkId: inviteAttribution.inviteLinkId} :
      {}),
    ...(inviteAttribution?.inviteSource ?
      {inviteSource: inviteAttribution.inviteSource} :
      {}),
    createdAt: deps.serverTimestamp(),
  });

  return {
    sessionId: session.id,
    paymentId: paymentRef.id,
    amountMinor,
    currency,
    checkoutUrl: session.url,
    provider: "stripe",
  };
}

function checkoutEventTitle(event: EventDocument): string {
  const kind = event.eventFormat?.activityKind ?? "event";
  return `${BRAND.name} ${kind} at ${event.meetingPoint}`;
}

function successUrlForSession(eventId: string): string {
  const configured = stripeCheckoutSuccessUrlValue();
  if (configured.includes("{CHECKOUT_SESSION_ID}")) return configured;
  const separator = configured.includes("?") ? "&" : "?";
  return `${configured}${separator}` +
    `eventId=${encodeURIComponent(eventId)}` +
    "&session_id={CHECKOUT_SESSION_ID}";
}

function normalizeStripeCheckoutPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: [
      "eventId",
      "inviteCode",
      "inviteLinkId",
      "crossPathsPairHoldId",
    ],
  });
}
