import {collections, readProgram} from "./membershipStore";

/**
 * Members of one organizer whose payment account keeps charging them, on any
 * connected account. Prepaid members pay period by period, so nothing is
 * charged once no renewal can be bought.
 */
export async function countOrganizerChargedMembers(
  db: FirebaseFirestore.Firestore, organizerId: string): Promise<number> {
  return (await db.collection(collections.memberships)
    .where("organizerId", "==", organizerId)
    .where("billing", "==", "subscription")
    .where("cancelAtPeriodEnd", "==", false)
    // A paused member can start paying again on their own.
    .where("status", "in", ["active", "trialing", "past_due", "paused"])
    .count().get()).data().count;
}

/** Turns the membership program off: nobody can join or renew. */
export async function prepareStopMembershipSales(
  db: FirebaseFirestore.Firestore, tx: FirebaseFirestore.Transaction,
  organizerId: string, nowMillis: number): Promise<() => void> {
  const program = await readProgram(db, tx, organizerId);
  if (program?.state !== "enabled") return () => undefined;
  return () => {
    tx.update(db.collection(collections.programs).doc(organizerId), {
      state: "disabled", revision: program.revision + 1,
      updatedAtMillis: nowMillis});
  };
}
