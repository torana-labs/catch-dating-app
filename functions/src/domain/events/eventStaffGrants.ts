import type {EventStaffGrantDocument} from
  "../../shared/generated/firestoreAdminTypes";
import {eventStaffGrantId} from "../../shared/eventOperatorAuthority";
import {stageEventAccessGrant} from "../access/eventAccessGrants";

/**
 * Saves one person's staff record for an event, with the access grant that
 * puts it in force for rules the moment it commits (#2474).
 */
export function stageEventStaffGrant(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  staff: EventStaffGrantDocument,
  updatedAt: FirebaseFirestore.Timestamp
): void {
  tx.set(db.collection("eventStaffGrants")
    .doc(eventStaffGrantId(staff.eventId, staff.uid)), staff);
  stageEventAccessGrant(tx, db, staff, updatedAt);
}
