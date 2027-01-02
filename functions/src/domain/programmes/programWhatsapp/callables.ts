/* firestore-index: programWhatsappMessages (
  programId:ASCENDING,
  threadId:ASCENDING,
  createdAtMillis:DESCENDING
) */
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  requireProgramAccess,
  requireProgramMutable,
} from "../../../platform/access/programAuthority";
import type {GetProgramWhatsappThreadCallablePayload} from
  "../../../platform/generated/getProgramWhatsappThreadCallablePayload";
import type {SendProgramWhatsappReplyCallablePayload} from
  "../../../platform/generated/sendProgramWhatsappReplyCallablePayload";
import type {ProgramWhatsappReplyCallableResponse} from
  "../../../platform/generated/programWhatsappReplyCallableResponse";
import type {ProgramWhatsappThreadHandlingCallableResponse} from
  "../../../platform/generated/programWhatsappThreadHandlingCallableResponse";
import {validateGetProgramWhatsappThreadCallablePayload} from
  "../../../platform/generated/validators/getProgramWhatsappThreadInput";
import {validateSendProgramWhatsappReplyCallablePayload} from
  "../../../platform/generated/validators/sendProgramWhatsappReplyInput";
import {validateProgramWhatsappReplyCallableResponse} from
  "../../../platform/generated/validators/programWhatsappReplyOutput";
import {validateProgramWhatsappThreadHandlingCallableResponse} from
  "../../../platform/generated/validators/programWhatsappThreadHandlingOutput";
import {
  metaWhatsappAppSecret,
  organizerWhatsappAccessTokens,
} from "../../messaging/organizerMessagingSetup";
import {
  defaultProgramInboxDeps,
  requireInboxAccess,
  requireValid,
  type ProgramInboxDeps,
} from "./access";
import {updateProgramAssistantSettingsHandler} from "./assistantSettings";
import {upsertProgramWhatsappCannedReplyHandler} from "./cannedReplies";
import {setProgramWhatsappThreadHandlingHandler} from "./handling";
import {PROGRAM_WHATSAPP_THREADS} from "./ids";
import {
  defaultProgramReplyDeps,
  sendProgramWhatsappText,
  type ProgramReplyDeps,
} from "./replies";
import {readThread, requireValidThread, type ProgramThread} from
  "./threads";
import {programTeam} from "../../../platform/callables/policies";
import {callableAsWhatsappReader, callableWithLimits} from
  "../../../platform/callables/callable";
import {validateSetProgramWhatsappThreadHandlingCallablePayload} from
  "../../../platform/generated/validators/setProgramWhatsappThreadHandlingInput";
import {validateUpsertProgramWhatsappCannedReplyCallablePayload} from
  "../../../platform/generated/validators/upsertProgramWhatsappCannedReplyInput";
import {validateUpdateProgramAssistantSettingsCallablePayload} from
  "../../../platform/generated/validators/updateProgramAssistantSettingsInput";

// The reply command and the mark-read command. The planner inbox reads
// programWhatsappThreadViews and a thread's programWhatsappMessages through
// listeners (see threadViews.ts).

/**
 * Marks one thread read: the write half of opening a thread, now that the
 * thread and its messages are read through listeners. Managers and the
 * staff who talk to guests (communications and guest relations); an
 * archived programme stays read-only, so the call changes nothing there.
 * Answers with the thread's handling and revision.
 */
export async function markProgramWhatsappThreadReadHandler(
  request: CallableRequest<unknown>,
  deps: ProgramInboxDeps = defaultProgramInboxDeps,
): Promise<ProgramWhatsappThreadHandlingCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    GetProgramWhatsappThreadCallablePayload>(request,
      validateGetProgramWhatsappThreadCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "markProgramWhatsappThreadRead",
    {maxRequests: 120, windowMs: 60 * 1000});
  const ref = db.collection(PROGRAM_WHATSAPP_THREADS).doc(data.threadId);
  const thread = await db.runTransaction(async (tx): Promise<ProgramThread> => {
    const access = await requireProgramAccess({db, programId: data.programId,
      actorUid, now: deps.now(), transaction: tx});
    requireInboxAccess(access);
    const live = readThread(await tx.get(ref), data.programId);
    if (!live || live.organizerId !== access.program.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that conversation. It may have been removed.");
    }
    if (live.unreadCount === 0 || access.program.status === "archived") {
      return live;
    }
    const next = {...live, unreadCount: 0,
      updatedAtMillis: deps.now().toMillis(), revision: live.revision + 1};
    tx.set(ref, requireValidThread(next));
    return next;
  });
  return requireValid(validateProgramWhatsappThreadHandlingCallableResponse, {
    programId: data.programId, threadId: data.threadId,
    handledBy: thread.handledBy, state: thread.state,
    revision: thread.revision,
  }, "thread read state");
}

export async function sendProgramWhatsappReplyHandler(
  request: CallableRequest<unknown>,
  deps: ProgramInboxDeps & ProgramReplyDeps = {
    ...defaultProgramInboxDeps, ...defaultProgramReplyDeps},
): Promise<ProgramWhatsappReplyCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    SendProgramWhatsappReplyCallablePayload>(request,
      validateSendProgramWhatsappReplyCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "sendProgramWhatsappReply",
    {maxRequests: 30, windowMs: 60 * 1000});
  const access = await requireProgramAccess({db, programId: data.programId,
    actorUid, now: deps.now()});
  requireInboxAccess(access);
  requireProgramMutable(access.program);
  const result = await sendProgramWhatsappText(deps, {
    programId: data.programId, threadId: data.threadId,
    text: data.text.trim(), idempotencyKey: data.idempotencyKey,
    author: "planner", actorUid, runId: null,
    cannedReplyId: data.cannedReplyId ?? null,
    expectedLastInboundAtMillis: data.expectedLastInboundAtMillis,
  });
  return requireValid(validateProgramWhatsappReplyCallableResponse, result,
    "WhatsApp reply");
}

const callableLimits = {timeoutSeconds: 60, maxInstances: 20};

export const markProgramWhatsappThreadRead = callableWithLimits(
  callableLimits,
  {
    name: "markProgramWhatsappThreadRead",
    policy: programTeam,
    input: validateGetProgramWhatsappThreadCallablePayload,
    handler: (request) => markProgramWhatsappThreadReadHandler(request),
  },
);

export const sendProgramWhatsappReply = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  callableLimits,
  {
    name: "sendProgramWhatsappReply",
    policy: programTeam,
    input: validateSendProgramWhatsappReplyCallablePayload,
    handler: (request) => sendProgramWhatsappReplyHandler(request),
  },
);

export const setProgramWhatsappThreadHandling = callableWithLimits(
  callableLimits,
  {
    name: "setProgramWhatsappThreadHandling",
    policy: programTeam,
    input: validateSetProgramWhatsappThreadHandlingCallablePayload,
    handler: (request) => setProgramWhatsappThreadHandlingHandler(request),
  },
);

export const upsertProgramWhatsappCannedReply = callableWithLimits(
  callableLimits,
  {
    name: "upsertProgramWhatsappCannedReply",
    policy: programTeam,
    input: validateUpsertProgramWhatsappCannedReplyCallablePayload,
    handler: (request) => upsertProgramWhatsappCannedReplyHandler(request),
  },
);

export const updateProgramAssistantSettings = callableWithLimits(
  callableLimits,
  {
    name: "updateProgramAssistantSettings",
    policy: programTeam,
    input: validateUpdateProgramAssistantSettingsCallablePayload,
    handler: (request) => updateProgramAssistantSettingsHandler(request),
  },
);
