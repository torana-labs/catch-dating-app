import {bookingPaymentRef, bookingPayments} from "../payments/bookingPayments";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {Request} from "firebase-functions/v2/https";
import type {Response} from "express";
import type {PreparePairPlan} from "./pairPlan";
import {signUpUserForEvent} from "./signUpUserForEvent";
import {eventParticipationId} from "../../platform/access/relationshipDocuments";
import {hasHostApprovedJoinRequest} from "../events/eventPolicy";
import {
  InviteAttribution,
} from "../events/inviteLinks";
import {
  createStripeClient,
  normalizeStripeAccount,
  StripeCheckoutSessionSnapshot,
  StripeClient,
  verifyStripeWebhookSignature,
} from "../payments/stripe";
import {NativePaidBooking, stageRejectedNativeBooking} from "../payments/nativeBooking";
import {
  syncStripeConnectionByAccountId,
} from "../payments/stripeHostAccounts";

export interface StripeWebhookDeps {
  firestore: () => FirebaseFirestore.Firestore;
  stripe: () => StripeClient;
  serverTimestamp: () => unknown;
  signUpForEvent: typeof signUpUserForEvent;
  /**
   * Reconciles a session that names a guest payment ledger (public event,
   * offer or form) and says whether it was one. Forms owns it.
   */
  ledgerEvent: (input: {
    db: FirebaseFirestore.Firestore;
    eventId: string;
    eventType: string;
    object: unknown;
  }) => Promise<boolean>;
  /** Confirms the pair's plan with the booking it paid for. Connections. */
  preparePairPlan: PreparePairPlan;
  /** Releases the pair hold a rejected booking paid for. Connections. */
  releasePairHold: (input: {
    db: FirebaseFirestore.Firestore;
    holdId: string;
    reason: "payment_failed";
  }) => Promise<unknown>;
}

/** Everything bookings and payments own. */
export const stripeWebhookBookingDeps:
Omit<StripeWebhookDeps,
  "ledgerEvent" | "preparePairPlan" | "releasePairHold"> = {
    firestore: () => admin.firestore(),
    stripe: createStripeClient,
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    signUpForEvent: signUpUserForEvent,
  };

export async function stripeWebhookHandler(
  payload: Buffer,
  signatureHeader: string | undefined,
  secret: string,
  deps: StripeWebhookDeps
): Promise<void> {
  if (!verifyStripeWebhookSignature({
    payload,
    signatureHeader,
    secret,
  })) {
    throw new Error("Invalid Stripe webhook signature.");
  }

  const event = parseStripeEvent(payload);
  const db = deps.firestore();
  if (event.data === null) {
    await handleThinEvent(db, event, deps);
    return;
  }
  // A session that names a guest payment ledger is reconciled by that
  // payment's own execution; only booking sessions take the legacy path.
  if (await deps.ledgerEvent({db,
    eventId: event.id, eventType: event.type, object: event.data.object})) {
    return;
  }
  if (
    event.type === "checkout.session.completed" ||
    event.type === "checkout.session.async_payment_succeeded"
  ) {
    const sessionId = objectId(event.data.object);
    const session = await deps.stripe().retrieveCheckoutSession(sessionId);
    await fulfillStripeCheckoutSession({db, session, deps});
    return;
  }

  if (
    event.type === "checkout.session.async_payment_failed" ||
    event.type === "checkout.session.expired"
  ) {
    const sessionId = objectId(event.data.object);
    await markStripeCheckoutFailed({
      db,
      sessionId,
      serverTimestamp: deps.serverTimestamp(),
    });
    return;
  }

  if (event.type.startsWith("account.")) {
    const account = normalizeStripeAccount(event.data.object);
    await syncStripeConnectionByAccountId({
      db,
      stripeAccountId: account.id,
      account,
      serverTimestamp: deps.serverTimestamp(),
      lastProviderEventId: event.id,
    });
  }
}

