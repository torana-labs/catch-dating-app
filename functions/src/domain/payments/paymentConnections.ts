import type {PaymentProviderId} from "./providerPort";
import type {OrganizerPaymentConnectionDocument} from
  "../../platform/generated/firestoreAdminTypes";

/** How an organizer's account was connected (the document's `connection`). */
export type PaymentConnectionKind =
  OrganizerPaymentConnectionDocument["connection"];

/**
 * organizerPaymentConnections holds every provider's organizer accounts:
 * Razorpay OAuth connections and Route linked accounts in India, Stripe
 * Connect accounts, and Khalti and eSewa keys in Nepal. Code that serves one
 * provider and one kind of connection reads them through this query, so it
 * never picks up, refreshes or signs with another account; a Razorpay Route
 * linked account is never taken for an OAuth merchant.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} filter The organizer, provider, connection kind, mode and
 *     status.
 * @return {FirebaseFirestore.Query} The query, without a limit.
 */
export function paymentConnectionsQuery(db: FirebaseFirestore.Firestore,
  filter: {organizerId: string; provider: PaymentProviderId;
    connection: PaymentConnectionKind; mode: "test" | "live";
    status?: "ready"}): FirebaseFirestore.Query {
  let query = db.collection("organizerPaymentConnections")
    .where("organizerId", "==", filter.organizerId);
  if (filter.status) query = query.where("status", "==", filter.status);
  return query.where("mode", "==", filter.mode)
    .where("provider", "==", filter.provider)
    .where("connection", "==", filter.connection);
}
