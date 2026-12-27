import {createHash} from "node:crypto";
import {type ContactGrant, type ContactPermissionReceipt} from
  "../../platform/contact/contactPermissions";

export const followerWhatsappPurpose = "followerUpdates" as const;

function sha256(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

/** Reviewed consent copy for the follow-by-phone WhatsApp tick. */
export const followerWhatsappTermsVersion = "follower-whatsapp-v1";

const followerWhatsappConsentCopy = {
  [followerWhatsappTermsVersion]:
    "Send me this organiser\u2019s updates on WhatsApp. Reply STOP to stop.",
} as const;

/** Returns the reviewed follower consent copy hash, or null when unknown. */
export function followerWhatsappConsentCopyHash(
  termsVersion: string,
): string | null {
  const copy = followerWhatsappConsentCopy[
    termsVersion as keyof typeof followerWhatsappConsentCopy];
  return copy ? sha256(`${termsVersion}|whatsapp|followerUpdates|${copy}`) :
    null;
}

/** Builds the immutable grant receipt for an explicit follow-by-phone tick. */
export function followByPhonePermissionReceipt(params: {
  organizerId: string;
  uid: string;
  endpointE164: string;
  requestId: string;
  supersedesReceiptId: string | null;
  now: FirebaseFirestore.Timestamp;
}): {id: string; document: ContactPermissionReceipt} {
  const consentCopyHash = followerWhatsappConsentCopyHash(
    followerWhatsappTermsVersion)!;
  const id = `ocpr_${sha256([params.organizerId, params.uid, "whatsapp",
    "optedIn", "organizerFollowByPhone", followerWhatsappPurpose,
    params.endpointE164, params.requestId].join("|")).slice(0, 48)}`;
  return {id, document: {
    senderKind: "organizer",
    senderId: params.organizerId,
    uid: params.uid,
    channel: "whatsapp",
    purpose: followerWhatsappPurpose,
    endpointE164: params.endpointE164,
    decision: "optedIn",
    evidenceStatus: "complete",
    termsVersion: followerWhatsappTermsVersion,
    consentCopyHash,
    source: "organizerFollowByPhone",
    sourceEventId: null,
    sourceFormId: null,
    sourceResponseId: null,
    sourceProviderEventId: null,
    actorClass: "participant",
    actorUid: params.uid,
    identityStrength: "phoneVerified",
    grantedAt: params.now,
    revokedAt: null,
    supersedesReceiptId: params.supersedesReceiptId,
    createdAt: params.now,
  }};
}

/** The followerUpdates grant that references a grant receipt. */
export function followerWhatsappGrant(params: {
  receiptId: string;
  endpointE164: string;
  now: FirebaseFirestore.Timestamp;
}): ContactGrant {
  return {
    status: "optedIn",
    endpointE164: params.endpointE164,
    receiptId: params.receiptId,
    termsVersion: followerWhatsappTermsVersion,
    source: "organizerFollowByPhone",
    updatedAt: params.now,
  };
}
