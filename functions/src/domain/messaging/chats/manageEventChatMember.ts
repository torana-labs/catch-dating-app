import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {EventChatMembershipDocument as Membership} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateManageEventChatMemberCallablePayload} from
  "../../../platform/generated/validators/manageEventChatMemberInput";
import type {ManageEventChatMemberCallableResponse as Result} from
  "../../../platform/generated/manageEventChatMemberCallableResponse";
import {chatHash} from "./eventChatMessageShared";
import {
  eventChatReceiptRef,
  eventChatRequestHash,
  replayEventChatReceipt,
  writeEventChatReceipt,
} from "./eventChatReceipts";
import {eventChatMembershipId, hasEventChatAdmission,
  readEventChatAccess, requireEventChatActor} from "./eventChatAccess";
import {eventGuestsAndTeam} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateEventBookingDocument} from
  "../../../platform/generated/validators/eventBookingDocument";
import {validateEventChatMembershipDocument} from
  "../../../platform/generated/validators/eventChatMembershipDocument";

interface Deps {
  db: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  rateLimit: typeof checkRateLimit;
}
const defaults: Deps = {db: () => admin.firestore(),
  now: () => Timestamp.now(), rateLimit: checkRateLimit};

/** Moderation changes the membership revision, never the event roster.
 * Reinstatement leaves the person out until they explicitly join again. */
export async function manageEventChatMemberHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults
): Promise<Result> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateManageEventChatMemberCallablePayload);
  requireEventChatActor(uid, data.expectedUid);
  if (uid === data.targetUid) {
    throw new HttpsError("invalid-argument", "Manage another member.");
  }
  const db = deps.db();
  await deps.rateLimit(db, uid, "manageEventChatMember", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const receiptRef = eventChatReceiptRef(db, "manageEventChatMember",
    chatHash(["memberManagement", uid, data.requestId]));
  const requestHash = eventChatRequestHash(uid, data.eventId,
    chatHash([data.eventId, data.targetUid, data.action,
      data.expectedRevision]));
  return db.runTransaction(async (tx) => {
    const actor = await readEventChatAccess(db, tx, data.eventId, uid);
    if (!actor.view.canManage) {
      throw new HttpsError("permission-denied", "This action is unavailable.");
    }
    const receiptSnap = await tx.get(receiptRef);
    const prior = replayEventChatReceipt(receiptSnap.data(), {
      command: "manageEventChatMember", requestHash,
      nowMillis: deps.now().toMillis()});
    if (prior) return {revision: prior.revision as number, replayed: true};
    const memberRef = db.collection("eventChatMemberships")
      .doc(eventChatMembershipId(data.eventId, data.targetUid));
    const snap = await tx.get(memberRef);
    const member = snap.exists ? readRecord(snap,
      validateEventChatMembershipDocument) : null;
    if (!member || member.uid !== data.targetUid ||
        member.eventId !== data.eventId ||
        member.organizerId !== actor.view.organizerId) {
      throw new HttpsError("permission-denied", "This member is unavailable.");
    }
    if (member.revision !== data.expectedRevision) {
      throw new HttpsError("aborted", "Member changed. Refresh and retry.");
    }
    if (data.action === "reinstate") {
      if (member.status !== "removed" && member.status !== "banned") {
        throw new HttpsError("failed-precondition", "Member is not removed.");
      }
      const [participationSnap, attendeeRows] = await Promise.all([
        tx.get(db.collection("eventBookings")
          .doc(`${data.eventId}_${data.targetUid}`)),
        tx.get(db.collection("eventAttendees")
          .where("eventId", "==", data.eventId)
          .where("linkedUid", "==", data.targetUid).limit(2)),
      ]);
      const participation = participationSnap.exists ?
        readRecord(participationSnap, validateEventBookingDocument) : null;
      const attendees = attendeeRows.docs.map((row) =>
        readRecord(row, validateEventAttendeeDocument));
      if (!hasEventChatAdmission(data.eventId, actor.view.organizerId,
        data.targetUid, participation, attendees)) {
        throw new HttpsError("permission-denied", "Admission is unavailable.");
      }
    } else if (data.action === "remove" && member.status !== "joined") {
      throw new HttpsError("failed-precondition", "Member is not joined.");
    } else if (data.action === "ban" && member.status === "banned") {
      throw new HttpsError("failed-precondition", "Member is already banned.");
    }
    const revision = member.revision + 1;
    if (!Number.isSafeInteger(revision)) {
      throw new HttpsError("failed-precondition", "Member revision exhausted.");
    }
    const now = deps.now();
    tx.set(memberRef, {...member, revision,
      status: data.action === "reinstate" ? "left" :
        data.action === "ban" ? "banned" : "removed",
      leftAt: data.action === "reinstate" ? member.leftAt : now,
      removedAt: data.action === "reinstate" ? null : now,
      removedByUid: data.action === "reinstate" ? null : uid,
      updatedAt: now} satisfies Membership);
    writeEventChatReceipt(tx, receiptRef, {command: "manageEventChatMember",
      requestHash, revision, nowMillis: now.toMillis()});
    return {revision, replayed: false};
  });
}

export const manageEventChatMember = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 20},
  {
    name: "manageEventChatMember",
    policy: eventGuestsAndTeam,
    input: validateManageEventChatMemberCallablePayload,
    handler: (request) => manageEventChatMemberHandler(request),
  },
);
