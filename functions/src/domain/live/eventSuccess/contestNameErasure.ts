import {Timestamp} from "firebase-admin/firestore";
import type {EventContestDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {DELETED_GUEST_LABEL} from "../../safety/accountDeletionEventData";
import {contestBoardRef, personEntryId} from "./contestStore";

/**
 * Takes the account's name off the matches it played alone. The entry keeps
 * its place and results, so the bracket still adds up. This must run before
 * the account's bookings are unlinked, because they lead to its entries.
 */
export async function removeNameFromContests(
  db: FirebaseFirestore.Firestore, uid: string
): Promise<void> {
  const attendees = await db.collection("eventAttendees")
    .where("linkedUid", "==", uid).get();
  const byEvent = new Map<string, string[]>();
  for (const doc of attendees.docs) {
    const {eventId, partySize} = doc.data();
    if (typeof eventId !== "string" || eventId.length === 0) continue;
    byEvent.set(eventId, [...byEvent.get(eventId) ?? [],
      ...Array.from({length: partySize ?? 1}, (_, seat) =>
        personEntryId(doc.id, seat))]);
  }
  for (const [eventId, ids] of byEvent) {
    const boardRef = contestBoardRef(db, eventId);
    await db.runTransaction(async (tx) => {
      const [board, ...entries] = await Promise.all([boardRef,
        ...ids.map((id) => db.collection("eventEntries").doc(id)),
      ].map((ref) => tx.get(ref)));
      const now = Timestamp.now();
      for (const entry of entries) {
        if (entry.exists) {
          tx.update(entry.ref, {name: DELETED_GUEST_LABEL, updatedAt: now});
        }
      }
      const saved = board.data()?.entries as
        EventContestDocument["entries"] | undefined;
      if (!saved?.some(({entryId}) => ids.includes(entryId))) return;
      tx.update(boardRef, {
        entries: saved.map((entry) => ids.includes(entry.entryId) ?
          {...entry, name: DELETED_GUEST_LABEL} : entry),
        revision: board.data()!.revision + 1,
        updatedAt: now,
      });
    });
  }
}
