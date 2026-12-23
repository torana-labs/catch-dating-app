/**
 * Saves an event's resolved setup choices and payment terms at their next
 * revision, for the setup screen and for offer settings.
 */
export function stageEventSetupPreferences(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: {
    organizerId: string;
    eventId: string;
    revision: number;
    preferences: unknown;
    paymentTerms: unknown;
    updatedByUid: string;
    updatedAt: unknown;
  }
): void {
  tx.set(db.collection("eventSetupPreferences").doc(params.eventId),
    {organizerId: params.organizerId, eventId: params.eventId,
      revision: params.revision, preferences: params.preferences,
      paymentTerms: params.paymentTerms, updatedByUid: params.updatedByUid,
      updatedAt: params.updatedAt});
}
