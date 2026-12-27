import * as logger from "firebase-functions/logger";
import type {Firestore} from "firebase-admin/firestore";
import {countryOfWhatsappNumber} from
  "../../../platform/contact/mobileNumber";
import {
  applyMessageChargeReports,
  messageChargeId,
  type ChargeReport,
} from "../../payments/money/messageCharges";
import {CATCH_RECEIPTS, readCatchReceipt, type CatchReceipt} from
  "../catchMessaging/whatsappEndpointStops";

/**
 * WhatsApp's delivery reports as message charges need them. A report can
 * arrive before the send is saved, twice, or out of order: whichever of the
 * send and the report is saved second finds the other, and the daily repair
 * finds what both missed.
 */
const reportsPerMessage = 50;

function reportOf(receipt: CatchReceipt): ChargeReport | null {
  if (receipt.eventKind !== "status" || receipt.deliveryStatus === "failed") {
    return null;
  }
  const delivered = receipt.deliveryStatus === "delivered" ||
    receipt.deliveryStatus === "read";
  return {
    deliveredAtMillis: delivered ?
      Number(receipt.providerTimestampSeconds) * 1000 : null,
    country: countryOfWhatsappNumber(receipt.participantId),
    pricing: receipt.pricing ?? null,
  };
}

async function apply(db: Firestore, chargeId: string,
  reports: ChargeReport[], nowMillis: number): Promise<void> {
  if (reports.length === 0) return;
  const result = await applyMessageChargeReports(db, chargeId, reports,
    nowMillis);
  if (result.changed && result.outcome === "unpriced") {
    logger.error("WhatsApp charged for a message that has no price; the " +
      "organizer was not charged.", {chargeId,
      reason: result.unpricedReason});
  }
}

/**
 * Prices a message from one report. The report itself is already kept, so a
 * failure is logged and left for the daily repair: it never makes WhatsApp
 * send the report again or stops what else reads it.
 */
export async function chargeFromReceipt(db: Firestore, receipt: CatchReceipt,
  nowMillis: number): Promise<void> {
  const report = reportOf(receipt);
  if (!report) return;
  const chargeId = messageChargeId(receipt.phoneNumberId, receipt.messageId);
  try {
    await apply(db, chargeId, [report], nowMillis);
  } catch (error) {
    logger.error("A message charge was not updated; the daily repair will " +
      "try again.", {chargeId,
      error: error instanceof Error ? error.message : String(error)});
  }
}

/**
 * Prices a message from every report kept for it.
 * @param {Firestore} db Firestore.
 * @param {object} message The sending number and WhatsApp's message id.
 * @param {number} nowMillis Now.
 */
export async function chargeFromKeptReports(db: Firestore,
  message: {phoneNumberId: string; providerMessageId: string},
  nowMillis: number): Promise<void> {
  const kept = await db.collection(CATCH_RECEIPTS)
    .where("messageId", "==", message.providerMessageId)
    .where("phoneNumberId", "==", message.phoneNumberId)
    .where("eventKind", "==", "status").limit(reportsPerMessage).get();
  await apply(db, messageChargeId(message.phoneNumberId,
    message.providerMessageId), kept.docs.flatMap((doc) =>
    reportOf(readCatchReceipt(doc.data())) ?? []), nowMillis);
}
