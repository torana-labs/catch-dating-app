import {GUEST_PAYMENTS} from "../guestPayments";
import {HttpsError} from "firebase-functions/v2/https";
import {formPaymentId} from "./formPaymentIdentity";
import type {ListOrganizerFormPaymentsCallableResponse as Result} from
  "../../../platform/generated/listOrganizerFormPaymentsCallableResponse";
import type {OrganizerFormPaymentDocument as Payment,
  OrganizerFormResponseDocument as Response} from
  "../../../platform/generated/firestoreAdminTypes";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormPaymentDocument} from
  "../../../platform/generated/validators/organizerFormPaymentDocument";

/** A form fee as managers see it, without answers or respondent identity. */
export function projectLedgerRow(paymentId: string, payment: Payment):
  Result["items"][number] {
  return {paymentId, status: payment.status, mode: payment.mode,
    amountPaise: payment.amountPaise, currency: payment.currency,
    refundedAmountPaise: payment.refundedAmountPaise,
    createdAtMillis: payment.createdAt.toMillis(),
    updatedAtMillis: payment.updatedAt.toMillis(),
    capturedAtMillis: payment.capturedAt?.toMillis() ?? null,
    submittedAtMillis: payment.submittedAt?.toMillis() ?? null,
    responseId: payment.responseId, providerOrderId: payment.providerOrderId,
    providerPaymentId: payment.providerPaymentId,
    providerRefundId: payment.refunds.at(-1)?.providerRefundId ?? null,
    receipt: payment.receipt};
}

/** Called only after manager and response ownership checks. One point read,
 * never a search across another organizer's payments or unsubmitted drafts. */
export async function readResponsePayment(db: FirebaseFirestore.Firestore,
  responseId: string, response: Response):
  Promise<Result["items"][number] | null> {
  const id = formPaymentId(response.draftId);
  const snap = await db.collection(GUEST_PAYMENTS).doc(id).get();
  if (!snap.exists) return null;
  const payment = readRecord(snap, validateOrganizerFormPaymentDocument);
  if (payment.organizerId !== response.organizerId ||
      payment.formId !== response.formId ||
      payment.versionId !== response.versionId ||
      payment.draftId !== response.draftId ||
      payment.respondentUid !== response.respondentUid ||
      payment.responseId !== responseId) {
    throw new HttpsError("internal", "Response payment could not be loaded.");
  }
  return projectLedgerRow(id, payment);
}
