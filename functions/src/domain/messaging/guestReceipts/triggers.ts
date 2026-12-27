import * as admin from "firebase-admin";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {validateGuestReceiptDocument} from
  "../../../platform/generated/validators/guestReceiptDocument";
import {transactionalMessageIds} from "../transactional/enqueue";
import {TransactionalMessageWorker} from "../transactional/worker";

/**
 * Sends a new receipt's lanes as soon as it is recorded. Each lane is sent at
 * most once however often this runs; the retry sweep picks up what it leaves.
 */
export const deliverGuestReceipt = onDocumentCreated(
  {document: "guestReceipts/{receiptId}", retry: true, timeoutSeconds: 120,
    maxInstances: 5},
  async (event) => {
    const receipt = event.data?.data();
    if (!validateGuestReceiptDocument(receipt)) return;
    const worker = new TransactionalMessageWorker(admin.firestore());
    const ids = transactionalMessageIds({mode: "live",
      messageType: "guestPaymentReceipt", subjectId: receipt.receiptId,
      uid: receipt.recipientUid}, ["email", "whatsapp"],
    receipt.occurredAtMillis);
    for (const id of ids) await worker.process(id);
  },
);
