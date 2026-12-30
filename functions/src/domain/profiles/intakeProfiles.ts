import type {ParticipantIntakeProfileDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateParticipantIntakeProfileDocument} from
  "../../platform/generated/validators/participantIntakeProfileDocument";

/**
 * Reads a guest's private intake profile so a submitted form can keep the
 * answers they chose to reuse. The returned step stages the merged profile;
 * a deleted account keeps nothing.
 */
export async function prepareReusableIntakeFields(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: {
    uid: string;
    fields: ParticipantIntakeProfileDocument["fields"];
    now: FirebaseFirestore.Timestamp;
  }
): Promise<() => void> {
  const {uid, fields, now} = params;
  const ref = db.collection("participantIntakeProfiles").doc(uid);
  const [snap, deleted] = await Promise.all([
    tx.get(ref),
    tx.get(db.collection("deletedUsers").doc(uid)),
  ]);
  if (deleted.exists) return () => undefined;
  const previous = readRecordIfAny(snap,
    validateParticipantIntakeProfileDocument);
  const byId = new Map((previous?.fields ?? []).map((field) =>
    [field.canonicalFieldId, field]));
  for (const field of fields) byId.set(field.canonicalFieldId, field);
  const updated: ParticipantIntakeProfileDocument = {
    fields: [...byId.values()].sort((left, right) =>
      left.canonicalFieldId.localeCompare(right.canonicalFieldId)),
    revision: (previous?.revision ?? 0) + 1,
    createdAt: previous?.createdAt ?? now,
    updatedAt: now,
  };
  return () => {
    tx.set(ref, updated);
  };
}
