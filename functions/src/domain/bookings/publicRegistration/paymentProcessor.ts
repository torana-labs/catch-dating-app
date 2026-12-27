import type {PublicEventPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import type {LoadRecipientAuth} from "../../../platform/access/recipientAuth";
import {
  EventPaymentProcessor,
  type EventPaymentProcessorDeps,
} from "../eventCheckout/eventPaymentProcessor";
import {releaseEventPaymentHold} from
  "../eventCheckout/eventPaymentExpiry";
import {cancelPaidEventAdmission} from
  "../eventCheckout/eventPaymentCancellation";
import {publicPaymentLedger} from "../../payments/publicEventPayments";
import {readPublicPaidAdmission} from "./admissionProof";
import {finalizePublicPayment} from "./admission";

export class PublicPaymentProcessor extends EventPaymentProcessor<Payment> {
  constructor(
    deps: Omit<EventPaymentProcessorDeps<Payment>, "port"> & {
      loadCurrentAuthUser?: LoadRecipientAuth;
    },
  ) {
    const {db, paymentId, loadCurrentAuthUser} = deps;
    super({
      ...deps,
      port: {
        ...publicPaymentLedger,
        refundIdempotencyKey: `public_refund_${paymentId}`,
        expire: (nowMillis) =>
          releaseEventPaymentHold({
            db,
            paymentId,
            nowMillis,
            ledger: publicPaymentLedger,
            reason: "expired",
          }),
        finalize: (nowMillis) =>
          finalizePublicPayment({
            db,
            paymentId,
            nowMillis,
            loadCurrentAuthUser,
          }),
        cancelIfEventCancelled: (nowMillis) =>
          cancelPaidEventAdmission({
            db,
            paymentId,
            nowMillis,
            ledger: publicPaymentLedger,
            readAdmission: readPublicPaidAdmission,
          }),
      },
    });
  }
}
