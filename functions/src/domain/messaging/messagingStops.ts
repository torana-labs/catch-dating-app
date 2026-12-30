import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import type {AdminContext} from "../../platform/access/adminAuth";
import {
  callable,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import type {AdminGetMessagingStopsCallablePayload as Read} from
  "../../platform/generated/adminGetMessagingStopsCallablePayload";
import type {AdminGetMessagingStopsCallableResponse as Stops} from
  "../../platform/generated/adminGetMessagingStopsCallableResponse";
import type {AdminUpdateMessagingStopsCallablePayload as Update} from
  "../../platform/generated/adminUpdateMessagingStopsCallablePayload";
import type {MessagingStopsDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {validateAdminGetMessagingStopsCallablePayload} from
  "../../platform/generated/validators/adminGetMessagingStopsInput";
import {validateAdminUpdateMessagingStopsCallablePayload} from
  "../../platform/generated/validators/adminUpdateMessagingStopsInput";
import {MESSAGING_STOP_ID, MESSAGING_STOPS, parseStop} from
  "../../platform/messaging/stop";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateMessagingStopsDocument} from
  "../../platform/generated/validators/messagingStopsDocument";

/** Settings → Messages: the staff stop for each channel. */
export interface MessagingStopDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof checkRateLimit;
}

const defaultDeps: MessagingStopDeps = {
  firestore: () => admin.firestore(),
  now: () => Timestamp.now(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit,
};

const path = `${MESSAGING_STOPS}/${MESSAGING_STOP_ID}`;

function view(snap: FirebaseFirestore.DocumentSnapshot): Stops {
  const stored = snap.exists ? readRecord(snap,
    validateMessagingStopsDocument) : null;
  return {
    // Read the way the senders do: a broken stop shows everything stopped.
    channels: [...parseStop(stored)],
    updatedAtMillis: stored?.updatedAt?.toMillis?.() ?? null,
    updatedByUid: stored?.updatedByUid ?? null,
  };
}

export function adminGetMessagingStopsSpec(deps = defaultDeps):
  CallableSpec<Read, AdminContext, Stops> {
  return {
    name: "adminGetMessagingStops",
    policy: adminRoles(["admin", "adminOwner", "support"]),
    input: validateAdminGetMessagingStopsCallablePayload,
    handle: async () => view(await deps.firestore().doc(path).get()),
  };
}

export function adminUpdateMessagingStopsSpec(deps = defaultDeps):
  CallableSpec<Update, AdminContext, Stops> {
  return {
    name: "adminUpdateMessagingStops",
    policy: adminRoles(["admin", "adminOwner"]),
    input: validateAdminUpdateMessagingStopsCallablePayload,
    handle: (context) => update(context, deps),
  };
}

async function update(
  {request, data, actor}: CallableContext<Update, AdminContext>,
  deps: MessagingStopDeps): Promise<Stops> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, actor.uid, "adminUpdateMessagingStops",
    {maxRequests: 20, windowMs: 60_000});
  const document: MessagingStopsDocument = {
    schemaVersion: 1,
    channels: data.channels,
    updatedAt: deps.now(),
    updatedByUid: actor.uid,
  };
  await db.runTransaction(async (tx) => {
    const before = view(await tx.get(db.doc(path)));
    tx.set(db.doc(path), document);
    setAdminAuditLogInTransaction(tx, db, actor, {
      action: "adminUpdateMessagingStops",
      targetPath: path,
      request,
      before: {channels: before.channels},
      after: {channels: document.channels},
      serverTimestamp: deps.serverTimestamp,
    });
  });
  return {channels: document.channels,
    updatedAtMillis: document.updatedAt.toMillis(), updatedByUid: actor.uid};
}

/** The deployed paths, for tests. */
export const adminGetMessagingStopsHandler = (
  request: CallableRequest<unknown>, deps = defaultDeps): Promise<Stops> =>
  runCallable(adminGetMessagingStopsSpec(deps), request);
export const adminUpdateMessagingStopsHandler = (
  request: CallableRequest<unknown>, deps = defaultDeps): Promise<Stops> =>
  runCallable(adminUpdateMessagingStopsSpec(deps), request);

export const adminGetMessagingStops = callable(adminGetMessagingStopsSpec());
export const adminUpdateMessagingStops =
  callable(adminUpdateMessagingStopsSpec());
