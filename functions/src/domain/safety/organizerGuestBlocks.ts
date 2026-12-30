import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {OrganizerGuestBlockDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ManageOrganizerGuestBlockCallablePayload} from
  "../../platform/generated/manageOrganizerGuestBlockCallablePayload";
import type {ManageOrganizerGuestBlockCallableResponse} from
  "../../platform/generated/manageOrganizerGuestBlockCallableResponse";
import type {ListOrganizerGuestBlocksCallablePayload} from
  "../../platform/generated/listOrganizerGuestBlocksCallablePayload";
import type {ListOrganizerGuestBlocksCallableResponse} from
  "../../platform/generated/listOrganizerGuestBlocksCallableResponse";
import {validateManageOrganizerGuestBlockCallablePayload} from
  "../../platform/generated/validators/manageOrganizerGuestBlockInput";
import {validateListOrganizerGuestBlocksCallablePayload} from
  "../../platform/generated/validators/listOrganizerGuestBlocksInput";
import {ORGANIZER_GUEST_BLOCKS, organizerGuestBlockId} from
  "./accountStanding";
import {millisOf, readSafetySettings} from "./safetyPolicy";
import {organizerManagers} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerGuestBlockDocument} from
  "../../platform/generated/validators/organizerGuestBlockDocument";

export interface OrganizerGuestBlockDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: OrganizerGuestBlockDeps = {
  firestore: () => admin.firestore(),
  now: () => Timestamp.now(),
  checkRateLimit: defaultCheckRateLimit,
};

/**
 * An organizer's owner or manager stops someone booking their events, or
 * lets them back. No reason, no review; no other organizer is affected.
 * Existing bookings stay; the organizer cancels those from the guest list.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {OrganizerGuestBlockDeps} deps Dependencies.
 * @return {Promise<ManageOrganizerGuestBlockCallableResponse>} Result.
 */
export async function manageOrganizerGuestBlockHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerGuestBlockDeps = defaultDeps
): Promise<ManageOrganizerGuestBlockCallableResponse> {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    ManageOrganizerGuestBlockCallablePayload>(request,
      validateManageOrganizerGuestBlockCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, actorUid, "manageOrganizerGuestBlock",
    {maxRequests: 30, windowMs: 60_000});
  if (payload.uid === actorUid) {
    throw new HttpsError("invalid-argument", "You can't block yourself.");
  }
  if (payload.blocked && !(await readSafetySettings(db)).organizerBlockLists) {
    throw new HttpsError("failed-precondition",
      "Organizer block lists are switched off.");
  }
  const ref = db.collection(ORGANIZER_GUEST_BLOCKS)
    .doc(organizerGuestBlockId(payload.organizerId, payload.uid));
  await db.runTransaction(async (tx) => {
    await requireOrganizerManager({db, organizerId: payload.organizerId,
      actorUid, transaction: tx, need: ["guests", "door"]});
    const existing = await tx.get(ref);
    if (payload.blocked && !existing.exists) {
      tx.create(ref, {
        schemaVersion: 1,
        blockId: ref.id,
        organizerId: payload.organizerId,
        uid: payload.uid,
        blockedByUid: actorUid,
        createdAt: deps.now(),
      } satisfies OrganizerGuestBlockDocument);
    } else if (!payload.blocked && existing.exists) {
      tx.delete(ref);
    }
  });
  return {
    organizerId: payload.organizerId,
    uid: payload.uid,
    blocked: payload.blocked,
  };
}

/**
 * Lists who an organizer has blocked.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {OrganizerGuestBlockDeps} deps Dependencies.
 * @return {Promise<ListOrganizerGuestBlocksCallableResponse>} Items.
 */
export async function listOrganizerGuestBlocksHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerGuestBlockDeps = defaultDeps
): Promise<ListOrganizerGuestBlocksCallableResponse> {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    ListOrganizerGuestBlocksCallablePayload>(request,
      validateListOrganizerGuestBlocksCallablePayload);
  const db = deps.firestore();
  await requireOrganizerManager({db, organizerId: payload.organizerId,
    actorUid, need: ["guests", "door"]});
  const blocks = await db.collection(ORGANIZER_GUEST_BLOCKS)
    .where("organizerId", "==", payload.organizerId).limit(500).get();
  const items = blocks.docs.map((doc) =>
    readRecord(doc,
      validateOrganizerGuestBlockDocument));
  const users = await Promise.all(items.map((item) =>
    db.collection("users").doc(item.uid).get()));
  return {
    items: items.map((item, index) => {
      const name = users[index].data()?.displayName;
      return {
        uid: item.uid,
        displayName: typeof name === "string" ? name.slice(0, 120) : null,
        blockedByUid: item.blockedByUid,
        createdAtMillis: millisOf(item.createdAt) ?? 0,
      };
    }).sort((a, b) => b.createdAtMillis - a.createdAtMillis),
  };
}

export const manageOrganizerGuestBlock = callable({
  name: "manageOrganizerGuestBlock",
  policy: organizerManagers,
  input: validateManageOrganizerGuestBlockCallablePayload,
  handler: (request) => manageOrganizerGuestBlockHandler(request),
});

export const listOrganizerGuestBlocks = callable({
  name: "listOrganizerGuestBlocks",
  policy: organizerManagers,
  input: validateListOrganizerGuestBlocksCallablePayload,
  handler: (request) => listOrganizerGuestBlocksHandler(request),
});
