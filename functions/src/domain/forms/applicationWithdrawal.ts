import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerApplicationDocument} from
  "../../platform/generated/validators/organizerApplicationDocument";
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
    const application = readRecord(snapshot,
      validateOrganizerApplicationDocument);
    if (application.reviewStatus === "withdrawn") return;
    tx.update(ref, {
      reviewStatus: "withdrawn",
      updatedAt: timestamp(),
    });
  });
}
