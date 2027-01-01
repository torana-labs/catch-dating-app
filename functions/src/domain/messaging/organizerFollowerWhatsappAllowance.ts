import type {
  OrganizerCampaignRecipientDocument,
  OrganizerPostDeliveryOperationDocument,
} from "../../platform/generated/firestoreAdminTypes";

/**
 * How often an organizer may message a follower on WhatsApp. The follow
 * sheet promises it (website organizerPage followSheet), so it holds over
 * every follower message, whatever it is about. An update past it still goes
 * out in the app.
 *
 * It is held twice. An organizer's update joins WhatsApp only while fewer
 * than the limit did in the window, which is the number the host sees. And
 * the transaction that claims each send counts what that follower got, so
 * nothing else can go past it, two sends at once included.
 */
export const followerWhatsappLimit = {messages: 4, days: 30} as const;

const dayMillis = 24 * 60 * 60 * 1000;
const windowMillis = followerWhatsappLimit.days * dayMillis;
/** A message may be written down this long before it is sent. */
const sendDelayMillis = 7 * dayMillis;

type Operation = OrganizerPostDeliveryOperationDocument;
type Recipient = OrganizerCampaignRecipientDocument;
type Read = {
  query: (query: FirebaseFirestore.Query) =>
    Promise<FirebaseFirestore.QuerySnapshot>;
  doc: (ref: FirebaseFirestore.DocumentReference) =>
    Promise<FirebaseFirestore.DocumentSnapshot>;
};

export interface FollowerWhatsappAllowance {
  left: number;
  /** When the next update can use WhatsApp, or null when one can now. */
  nextAtMillis: number | null;
}

/** Whether an update reached, or may still reach, a follower on WhatsApp. */
function usedWhatsapp(operation: Operation | undefined): boolean {
  const leg = operation?.whatsapp;
  return !!leg && (leg.status !== "completed" ||
    leg.queuedCount > leg.suppressedCount + leg.failedCount);
}

/** What the organizer has left, from its posts since followerPostsSince. */
export async function followerWhatsappAllowance(
  db: FirebaseFirestore.Firestore, read: Pick<Read, "doc">,
  posts: readonly FirebaseFirestore.DocumentSnapshot[], nowMillis: number,
): Promise<FollowerWhatsappAllowance> {
  const sent = (await Promise.all(posts.map(async (post) => {
    const at = (post.data()?.createdAt as FirebaseFirestore.Timestamp)
      .toMillis();
    return at > nowMillis - windowMillis && usedWhatsapp((await read.doc(
      db.collection("organizerPostDeliveryOperations").doc(post.id)))
      .data() as Operation | undefined) ? at : null;
  }))).filter((at) => at !== null).sort((a, b) => a - b);
  const left = Math.max(0, followerWhatsappLimit.messages - sent.length);
  return {left, nextAtMillis: left > 0 ? null :
    sent[sent.length - followerWhatsappLimit.messages] + windowMillis};
}

/** How far back an organizer's posts are read for both limits. */
export const followerPostsSince = (nowMillis: number) =>
  nowMillis - windowMillis;

/**
 * Whether this follower already got the limit from this organizer. A message
 * being sent, or one whose answer was lost, counts: it may have arrived. Read
 * inside the transaction that claims the send, so of two at once the second
 * sees the first.
 */
export async function followerReachedWhatsappLimit(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  organizerId: string;
  followerUid: string;
  /** The message being decided, which doesn't count against itself. */
  recipientId: string;
  now: FirebaseFirestore.Timestamp;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
}): Promise<boolean> {
  const since = params.now.toMillis() - windowMillis;
  const rows = await params.tx.get(
    params.db.collection("organizerCampaignRecipients")
      .where("organizerId", "==", params.organizerId)
      .where("followerRecipient.uid", "==", params.followerUid)
      .where("createdAt", ">",
        params.timestampFromMillis(since - sendDelayMillis)));
  return rows.docs.filter((row) => {
    const recipient = row.data() as Recipient;
    return row.id !== params.recipientId &&
      !["pending", "suppressed", "failed"].includes(recipient.status) &&
      (recipient.acceptedAt ?? recipient.updatedAt).toMillis() > since;
  }).length >= followerWhatsappLimit.messages;
}
