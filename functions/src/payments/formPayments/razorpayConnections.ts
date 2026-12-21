import {paymentConnectionsQuery} from "../paymentConnections";

/**
 * organizerPaymentConnections holds every provider's organizer accounts:
 * Razorpay OAuth connections today, Khalti and eSewa keys next (#2714).
 * Razorpay-only code reads connections through these, so it never picks up,
 * refreshes or signs with another provider's account.
 */
export const RAZORPAY_CONNECTION_PROVIDER = "razorpay";

/**
 * @param {unknown} connection A connection document's data.
 * @return {boolean} Whether it is a Razorpay connection.
 */
export function isRazorpayConnection(connection: unknown): boolean {
  return typeof connection === "object" && connection !== null &&
    (connection as {provider?: unknown}).provider ===
      RAZORPAY_CONNECTION_PROVIDER;
}

/**
 * An organizer's Razorpay connections in one mode, optionally in one status.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} filter The organizer, mode and status.
 * @return {FirebaseFirestore.Query} The query, without a limit.
 */
export function razorpayConnectionsQuery(db: FirebaseFirestore.Firestore,
  filter: {organizerId: string; mode: "test" | "live";
    status?: "ready"}): FirebaseFirestore.Query {
  return paymentConnectionsQuery(db, {...filter,
    provider: RAZORPAY_CONNECTION_PROVIDER});
}