/** A v2 event names what changed without its contents, so they are read. */
async function handleThinEvent(db: FirebaseFirestore.Firestore,
  event: StripeWebhookEvent, deps: StripeWebhookDeps): Promise<void> {
  if (event.related?.type !== "v2.core.account") return;
  const account = await deps.stripe()
    .retrieveConnectedAccount(event.related.id);
  await syncStripeConnectionByAccountId({
    db,
    stripeAccountId: account.id,
    account,
    serverTimestamp: deps.serverTimestamp(),
    lastProviderEventId: event.id,
  });
}

async function fulfillStripeCheckoutSession({
  db,
  session,
  deps,
}: {
  db: FirebaseFirestore.Firestore;
  session: StripeCheckoutSessionSnapshot;
  deps: StripeWebhookDeps;
}) {
  if (session.paymentStatus !== "paid") return;
  const metadata = session.metadata;
  const paymentId = requiredMetadata(metadata, "paymentId");
  const eventId = requiredMetadata(metadata, "eventId");
  const userId = requiredMetadata(metadata, "userId");
  const amountMinor = Number(requiredMetadata(metadata, "amountMinor"));
  const currency = requiredMetadata(metadata, "currency").toUpperCase();
  const inviteAttribution = inviteAttributionFromMetadata(metadata);
  const crossPathsPairHoldId = optionalMetadata(
    metadata,
    "crossPathsPairHoldId"
  );
  const paymentIntentId = session.paymentIntentId;
  if (!Number.isInteger(amountMinor) || amountMinor <= 0) {
    throw new Error("Stripe Checkout Session amount metadata is invalid.");
  }
  if (session.amountTotal !== amountMinor || session.currency !== currency) {
    throw new Error("Stripe Checkout Session amount or currency mismatch.");
  }

  const paymentRef = bookingPaymentRef(db, paymentId);
  const paymentSnap = await paymentRef.get();
  const existingStatus = paymentSnap.exists ?
    paymentSnap.data()?.status :
    null;
  if (["completed", "refunded", "refundFailed"].includes(existingStatus)) {
    return;
  }

  const original = paymentSnap.data();
  const paidBooking: NativePaidBooking = {
    orderId: session.id, paymentId, eventId, userId, amount: amountMinor,
    amountMinor, currency, provider: "stripe",
    providerPaymentId: paymentIntentId, checkoutSessionId: session.id,
    ...(original?.stripeAccountId ?
      {stripeAccountId: original.stripeAccountId} : {}),
    ...(original?.applicationFeeAmount != null ?
      {applicationFeeAmount: original.applicationFeeAmount} : {}),
    ...(crossPathsPairHoldId ? {crossPathsPairHoldId} : {}),
    ...(inviteAttribution?.inviteLinkId ?
      {inviteLinkId: inviteAttribution.inviteLinkId} : {}),
    ...(inviteAttribution?.inviteSource ?
      {inviteSource: inviteAttribution.inviteSource} : {}),
  };
  try {
    const participationSnap = await db
      .collection("eventBookings")
      .doc(eventParticipationId(eventId, userId))
      .get();
    const hasHostApproval =
      hasHostApprovedJoinRequest(participationSnap.data());
    await deps.signUpForEvent(db, eventId, userId, paymentId, {
      paidBooking,
      hasValidInvite: metadata.inviteVerified === "true",
      ...(hasHostApproval ? {hasHostApproval} : {}),
      ...(inviteAttribution ? {inviteAttribution} : {}),
      ...(crossPathsPairHoldId ? {crossPathsPairHoldId,
        preparePairPlan: deps.preparePairPlan} : {}),
    });
  } catch (signUpError) {
    const outcome = await stageRejectedNativeBooking({db,
      booking: paidBooking});
    if (outcome === "admitted") return;
    if (crossPathsPairHoldId) {
      await deps.releasePairHold({
        db,
        holdId: crossPathsPairHoldId,
        reason: "payment_failed",
      });
    }
    throw signUpError;
  }
}

