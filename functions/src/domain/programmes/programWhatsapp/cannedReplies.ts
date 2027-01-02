import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {hashRequest} from "../programOperationHash";
import {
  requireProgramAccess,
  requireProgramMutable,
} from "../../../platform/access/programAuthority";
import {assertOutboundContentAllowed} from
  "../../messaging/communications/outboundContentPolicy";
import type {
  ProgramWhatsappCannedReplyDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {UpsertProgramWhatsappCannedReplyCallablePayload} from
  "../../../platform/generated/upsertProgramWhatsappCannedReplyCallablePayload";
import type {ProgramWhatsappCannedReplyCallableResponse} from
  "../../../platform/generated/programWhatsappCannedReplyCallableResponse";
import {validateUpsertProgramWhatsappCannedReplyCallablePayload} from
  "../../../platform/generated/validators/upsertProgramWhatsappCannedReplyInput";
import {validateProgramWhatsappCannedReplyCallableResponse} from
  "../../../platform/generated/validators/programWhatsappCannedReplyOutput";
import {validateProgramWhatsappCannedReplyDocument} from
  "../../../platform/generated/validators/programWhatsappCannedReplyDocument";
import {
  defaultProgramInboxDeps,
  requireSavedReplyAccess,
  requireValid,
  type ProgramInboxDeps,
} from "./access";
import {
  PROGRAM_WHATSAPP_CANNED_REPLIES,
  programWhatsappCannedReplyDocId,
} from "./ids";

// Saved replies the planner sends from the inbox, one text per language.

const CANNED_LIMIT = 100;

type CannedReply = ProgramWhatsappCannedReplyDocument;

function item(reply: CannedReply):
  ProgramWhatsappCannedReplyCallableResponse["cannedReply"] {
  return {cannedReplyId: reply.cannedReplyId, label: reply.label,
    variants: reply.variants, sortOrder: reply.sortOrder,
    archived: reply.archived, revision: reply.revision};
}

export async function upsertProgramWhatsappCannedReplyHandler(
  request: CallableRequest<unknown>,
  deps: ProgramInboxDeps = defaultProgramInboxDeps,
): Promise<ProgramWhatsappCannedReplyCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    UpsertProgramWhatsappCannedReplyCallablePayload>(request,
      validateUpsertProgramWhatsappCannedReplyCallablePayload);
  const languages = data.variants.map((variant) => variant.language);
  if (new Set(languages).size !== languages.length) {
    throw new HttpsError("invalid-argument",
      "Each language can appear once in a saved reply.");
  }
  assertOutboundContentAllowed(data.variants.map((variant) => variant.text),
    "This saved reply contains language that cannot be delivered.");
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramWhatsappCannedReply",
    {maxRequests: 60, windowMs: 60 * 1000});
  const requestHash = hashRequest({op: "upsertProgramWhatsappCannedReply",
    programId: data.programId, cannedReplyId: data.cannedReplyId,
    label: data.label, variants: data.variants,
    sortOrder: data.sortOrder ?? null, archived: data.archived ?? null,
    expectedRevision: data.expectedRevision});
  const ref = db.collection(PROGRAM_WHATSAPP_CANNED_REPLIES)
    .doc(programWhatsappCannedReplyDocId(data.programId, data.cannedReplyId));
  const stored = await db.runTransaction(async (tx): Promise<CannedReply> => {
    const access = await requireProgramAccess({db, programId: data.programId,
      actorUid, now: deps.now(), transaction: tx});
    requireSavedReplyAccess(access);
    requireProgramMutable(access.program);
    const current = (await tx.get(ref)).data() as CannedReply | undefined;
    if (current && current.programId !== data.programId) {
      throw new HttpsError("not-found",
        "We couldn't find that saved reply. It may have been removed.");
    }
    if (current && current.lastRequestId === data.requestId) {
      if (current.lastRequestHash !== requestHash) {
        throw new HttpsError("failed-precondition",
          "This was already saved with different details. Refresh and try " +
            "again.");
      }
      return current;
    }
    if ((current?.revision ?? 0) !== data.expectedRevision) {
      throw new HttpsError("aborted", "Someone else changed this reply. " +
        "Close it, then open it and try again.",
      {reason: "staleRevision", revision: current?.revision ?? 0});
    }
    if (!current) {
      const count = (await tx.get(db.collection(PROGRAM_WHATSAPP_CANNED_REPLIES)
        .where("programId", "==", data.programId).limit(CANNED_LIMIT))).size;
      if (count >= CANNED_LIMIT) {
        throw new HttpsError("resource-exhausted",
          "A programme keeps at most 100 saved replies.");
      }
    }
    const nowMillis = deps.now().toMillis();
    const next: CannedReply = {
      programId: data.programId,
      organizerId: access.program.organizerId,
      cannedReplyId: data.cannedReplyId,
      label: data.label.trim(),
      variants: data.variants.map((variant) => ({language: variant.language,
        text: variant.text.trim()})),
      sortOrder: data.sortOrder ?? current?.sortOrder ?? 0,
      archived: data.archived ?? current?.archived ?? false,
      updatedByUid: actorUid,
      createdAtMillis: current?.createdAtMillis ?? nowMillis,
      updatedAtMillis: nowMillis,
      revision: (current?.revision ?? 0) + 1,
      lastRequestId: data.requestId,
      lastRequestHash: requestHash,
    };
    tx.set(ref, requireValid(validateProgramWhatsappCannedReplyDocument, next,
      "saved reply"));
    return next;
  });
  return requireValid(validateProgramWhatsappCannedReplyCallableResponse,
    {programId: data.programId, cannedReply: item(stored)}, "saved reply");
}
