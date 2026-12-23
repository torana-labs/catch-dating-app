import {supplyIntakeCollections} from "../../operations/supplyIntake/worker";

/** Marks an organizer's own page import as applied to its workspace. */
export function stageTryItImportApplied(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: {
    requestId: string;
    tryItImport: Record<string, unknown> | null;
    now: Date;
  }
): void {
  const at = params.now.toISOString();
  tx.update(db.collection(supplyIntakeCollections.requests)
    .doc(params.requestId), {
    tryItImport: {...params.tryItImport, appliedAt: at},
    updatedAt: at,
  });
}
