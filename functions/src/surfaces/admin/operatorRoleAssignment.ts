import {Timestamp} from "firebase-admin/firestore";

/**
 * Stages the role assignment the reviewed WhatsApp operator setup gives its
 * operator, inside the setup's own transaction. An operator who is also the
 * recipient already has an assignment, which keeps its other fields.
 */
export function stageOperatorRoleAssignment(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: {uid: string; existing: boolean; atMillis: number}
): void {
  const {uid} = params;
  const ref = db.collection("adminRoleAssignments").doc(uid);
  const updatedAt = Timestamp.fromMillis(params.atMillis);
  if (params.existing) {
    tx.update(ref, {roles: ["admin", "adminOwner"], updatedAt,
      updatedByUid: uid});
    return;
  }
  tx.create(ref, {targetUid: uid, email: null,
    displayName: null, disabled: false, roles: ["adminOwner"],
    status: "active", updatedAt, updatedByUid: uid});
}
