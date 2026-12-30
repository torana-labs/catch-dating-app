import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {contactPermissionReceiptRef} from "../../platform/contact/contactPermissions";
import type {FollowOrganizerByPhoneCallablePayload} from
  "../../platform/generated/followOrganizerByPhoneCallablePayload";
import type {FollowOrganizerByPhoneCallableResponse} from
  "../../platform/generated/followOrganizerByPhoneCallableResponse";
import {validateFollowOrganizerByPhoneCallablePayload} from
  "../../platform/generated/validators/followOrganizerByPhoneInput";
import {validateFollowOrganizerByPhoneCallableResponse} from
  "../../platform/generated/validators/followOrganizerByPhoneOutput";
import {
  activeOrganizerFollowPatch,
  organizerRelationshipId,
} from "../../platform/access/relationshipDocuments";
import {nextContactPermission, readContactPermissionState,
  writeContactPermissionState} from "../profiles/contactPermissions";
import {
  followByPhonePermissionReceipt,
  followerWhatsappGrant,
  followerWhatsappTermsVersion,
} from "./followerWhatsappConsent";
import {signedIn, withPhone} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerFollowDocument} from
  "../../platform/generated/validators/organizerFollowDocument";
import {validateContactPermissionReceiptDocument} from
  "../../platform/generated/validators/contactPermissionReceiptDocument";

export interface FollowOrganizerByPhoneDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: FollowOrganizerByPhoneDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  checkRateLimit: defaultCheckRateLimit,
};

const e164 = /^\+[1-9][0-9]{6,14}$/u;

/**
 * Follow with just a phone number (CAT-253). The caller signed in with the
 * website's phone code, so the auth token carries a verified phone; no name
 * or profile is needed. The follow edge is written exactly as followOrganizer
 * writes it. Only an explicit WhatsApp tick (whatsappUpdates with the
 * reviewed terms) also grants the followerUpdates WhatsApp purpose, bound to
 * that verified phone, with an immutable receipt keyed by the request.
 */
export async function followOrganizerByPhoneHandler(
  request: CallableRequest<unknown>,
  deps: FollowOrganizerByPhoneDeps = defaultDeps,
): Promise<FollowOrganizerByPhoneCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<FollowOrganizerByPhoneCallablePayload>(
    request, validateFollowOrganizerByPhoneCallablePayload, normalize);
  if (data.expectedUid !== undefined && data.expectedUid !== uid) {
    throw new HttpsError("aborted", "Your signed-in account changed.");
  }
  const phone = request.auth?.token?.phone_number;
  if (typeof phone !== "string" || !e164.test(phone)) {
    throw new HttpsError("failed-precondition",
      "Confirm your phone number with a code first.");
  }
  if (data.whatsappUpdates &&
      data.termsVersion !== followerWhatsappTermsVersion) {
    throw new HttpsError("invalid-argument",
      "Review the WhatsApp permission again.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "followOrganizerByPhone", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const now = deps.now();
  const organizerRef = db.collection("organizers").doc(data.organizerId);
  const followRef = db.collection("organizerFollows")
    .doc(organizerRelationshipId(data.organizerId, uid));
  const sender = {kind: "organizer" as const, organizerId: data.organizerId};
  const response = await db.runTransaction(async (tx) => {
    const [organizerSnap, deletedSnap, followSnap, contact] =
      await Promise.all([
        tx.get(organizerRef),
        tx.get(db.collection("deletedUsers").doc(uid)),
        tx.get(followRef),
        readContactPermissionState(db, tx, {uid, sender}),
      ]);
    if (!organizerSnap.exists) {
      throw new HttpsError("not-found", "Organizer not found.");
    }
    if (deletedSnap.exists) {
      throw new HttpsError("failed-precondition",
        "This account cannot follow organizers.");
    }
    const receipt = data.whatsappUpdates ? followByPhonePermissionReceipt({
      organizerId: data.organizerId, uid, endpointE164: phone,
      requestId: data.requestId,
      supersedesReceiptId: contact.existing?.grants[
        "whatsapp:followerUpdates"]?.receiptId ?? null,
      now,
    }) : null;
    const receiptRef = receipt ?
      contactPermissionReceiptRef(db, receipt.id) : null;
    const replaySnap = receiptRef ? await tx.get(receiptRef) : null;

    // Follow edge: identical to followOrganizer, minus the profile gate.
    const follow = readRecordIfAny(followSnap, validateOrganizerFollowDocument);
    if (follow?.status !== "active") {
      const followerCount = organizerSnap.get("followerCount");
      tx.update(organizerRef, {followerCount:
        (typeof followerCount === "number" ? followerCount : 0) + 1});
    }
    tx.set(followRef, activeOrganizerFollowPatch({
      organizerId: data.organizerId, uid,
      pushNotificationsEnabled: follow?.pushNotificationsEnabled,
    }), {merge: true});

    if (!receipt || !receiptRef) {
      return {following: true as const,
        whatsappUpdates: "notRequested" as const,
        receiptId: null, idempotentReplay: false};
    }
    if (replaySnap?.exists) {
      const stored = readRecord(replaySnap,
        validateContactPermissionReceiptDocument);
      if (stored.uid !== uid || stored.senderId !== data.organizerId ||
          stored.purpose !== "followerUpdates" ||
          stored.endpointE164 !== phone || stored.decision !== "optedIn") {
        throw new HttpsError("already-exists",
          "This request was used with different follow settings.");
      }
      return {following: true as const, whatsappUpdates: "optedIn" as const,
        receiptId: receipt.id, idempotentReplay: true};
    }
    const grant = followerWhatsappGrant({receiptId: receipt.id,
      endpointE164: phone, now});
    writeContactPermissionState(tx, contact, {
      next: nextContactPermission(contact,
        {"whatsapp:followerUpdates": grant}, now),
      receipts: [{id: receipt.id, document: receipt.document}]});
    return {following: true as const, whatsappUpdates: "optedIn" as const,
      receiptId: receipt.id, idempotentReplay: false};
  });
  if (!validateFollowOrganizerByPhoneCallableResponse(response)) {
    throw new HttpsError("internal", "The follow needs review.");
  }
  return response;
}

function normalize(raw: unknown): unknown {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return raw;
  const input = {...raw as Record<string, unknown>};
  for (const field of ["organizerId", "requestId", "expectedUid"]) {
    if (typeof input[field] === "string") {
      input[field] = (input[field] as string).trim();
    }
  }
  return input;
}

export const followOrganizerByPhone = callable({
  name: "followOrganizerByPhone",
  policy: withPhone(signedIn),
  input: validateFollowOrganizerByPhoneCallablePayload,
  handler: (request) => followOrganizerByPhoneHandler(request),
});
