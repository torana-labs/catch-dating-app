import {bumpEventChatSignalIn} from "../chatSignals/eventChatSignals";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {requireDoc, validateCallableWithAjv} from "../../../platform/callables/validation";
import {readEventChatAccount, requireEventChatActor,
  requireEventChatMember} from "./eventChatAccess";
import {chatHash, chatIdentityReader, messageDefaults, messageUnavailable,
  readableChatMessage, type EventChatMessageDeps} from
  "./eventChatMessageShared";
import type {EventChatMessageDocument as Message} from
  "../../../platform/generated/firestoreAdminTypes";
import {
  eventChatReceiptRef,
  eventChatRequestHash,
  replayEventChatReceipt,
  writeEventChatReceipt,
} from "./eventChatReceipts";
import {validateActOnEventChatMessageCallablePayload} from
  "../../../platform/generated/validators/actOnEventChatMessageInput";
import type {ActOnEventChatMessageCallableResponse as Result} from
  "../../../platform/generated/actOnEventChatMessageCallableResponse";
import {prepareUserBlock} from "../../safety/safetyRecordWrites";
import {reportRateLimit, stageSafetyReport} from
  "../../safety/reporting";
import {readSafetySettings} from "../../safety/safetyPolicy";
import {eventGuestsAndTeam} from "../../../platform/callables/policies";
import type {HandlerSpec} from "../../../platform/callables/callable";

export interface MessageActionDeps extends EventChatMessageDeps {
  /** Finishes a report once it is saved (restrictAfterReport). */
  afterReport: (reportId: string) => Promise<void>;
}

/** Safety actions bind the reviewed account and immutable room message.
 * Targets never come from the client; retries never restore a block. */
export async function actOnEventChatMessageHandler(
  request: CallableRequest<unknown>,
  deps: MessageActionDeps,
): Promise<Result> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateActOnEventChatMessageCallablePayload);
  requireEventChatActor(uid, data.expectedUid);
  if ((data.action === "report") !== (data.reasonCode !== null)) {
    throw new HttpsError("invalid-argument", "Choose a reason for the report.");
  }
  const db = deps.db();
  // A report counts with the ones about a person: five a minute together.
  await (data.action === "report" ?
    deps.rateLimit(db, uid, "reportUser", reportRateLimit) :
    deps.rateLimit(db, uid, "actOnEventChatMessage", {
      maxRequests: 20, windowMs: 60 * 1000}));
  // The same hash names the report a "report" action files, so a retry past
  // the receipt's retention hits that report and fails rather than duplicating.
  const requestKey = chatHash(["messageAction", uid, data.requestId]);
  const receiptRef = eventChatReceiptRef(db, "actOnEventChatMessage",
    requestKey);
  const requestHash = eventChatRequestHash(uid, data.eventId,
    chatHash([data.eventId, data.messageId, data.action, data.reasonCode]));
  const result = await db.runTransaction(async (tx): Promise<Result> => {
    await readEventChatAccount(db, tx, uid);
    const receiptSnap = await tx.get(receiptRef);
    if (replayEventChatReceipt(receiptSnap.data(), {
      command: "actOnEventChatMessage", requestHash,
      nowMillis: deps.now().toMillis()})) {
      return {applied: true, replayed: true};
    }
    const access = await requireEventChatMember(db, tx, data.eventId, uid);
    const messageRef = db.collection("eventChatMessages").doc(data.messageId);
    const snap = await tx.get(messageRef);
    const message = snap.exists ? requireDoc<Message>(snap,
      "EventChatMessageDocument") : null;
    if (!message || !await readableChatMessage(message, data.eventId,
      access.view.organizerId, chatIdentityReader(db, tx, uid))) {
      throw messageUnavailable();
    }
    const targetUid = message.uid!;
    if (data.action === "remove" ?
      targetUid !== uid && !access.view.canManage : targetUid === uid) {
      throw new HttpsError("permission-denied", "This action is unavailable.");
    }
    const block = data.action === "block" ?
      await prepareUserBlock(tx, db, uid, targetUid) : null;
    const settings = data.action === "report" ?
      await readSafetySettings(db, tx) : null;
    const now = deps.now();
    if (settings) {
      stageSafetyReport(tx, db, db.collection("reports").doc(requestKey), {
        reporterUserId: uid,
        reporterRole: access.view.role === "host" ? "organizer" : "guest",
        targetUserId: targetUid, source: "chat",
        reasonCode: data.reasonCode!, contextId: messageRef.path,
      }, settings, now);
    } else if (block) {
      block({createdAt: now, source: "chat"});
      // The existing onBlockCreated trigger closes guest matches as well.
      // All event readers check the block edge immediately on their next read.
    } else {
      // Retain server-only evidence for safety review; every participant reader
      // and reply resolver redacts it. Account deletion later anonymizes it.
      tx.update(messageRef, {status: "removed", removedAt: now});
      bumpEventChatSignalIn(tx, db, data.eventId, "message");
    }
    writeEventChatReceipt(tx, receiptRef, {command: "actOnEventChatMessage",
      requestHash, revision: 1, nowMillis: now.toMillis()});
    return {applied: true, replayed: false};
  });
  // Also on a retry: the first try may have stopped between the two.
  if (data.action === "report") await deps.afterReport(requestKey);
  return result;
}

/** The callable, given what happens after a report (entries/chats). */
export const actOnEventChatMessageSpec = (
  afterReport: MessageActionDeps["afterReport"]
): HandlerSpec<Result> => ({
  name: "actOnEventChatMessage",
  policy: eventGuestsAndTeam,
  input: validateActOnEventChatMessageCallablePayload,
  handler: (request) =>
    actOnEventChatMessageHandler(request, {...messageDefaults, afterReport}),
});
