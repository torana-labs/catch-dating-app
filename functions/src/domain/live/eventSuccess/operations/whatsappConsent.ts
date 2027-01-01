import type {EventWhatsappConsentReceiptDocument as ConsentReceipt} from
  "../../../../platform/generated/eventWhatsappConsentReceiptDocument";
import {validateEventWhatsappConsentReceiptDocument} from
  "../../../../platform/generated/validators/eventWhatsappConsentReceiptDocument";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {Permission, whatsappSenderHash} from "./whatsappPermissionRecords";
import {EVENT_ASSISTANCE_CONSENT_RECEIPTS} from "./messageConsentCollections";

export type {ConsentReceipt};
export const WHATSAPP_CONSENT_RECEIPTS = EVENT_ASSISTANCE_CONSENT_RECEIPTS;

/**
 * The words people said yes to, by version. Every stored yes carries the hash
 * of its words, so never change a version that was offered: add one.
 */
export const WHATSAPP_CONSENT_TEXTS = {
  "catch-event-service-whatsapp-v1":
    "Receive WhatsApp messages from the organizer shown here about joining, " +
    "changes and follow-up for this event, until 24 hours after it ends. " +
    "I can turn them off here.",
  "catch-event-service-whatsapp-v2":
    "Send me WhatsApp messages from this organizer about joining this " +
    "event, changes to it and follow-up, until 24 hours after it ends. " +
    "I can turn them off here.",
} as const;
export type WhatsappConsentVersion = keyof typeof WHATSAPP_CONSENT_TEXTS;

/**
 * The version people are asked with. v2 is accepted and waits for the website
 * that can show it to be out everywhere.
 */
export const WHATSAPP_CONSENT_VERSION: WhatsappConsentVersion =
  "catch-event-service-whatsapp-v1";
export const WHATSAPP_CONSENT_TEXT =
  WHATSAPP_CONSENT_TEXTS[WHATSAPP_CONSENT_VERSION];
export const WHATSAPP_CONSENT_HASH =
  whatsappConsentHash(WHATSAPP_CONSENT_VERSION);

/** What a yes to this version is stored with; null for no such version. */
export function whatsappConsentHash(version: string): string | null {
  return Object.hasOwn(WHATSAPP_CONSENT_TEXTS, version) ?
    operationContentHash([version,
      WHATSAPP_CONSENT_TEXTS[version as WhatsappConsentVersion]]) : null;
}

export function parseWhatsappConsentReceipt(value: unknown): ConsentReceipt {
  if (!validateEventWhatsappConsentReceiptDocument(value) ||
      (value.decision === "grant" ?
        value.copyVersion === null || value.copyHash === null ||
          value.copyHash !== whatsappConsentHash(value.copyVersion) :
        value.copyVersion !== null || value.copyHash !== null)) {
    throw new Error("Invalid event WhatsApp consent receipt");
  }
  return value;
}

/** A consent proof is one dispatch prerequisite, never a send permit. */
export function whatsappPermissionHasReceipt(
  permission: Permission, receipt: ConsentReceipt | null
): boolean {
  return permission.status === "granted" && receipt !== null &&
    receipt.decision === "grant" &&
    permission.currentReceiptId === receipt.receiptId &&
    permission.evidence.receiptId === receipt.receiptId &&
    permission.evidence.subjectUid === receipt.actorUid &&
    permission.evidence.acceptedAt === receipt.createdAt &&
    permission.evidence.phoneVerifiedAt === receipt.createdAt &&
    permission.evidence.senderHash === receipt.senderHash &&
    receipt.senderHash === whatsappSenderHash(permission.context.organizerId,
      permission.senderId, permission.sender) &&
    permission.revision === receipt.appliedRevision &&
    permission.attendeeId === receipt.attendeeId &&
    permission.attendeeGeneration === receipt.attendeeGeneration &&
    permission.senderId === receipt.senderId &&
    permission.recipientEndpointId === receipt.recipientEndpointId &&
    operationContentHash(permission.context) ===
      operationContentHash(receipt.context) &&
    operationContentHash(permission) === receipt.permissionHash;
}
