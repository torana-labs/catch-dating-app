import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {runAssistanceTransaction as transact} from
  "../../platform/records/transactionCallback";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {WithdrawParticipantMessagingPermissionCallableResponse as Result}
  from
  "../../platform/generated/withdrawParticipantMessagingPermissionCallableResponse";
import {validateWithdrawParticipantMessagingPermissionCallablePayload} from
  "../../platform/generated/validators/withdrawParticipantMessagingPermissionInput";
import {
  catchWhatsappKeys,
  contactPermissionReceiptRef,
  organizerWhatsappKeys,
  type ContactGrantKey,
  type ContactPermissionReceipt,
  type ContactSender,
} from "../../platform/contact/contactPermissions";
import {guestPermissionSummary} from
  "../profiles/guestMessagingPermissionStore";
import {grantFromReceipt, nextContactPermission,
  readContactPermissionState, writeContactPermissionState} from
  "../profiles/contactPermissions";
import {BRAND} from "../../platform/generated/brand";
import {catchBookingConsentCopyHash} from
  "../../platform/contact/catchBookingConsent";
import {validateGrantBookingMessagesPermissionCallablePayload} from
  "../../platform/generated/validators/grantBookingMessagesPermissionInput";
import {bridgeConfig} from "./transactional/config";
import {CATCH_ENDPOINT_STOPS} from "./catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from "./catchMessaging/whatsappReply";
import {signedIn, withPhone} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";

interface Deps {
  db: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  rateLimit: typeof checkRateLimit;
}
const defaults: Deps = {db: () => admin.firestore(), now: () => Timestamp.now(),
  rateLimit: checkRateLimit};

async function assertActiveAccount(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, uid: string): Promise<void> {
  if ((await tx.get(db.collection("deletedUsers").doc(uid))).exists) {
    throw new HttpsError("not-found",
      "These messaging settings are unavailable.");
  }
}

export async function withdrawParticipantMessagingPermissionHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults): Promise<Result> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateWithdrawParticipantMessagingPermissionCallablePayload);
  if ((data.scope === "catch") !== (data.organizerId === null)) {
    throw new HttpsError("invalid-argument", "Choose one messaging sender.");
  }
  const db = deps.db();
  await deps.rateLimit(db, uid, "withdrawParticipantMessagingPermission", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const scope = data.scope;
  const purpose = data.purpose ?? null;
  const receiptIdentity = purpose ?
    ["purpose-v1", uid, scope, data.organizerId, purpose, data.requestId] :
    [uid, scope, data.organizerId, data.requestId];
  const receiptId = "pmpr_" + createHash("sha256")
    .update(JSON.stringify(receiptIdentity))
    .digest("hex").slice(0, 48);
  const sender: ContactSender = scope === "catch" ? {kind: "catch"} :
    {kind: "organizer", organizerId: data.organizerId!};
  const receiptRef = contactPermissionReceiptRef(db, receiptId);
  // A purpose withdrawal stops that purpose; a sender-wide one stops every
  // WhatsApp purpose the sender may hold.
  const keys: readonly ContactGrantKey[] = purpose ?
    [`whatsapp:${purpose}` as ContactGrantKey] :
    scope === "catch" ? catchWhatsappKeys : organizerWhatsappKeys;
  return transact(db, async (tx) => {
    await assertActiveAccount(db, tx, uid);
    const [contact, replay] = await Promise.all([
      readContactPermissionState(db, tx, {uid, sender}), tx.get(receiptRef),
    ]);
    const grants = contact.existing?.grants ?? {};
    if (replay.exists) {
      const receipt = replay.data() as ContactPermissionReceipt;
      if (receipt.uid !== uid || receipt.source !== "participantSettings" ||
          receipt.senderKind !== sender.kind ||
          receipt.decision !== "optedOut" ||
          (receipt.purpose ?? null) !== purpose ||
          receipt.supersedesReceiptId !== data.expectedReceiptId) {
        throw new HttpsError("already-exists",
          "This request was used with different messaging settings.");
      }
      return {preference: guestPermissionSummary(contact.existing, scope),
        replayed: true};
    }
    const currentIds = keys.map((key) => grants[key]?.receiptId ?? null);
    if (!currentIds.includes(data.expectedReceiptId) ||
        (data.expectedReceiptId === null &&
          currentIds.some((id) => id !== null))) {
      throw new HttpsError("aborted",
        "Your messaging settings changed. Review them again.");
    }
    if (scope === "organizer" && !contact.existing && !(await tx.get(
      db.collection("organizers").doc(data.organizerId!))).exists) {
      throw new HttpsError("not-found", "This organizer is unavailable.");
    }
    const now = deps.now();
    // Server ordering, including same-millisecond decisions, fences old drafts.
    const decidedAt = Timestamp.fromMillis(Math.max(now.toMillis(),
      ...Object.values(grants).map((grant) =>
        (grant?.updatedAt.toMillis() ?? -1) + 1)));
    const receipt: ContactPermissionReceipt = {
      senderKind: sender.kind,
      senderId: scope === "catch" ? "catch" : data.organizerId!,
      uid, channel: "whatsapp", ...(purpose ? {purpose} : {}),
      decision: "optedOut", evidenceStatus: "complete",
      termsVersion: null, consentCopyHash: null, source: "participantSettings",
      sourceEventId: null, sourceFormId: null, sourceResponseId: null,
      ...(scope === "catch" ? {sourceOrganizerId: null} : {}),
      sourceProviderEventId: null, actorClass: "participant",
      actorUid: uid, identityStrength: "catchAccount", grantedAt: null,
      revokedAt: decidedAt, supersedesReceiptId: data.expectedReceiptId,
      createdAt: now};
    const withdrawal = grantFromReceipt(receipt, receiptId, decidedAt);
    const row = writeContactPermissionState(tx, contact, {
      next: nextContactPermission(contact, Object.fromEntries(
        keys.map((key) => [key, withdrawal])), now),
      receipts: [{id: receiptId, document: receipt}]});
    return {preference: row.preference, replayed: false};
  });
}

