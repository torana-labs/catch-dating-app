import type {MatchDocument} from
  "../../platform/generated/firestoreAdminTypes";

/** Stages the conversation a guest opens with one of an organizer's hosts. */
export function stageOrganizerInquiry(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  matchId: string,
  params: {
    user1Id: string;
    user2Id: string;
    organizerId: string;
    eventId: string | null;
    now: FirebaseFirestore.FieldValue;
  }
): void {
  const {user1Id, user2Id} = params;
  const match: MatchDocument = {
    user1Id,
    user2Id,
    participantIds: [user1Id, user2Id],
    eventIds: params.eventId ? [params.eventId] : [],
    createdAt: params.now as unknown as FirebaseFirestore.Timestamp,
    lastMessageAt: null,
    lastMessagePreview: null,
    lastMessageSenderId: null,
    unreadCounts: {[user1Id]: 0, [user2Id]: 0},
    status: "active",
    blockedBy: null,
    blockedAt: null,
    conversationType: "organizerHostInquiry",
    organizerId: params.organizerId,
  };
  tx.create(db.collection("matches").doc(matchId), match);
}
