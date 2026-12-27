import type {MoneyIssueResolutionDocument} from
  "../../platform/generated/firestoreAdminTypes";

/** How staff closed a payment, refund, review or bill issue. */
export const issueResolutionsCollection = "moneyIssueResolutions";

/**
 * The resolution id for an issue id: Firestore-safe and reversible.
 * @param {string} issueId Issue id.
 * @return {string} Document id.
 */
export function resolutionId(issueId: string): string {
  return Buffer.from(issueId).toString("base64url");
}

/** Stages the record that closes an issue at its current status. */
export function stageIssueResolution(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  resolution: MoneyIssueResolutionDocument
): void {
  tx.set(db.collection(issueResolutionsCollection)
    .doc(resolution.resolutionId), resolution);
}
