import {requireDoc} from "../../platform/callables/validation";
/**
 * Marks an application withdrawn after its response was; an application that
 * was never created, or already withdrawn, is left alone.
 */
export async function withdrawApplication(
  db: FirebaseFirestore.Firestore,
  applicationId: string,
  timestamp: () => FirebaseFirestore.FieldValue | FirebaseFirestore.Timestamp
): Promise<void> {
  const ref = db.collection("organizerApplications").doc(applicationId);
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists) return;
    const application = requireDoc<{reviewStatus?: string}>(snapshot,
      "snapshot");
    if (application.reviewStatus === "withdrawn") return;
    tx.update(ref, {
      reviewStatus: "withdrawn",
      updatedAt: timestamp(),
    });
  });
}
