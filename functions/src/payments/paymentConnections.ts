import type {PaymentProviderId} from "./providerPort";

/**
 * organizerPaymentConnections holds every provider's organizer accounts:
 * Razorpay OAuth connections in India, Khalti and eSewa keys in Nepal. Code
 * that serves one provider reads that provider's connections through this
 * query, so it never picks up, refreshes or signs with another provider's
 * account.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} filter The organizer, provider, mode and status.
 * @return {FirebaseFirestore.Query} The query, without a limit.
 */
export function paymentConnectionsQuery(db: FirebaseFirestore.Firestore,
  filter: {organizerId: string; provider: PaymentProviderId;
    mode: "test" | "live"; status?: "ready"}): FirebaseFirestore.Query {
  let query = db.collection("organizerPaymentConnections")
    .where("organizerId", "==", filter.organizerId);
  if (filter.status) query = query.where("status", "==", filter.status);
  return query.where("mode", "==", filter.mode)
    .where("provider", "==", filter.provider);
}
