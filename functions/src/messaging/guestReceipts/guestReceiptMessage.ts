import {leadFirstName} from "../../catchMessaging/catchTemplates";
import {BRAND} from "../../shared/generated/brand";
import type {GuestReceiptDocument as Receipt} from
  "../../shared/generated/guestReceiptDocument";
import {validateGuestReceiptDocument} from
  "../../shared/generated/validators/guestReceiptDocument";
import {formatMinorAmount} from "../transactional/money";
import type {
  MessageTypeDefinition,
  RenderedMessage,
} from "../transactional/registry";
import {paymentFacts} from "./paymentFacts";

/**
 * What a guest receipt says, in every lane. The platform sends it on the
 * organizer's behalf; amounts come from the receipt in its own currency.
 * @param {Receipt} receipt The receipt.
 * @param {string|null} name The guest's name, when known.
 * @return {RenderedMessage} Email and WhatsApp content.
 */
export function renderGuestReceipt(receipt: Receipt, name: string | null):
  RenderedMessage {
  const firstName = leadFirstName(name);
  const organizer = receipt.organizerName ?? "The organizer";
  const amount = formatMinorAmount(receipt.amountMinor, receipt.currency);
  const behalf = receipt.organizerName ?
    `${BRAND.name} sends this receipt on behalf of ` +
      `${receipt.organizerName}. For questions about this payment, contact ` +
      "them directly." :
    `${BRAND.name} sends this receipt on the organizer's behalf. For ` +
      "questions about this payment, contact them directly.";
  if (receipt.kind === "payment") {
    return {
      email: {
        subject: receipt.organizerName ?
          `Your receipt from ${receipt.organizerName}` :
          `Your receipt for ${receipt.itemName}`,
        text: [
          `Hi ${firstName},`,
          "",
          `${organizer} received your payment for ${receipt.itemName}.`,
          "",
          `Amount paid: ${amount}`,
          `Reference: ${receipt.paymentId}`,
          "",
          behalf,
        ].join("\n"),
      },
      whatsapp: {
        template: "guest_payment_receipt",
        variables: {
          first_name: firstName,
          organizer_name: receipt.organizerName ?? "The organizer",
          item_name: receipt.itemName,
          amount,
          reference: receipt.paymentId,
        },
      },
    };
  }
  const total = formatMinorAmount(receipt.refundedTotalMinor,
    receipt.currency);
  const paid = formatMinorAmount(receipt.paymentAmountMinor,
    receipt.currency);
  const full = receipt.refundedTotalMinor >= receipt.paymentAmountMinor;
  return {
    email: {
      subject: receipt.organizerName ?
        `Your refund from ${receipt.organizerName}` :
        `Your refund for ${receipt.itemName}`,
      text: [
        `Hi ${firstName},`,
        "",
        `${organizer} refunded ${amount} of your payment for ` +
          `${receipt.itemName}.`,
        "",
        `Refunded: ${amount}`,
        full && receipt.amountMinor === receipt.refundedTotalMinor ?
          `This is a full refund of your ${paid} payment.` :
          `Refunded in all: ${total} of ${paid}`,
        `Reference: ${receipt.paymentId}`,
        "",
        "Your bank or card provider decides when the money reaches your " +
          "account.",
        "",
        behalf,
      ].join("\n"),
    },
    whatsapp: {
      template: "guest_refund_receipt",
      variables: {
        first_name: firstName,
        organizer_name: receipt.organizerName ?? "The organizer",
        item_name: receipt.itemName,
        amount,
        refunded_total: total,
      },
    },
  };
}

/**
 * guestPaymentReceipt: the subject is a guestReceipts document. The guest's
 * address comes from their account (a verified email, the account's phone)
 * and then from the payment itself (a website guest's phone, a form
 * respondent's contact details), read when the message is sent.
 */
export const guestPaymentReceiptMessage: MessageTypeDefinition = {
  type: "guestPaymentReceipt",
  async resolve({db, tx, context, account}) {
    const receiptSnap = await tx.get(db.collection("guestReceipts")
      .doc(context.subjectId));
    const receipt = receiptSnap.data();
    if (!validateGuestReceiptDocument(receipt) ||
        receipt.recipientUid !== context.uid) {
      return {kind: "stop", reason: "subjectUnavailable"};
    }
    const [paymentSnap, deletedSnap] = await Promise.all([
      tx.get(db.collection("guestPayments").doc(receipt.paymentId)),
      receipt.recipientUid ?
        tx.get(db.collection("deletedUsers").doc(receipt.recipientUid)) :
        null,
    ]);
    if (deletedSnap?.exists) return {kind: "stop", reason: "accountDeleted"};
    const payment = paymentFacts(paymentSnap.data());
    const user = receipt.recipientUid ?
      await account(receipt.recipientUid) : null;
    if (user?.disabled) return {kind: "stop", reason: "accountDisabled"};
    return {
      kind: "ready",
      content: renderGuestReceipt(receipt,
        user?.displayName ?? payment?.displayName ?? null),
      recipient: {
        email: user?.email ?? payment?.email ?? null,
        phoneE164: user?.phoneE164 ?? payment?.phoneE164 ?? null,
      },
    };
  },
};
