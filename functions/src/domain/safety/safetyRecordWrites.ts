import type {
  BlockDocument,
  ModerationFlagDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {blockDocId} from "./blocking";

// Safety-owned writes for the contexts where a guest meets another one: an
// event room blocks and flags inside its own message transaction.

/**
 * Reads whether one person already blocked another. The returned step stages
 * the block unless it exists.
 */
export async function prepareUserBlock(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  blockerUserId: string,
  blockedUserId: string
): Promise<(details: Pick<BlockDocument, "createdAt" | "source">) => void> {
  const ref = db.collection("blocks")
    .doc(blockDocId(blockerUserId, blockedUserId));
  const existing = await tx.get(ref);
  return (details) => {
    if (existing.exists) return;
    tx.create(ref, {blockerUserId, blockedUserId,
      ...details} satisfies BlockDocument);
  };
}

/** Stages one automatic moderation flag for staff review. */
export function stageModerationFlag(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  flag: ModerationFlagDocument
): void {
  tx.create(db.collection("moderationFlags").doc(), flag);
}
