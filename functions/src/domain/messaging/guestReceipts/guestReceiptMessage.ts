import {leadFirstName} from "../catchMessaging/catchTemplates";
import {BRAND} from "../../../platform/generated/brand";
import type {GuestReceiptDocument as Receipt} from
  "../../../platform/generated/guestReceiptDocument";
import {validateGuestReceiptDocument} from
  "../../../platform/generated/validators/guestReceiptDocument";
import {formatMinorAmount} from "../transactional/money";
import type {
  MessageTypeDefinition,
  RenderedMessage,
} from "../transactional/registry";
import {guestPaymentReceiptInput} from "./guestPaymentInput";

const METHOD_LABEL: Readonly<Record<Receipt["method"], string>> = {
  providerCheckout: "online checkout",
  paymentLink: "payment link",
  localTransfer: "transfer",
  cash: "cash",
};

/**
 * What a guest receipt says, in every lane. The platform sends it on the
 * organizer's behalf; amounts come from the receipt in its own currency.
 * The wording follows who confirmed the money, never a provider's name.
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
  const attested = receipt.confirmation === "hostAttested";
  const reference = receipt.reference.value;
  if (receipt.kind === "payment") {
    return {
      email: {
        subject: receipt.organizerName ?
          `Your receipt from ${receipt.organizerName}` :
          `Your receipt for ${receipt.itemName}`,
        text: [
          `Hi ${firstName},`,
          "",
          attested ?
            `${organizer} confirmed they received your payment for ` +
              `${receipt.itemName}.` :
            `${organizer} received your payment for ${receipt.itemName}.`,
          "",
          `Amount paid: ${amount}`,
          `Paid by: ${METHOD_LABEL[receipt.method]}`,
          `Reference: ${reference}`,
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
          reference,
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
        `Reference: ${reference}`,
        "",
        attested ?
          `${organizer} returns this money to you directly.` :
          "Your bank or card provider decides when the money reaches your " +
            "account.",
        "",
        behalf,
      ].join("\n"),
    },
    // The approved refund template speaks of the guest's bank or card, so a
    // refund the organizer hands back themselves goes by email only.
    ...(attested ? {} : {whatsapp: {
      template: "guest_refund_receipt" as const,
      variables: {
        first_name: firstName,
        organizer_name: receipt.organizerName ?? "The organizer",
        item_name: receipt.itemName,
        amount,
        refunded_total: total,
      },
    }}),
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
  lanes: ["email", "whatsapp"],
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
    const payment = guestPaymentReceiptInput(receipt.paymentId,
      paymentSnap.data());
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
  async billedTo({db, context}) {
    const receipt = (await db.collection("guestReceipts")
      .doc(context.subjectId).get()).data();
    if (!validateGuestReceiptDocument(receipt) || !receipt.organizerId) {
      return null;
    }
    const payment = guestPaymentReceiptInput(receipt.paymentId,
      (await db.collection("guestPayments").doc(receipt.paymentId).get())
        .data());
    return {organizerId: receipt.organizerId,
      eventId: payment?.eventId ?? null};
  },
};
