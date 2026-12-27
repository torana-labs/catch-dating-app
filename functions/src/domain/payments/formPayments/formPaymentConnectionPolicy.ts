import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerPaymentConnectionDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {khaltiCollectionReady} from "../khalti/khaltiCollection";
import {stripeCollectionReady} from "../stripe/stripeCollection";

export function requireReadyFormPaymentConnection(
  connection: OrganizerPaymentConnectionDocument | null,
  organizerId: string,
  nowMillis: number,
): OrganizerPaymentConnectionDocument {
  if (!Number.isSafeInteger(nowMillis) || nowMillis < 0 ||
      !connection || connection.organizerId !== organizerId ||
      connection.provider !== "razorpay" || connection.status !== "ready" ||
      !connection.accountId || !connection.publicToken ||
      !connection.publicToken.startsWith(`rzp_${connection.mode}_oauth_`) ||
      !connection.secretVersionResource || !connection.webhookId ||
      !connection.webhookUrl || !connection.webhookVerifiedAt ||
      !connection.tokenExpiresAt ||
      connection.tokenExpiresAt.toMillis() <= nowMillis ||
      connection.disconnectedAt !== null || connection.lastErrorCode !== null) {
    throw new HttpsError("failed-precondition",
      "Connect Razorpay and verify its payment webhook before enabling fees.");
  }
  return connection;
}

/**
 * A Nepal-route fee is paid into the organizer's one ready Khalti account,
 * so the fee names no connection of its own.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The fee's connection, the organizer and the mode.
 * @return {Promise<void>} Resolves when a fee may be enabled.
 */
export async function requireReadyFormKhaltiCollection(
  db: FirebaseFirestore.Firestore,
  input: {connectionId: string | null; organizerId: string;
    mode: "test" | "live"},
): Promise<void> {
  if (input.connectionId !== null ||
      !await khaltiCollectionReady(db, {organizerId: input.organizerId,
        mode: input.mode})) {
    throw new HttpsError("failed-precondition",
      "Connect Khalti before enabling fees.");
  }
}

/**
 * A Stripe form fee names no connection: it is paid through the organizer's
 * one Stripe account in the route's mode and market, which must be ready.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The fee's connection, the organizer and the route.
 * @return {Promise<void>} Resolves when a fee can be collected.
 */
export async function requireReadyFormStripeCollection(
  db: FirebaseFirestore.Firestore,
  input: {connectionId: string | null; organizerId: string;
    mode: "test" | "live"; market: {currency: string; merchantCountry: string}},
): Promise<void> {
  if (input.connectionId !== null ||
      !await stripeCollectionReady(db, {organizerId: input.organizerId,
        mode: input.mode, market: input.market})) {
    throw new HttpsError("failed-precondition",
      "Finish Stripe setup before enabling fees.");
  }
}
