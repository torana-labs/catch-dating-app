import type {CrossPathsPairHoldDocument} from
  "../../platform/generated/firestoreAdminTypes";

/*
 * What a booking through a Cross Paths pair hold needs from connections,
 * which owns the invitation, the hold and the pair's conversation.
 */

/** The pair's plan, read and checked; confirm writes it with the booking. */
export interface PairPlan {
  confirm: (booking: {
    now: FirebaseFirestore.Timestamp;
    paymentId: string | null;
    planExpiresAt: FirebaseFirestore.Timestamp;
  }) => void;
}

/** Checks the hold's invitation and plan in the booking's transaction. */
export type PreparePairPlan = (params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  eventId: string;
  holdId: string;
  hold: CrossPathsPairHoldDocument;
}) => Promise<PairPlan>;

/** Reads a hold its requester may still book with, or rejects. */
export type RequireActivePairHold = (params: {
  db: FirebaseFirestore.Firestore;
  holdId: string;
  eventId: string;
  requesterUid: string;
}) => Promise<CrossPathsPairHoldDocument>;
