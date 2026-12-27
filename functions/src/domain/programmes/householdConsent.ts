import type {ProgramHouseholdDocument} from
  "../../platform/generated/firestoreAdminTypes";

/**
 * Records a household's WhatsApp STOP as its messaging decline, so future
 * sends suppress at claim time. A STOP that answers a campaign is recorded
 * again even when the household had already declined; the programme inbox
 * leaves an existing decline as it is.
 */
export async function recordHouseholdStop(
  db: FirebaseFirestore.Firestore,
  householdId: string,
  now: FirebaseFirestore.Timestamp,
  options: {keepExistingDecline: boolean}
): Promise<void> {
  const ref = db.collection("programHouseholds").doc(householdId);
  await db.runTransaction(async (tx) => {
    const household = (await tx.get(ref)).data() as
      ProgramHouseholdDocument | undefined;
    if (!household || (options.keepExistingDecline &&
        household.messagingConsent?.granted === false)) return;
    tx.update(ref, {
      messagingConsent: {granted: false, grantedAt: now,
        source: "whatsappStop"},
      updatedAt: now,
      revision: (household.revision ?? 0) + 1,
    });
  });
}
