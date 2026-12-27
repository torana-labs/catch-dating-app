import {paymentConnectionsQuery} from "../paymentConnections";

/**
 * organizerPaymentConnections holds every provider's organizer accounts.
 * Razorpay OAuth code reads connections through these, so it never picks up,
 * refreshes or signs with another provider's account or with a Razorpay
 * Route linked account (provider razorpay, connection linkedAccount).
 */
export const RAZORPAY_CONNECTION_PROVIDER = "razorpay";
export const RAZORPAY_OAUTH_CONNECTION = "oauth";

/**
 * @param {unknown} connection A connection document's data.
 * @return {boolean} Whether it is a Razorpay OAuth connection.
 */
export function isRazorpayConnection(connection: unknown): boolean {
  if (typeof connection !== "object" || connection === null) return false;
  const value = connection as {provider?: unknown; connection?: unknown};
  return value.provider === RAZORPAY_CONNECTION_PROVIDER &&
    value.connection === RAZORPAY_OAUTH_CONNECTION;
}

/**
 * An organizer's Razorpay OAuth connections in one mode, optionally in one
 * status.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} filter The organizer, mode and status.
 * @return {FirebaseFirestore.Query} The query, without a limit.
 */
export function razorpayConnectionsQuery(db: FirebaseFirestore.Firestore,
  filter: {organizerId: string; mode: "test" | "live";
    status?: "ready"}): FirebaseFirestore.Query {
  return paymentConnectionsQuery(db, {...filter,
    provider: RAZORPAY_CONNECTION_PROVIDER,
    connection: RAZORPAY_OAUTH_CONNECTION});
}
