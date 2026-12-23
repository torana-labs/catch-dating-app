import {Timestamp} from "firebase-admin/firestore";

const intents = (db: FirebaseFirestore.Firestore) =>
  db.collection("salesInboundIntents");

/** Records one paid lead as an enquiry; a redelivered lead changes nothing. */
export async function recordInboundIntent(
  db: FirebaseFirestore.Firestore,
  intent: {intentId: string}
): Promise<void> {
  try {
    await intents(db).doc(intent.intentId).create(intent);
  } catch (error) {
    if ((error as {code?: unknown}).code !== 6) throw error;
  }
}

/**
 * Reads the enquiry a listing came from. The returned step links it to the
 * published organizer when staff have not identified it yet.
 */
export async function prepareInboundIntentLink(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  intentId: string
): Promise<{
  intent: FirebaseFirestore.DocumentData | undefined;
  link: (params: {organizerId: string; linkedBy: string;
    linkRequestId: string; at: Date}) => void;
}> {
  const ref = intents(db).doc(intentId);
  const intent = (await tx.get(ref)).data();
  return {intent, link: (params) => {
    if (intent?.status !== "needs_identity_review") return;
    const at = Timestamp.fromDate(params.at);
    tx.update(ref, {revision: Number(intent.revision) + 1, status: "linked",
      organizerId: params.organizerId, linkedAt: at,
      linkedBy: params.linkedBy, linkRequestId: params.linkRequestId,
      updatedAt: at});
  }};
}
