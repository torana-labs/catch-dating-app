import type {ExternalEventPublicationReceiptDocument} from
  "../../platform/generated/externalEventPublicationReceiptDocument";

/**
 * Stages a reviewed takedown of one external event: its receipt always, and
 * the removal itself unless the review was a dry run.
 */
export function stageExternalEventTakedown(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: {
    receipt: ExternalEventPublicationReceiptDocument;
    timestamp: FirebaseFirestore.FieldValue;
  }
): void {
  const {receipt, timestamp} = params;
  if (receipt.executionMode === "apply") {
    tx.update(db.collection("externalEvents").doc(receipt.eventId), {
      publicationStatus: "removed",
      status: "cancelled",
      updatedAt: timestamp,
      takedown: {
        removedAt: timestamp,
        removedByUid: receipt.actorUid,
        reason: receipt.reviewNote,
        receiptId: receipt.receiptId,
      },
    });
  }
  tx.create(db.collection("externalEventPublicationReceipts")
    .doc(receipt.receiptId), receipt);
}