const bookingKey = "whatsapp:eventOperations";

/**
 * Records a yes to booking messages from our own WhatsApp number, for the
 * phone number the person signed in with. It says nothing about offers.
 */
export async function grantBookingMessagesPermissionHandler(
  request: CallableRequest<unknown>,
  deps: Deps & {whatsappScope: () =>
    {wabaId: string; phoneNumberId: string} | null} =
  {...defaults, whatsappScope: () => bridgeConfig().catchWhatsapp},
): Promise<Result> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateGrantBookingMessagesPermissionCallablePayload);
  const phone = request.auth?.token.phone_number;
  if (typeof phone !== "string" || !/^\+[1-9][0-9]{6,14}$/u.test(phone)) {
    throw new HttpsError("failed-precondition",
      "Confirm your phone number first.");
  }
  const db = deps.db();
  await deps.rateLimit(db, uid, "grantBookingMessagesPermission", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const receiptId = "pmpr_" + createHash("sha256").update(JSON.stringify(
    ["booking-grant-v1", uid, data.requestId])).digest("hex").slice(0, 48);
  const receiptRef = contactPermissionReceiptRef(db, receiptId);
  const scope = deps.whatsappScope();
  return transact(db, async (tx) => {
    await assertActiveAccount(db, tx, uid);
    const [contact, replay, stop] = await Promise.all([
      readContactPermissionState(db, tx, {uid, sender: {kind: "catch"}}),
      tx.get(receiptRef),
      scope ? tx.get(db.collection(CATCH_ENDPOINT_STOPS)
        .doc(catchStopId(scope, catchEndpointHash(phone)))) : null,
    ]);
    if (replay.exists) {
      const receipt = replay.data() as ContactPermissionReceipt;
      if (receipt.uid !== uid || receipt.decision !== "optedIn" ||
          receipt.termsVersion !== data.termsVersion ||
          receipt.endpointE164 !== phone ||
          receipt.supersedesReceiptId !== data.expectedReceiptId) {
        throw new HttpsError("already-exists",
          "This request was used with different messaging settings.");
      }
      // A later no stays a no: this shows what holds now.
      return {preference: guestPermissionSummary(contact.existing, "catch"),
        replayed: true};
    }
    const current = contact.existing?.grants[bookingKey];
    if ((current?.receiptId ?? null) !== data.expectedReceiptId) {
      throw new HttpsError("aborted",
        "Your messaging settings changed. Review them again.");
    }
    if (stop?.exists) {
      throw new HttpsError("failed-precondition",
        `This number sent STOP to ${BRAND.name} on WhatsApp, so we can't ` +
        "message it there. Write to support to start again.");
    }
    const now = deps.now();
    const decidedAt = Timestamp.fromMillis(Math.max(now.toMillis(),
      (current?.updatedAt.toMillis() ?? -1) + 1));
    const receipt: ContactPermissionReceipt = {
      senderKind: "catch", senderId: "catch", uid, channel: "whatsapp",
      purpose: "eventOperations", endpointE164: phone, decision: "optedIn",
      evidenceStatus: "complete", termsVersion: data.termsVersion,
      consentCopyHash: catchBookingConsentCopyHash(data.termsVersion),
      source: "participantSettings", sourceEventId: null, sourceFormId: null,
      sourceResponseId: null, sourceOrganizerId: null,
      sourceProviderEventId: null, actorClass: "participant", actorUid: uid,
      identityStrength: "phoneVerified", grantedAt: decidedAt, revokedAt: null,
      supersedesReceiptId: data.expectedReceiptId, createdAt: now};
    const row = writeContactPermissionState(tx, contact, {
      next: nextContactPermission(contact, {
        [bookingKey]: grantFromReceipt(receipt, receiptId, decidedAt)}, now),
      receipts: [{id: receiptId, document: receipt}]});
    return {preference: row.preference, replayed: false};
  });
}

export const grantBookingMessagesPermission = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 20},
  {
    name: "grantBookingMessagesPermission",
    policy: withPhone(signedIn),
    input: validateGrantBookingMessagesPermissionCallablePayload,
    handler: (request) => grantBookingMessagesPermissionHandler(request),
  },
);

export const withdrawParticipantMessagingPermission = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 20},
  {
    name: "withdrawParticipantMessagingPermission",
    policy: signedIn,
    input: validateWithdrawParticipantMessagingPermissionCallablePayload,
    handler: (request) =>
      withdrawParticipantMessagingPermissionHandler(request),
  },
);