function inviteAttributionFromMetadata(
  metadata: Record<string, string>
): InviteAttribution | null {
  const inviteLinkId = optionalMetadata(metadata, "inviteLinkId");
  if (!inviteLinkId) return null;
  return {
    inviteLinkId,
    inviteSource: optionalMetadata(metadata, "inviteSource"),
  };
}

async function markStripeCheckoutFailed({
  db,
  sessionId,
  serverTimestamp,
}: {
  db: FirebaseFirestore.Firestore;
  sessionId: string;
  serverTimestamp: unknown;
}) {
  const snap = await bookingPayments(db)
    .where("checkoutSessionId", "==", sessionId)
    .limit(1)
    .get();
  if (snap.empty) return;
  const ref = snap.docs[0].ref;
  await db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).data();
    // A delayed failure cannot undo captured money, admission or a refund.
    if (current?.status !== "pending" ||
        current.checkoutSessionId !== sessionId ||
        current.provider && current.provider !== "stripe") return;
    tx.set(ref, {status: "failed", updatedAt: serverTimestamp}, {merge: true});
  });
}

interface StripeWebhookEvent {
  id: string;
  type: string;
  /** Null for a v2 event, which names its object in [related] instead. */
  data: {object: unknown} | null;
  related: {id: string; type: string} | null;
}

function parseStripeEvent(payload: Buffer): StripeWebhookEvent {
  const parsed = JSON.parse(payload.toString("utf8")) as unknown;
  if (parsed === null || typeof parsed !== "object") {
    throw new Error("Stripe webhook event was malformed.");
  }
  const event = parsed as Record<string, unknown>;
  const related = event.related_object as
    {id?: unknown; type?: unknown} | null | undefined;
  const thin = event.object === "v2.core.event";
  if (
    typeof event.id !== "string" ||
    typeof event.type !== "string" ||
    !thin && (event.data === null || typeof event.data !== "object")
  ) {
    throw new Error("Stripe webhook event was malformed.");
  }
  return {
    id: event.id,
    type: event.type,
    data: thin ? null : event.data as {object: unknown},
    related: typeof related?.id === "string" &&
      typeof related.type === "string" ?
      {id: related.id, type: related.type} : null,
  };
}

function objectId(object: unknown): string {
  if (object === null || typeof object !== "object") {
    throw new Error("Stripe webhook object was malformed.");
  }
  const id = (object as Record<string, unknown>).id;
  if (typeof id !== "string" || id.length === 0) {
    throw new Error("Stripe webhook object id was missing.");
  }
  return id;
}

function requiredMetadata(
  metadata: Record<string, string>,
  key: string
): string {
  const value = metadata[key];
  if (typeof value !== "string" || value.length === 0) {
    throw new Error(`Stripe Checkout Session missing ${key} metadata.`);
  }
  return value;
}

function optionalMetadata(
  metadata: Record<string, string>,
  key: string
): string | null {
  const value = metadata[key];
  if (typeof value !== "string" || value.length === 0) return null;
  return value;
}

/**
 * The deployed Stripe webhook: verifies the raw body, then handles it.
 * @param {Request} request HTTP request with its raw body.
 * @param {Response} response HTTP response.
 * @param {string} secret Webhook signing secret.
 * @param {StripeWebhookDeps} deps Dependencies.
 */
export async function serveStripeWebhook(
  request: Request,
  response: Response,
  secret: string,
  deps: StripeWebhookDeps
): Promise<void> {
  const rawBody = (request as {rawBody?: Buffer}).rawBody;
  if (!rawBody) {
    response.status(400).send("Missing raw Stripe webhook body.");
    return;
  }
  try {
    await stripeWebhookHandler(
      rawBody,
      request.header("stripe-signature"),
      secret,
      deps
    );
    response.status(200).send("ok");
  } catch (error) {
    logger.error("Stripe webhook failed", error);
    response.status(400).send("Stripe webhook failed.");
  }
}
