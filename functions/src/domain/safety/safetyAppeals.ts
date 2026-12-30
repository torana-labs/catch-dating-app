import {CallableRequest, HttpsError} from
  "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import {requireAuth} from "../../platform/access/auth";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {SubmitSafetyAppealCallablePayload} from
  "../../platform/generated/submitSafetyAppealCallablePayload";
import type {SubmitSafetyAppealCallableResponse} from
  "../../platform/generated/submitSafetyAppealCallableResponse";
import type {AdminDecideSafetyAppealCallablePayload} from
  "../../platform/generated/adminDecideSafetyAppealCallablePayload";
import type {AdminDecideSafetyAppealCallableResponse} from
  "../../platform/generated/adminDecideSafetyAppealCallableResponse";
import {validateSubmitSafetyAppealCallablePayload} from
  "../../platform/generated/validators/submitSafetyAppealInput";
import {validateAdminDecideSafetyAppealCallablePayload} from
  "../../platform/generated/validators/adminDecideSafetyAppealInput";
import {
  AccountActionDeps,
  endAccountSafetyAction,
  takeAccountSafetyAction,
} from "./accountActions";
import {
  ACCOUNT_SAFETY_ACTIONS,
  safetyNotice,
  safetyNoticeRef,
} from "./accountStanding";
import {SAFETY_OPS_ROLES, safetyActorRole} from "./safetyPolicy";
import {
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminContext} from "../../platform/access/adminAuth";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateAccountSafetyActionDocument} from
  "../../platform/generated/validators/accountSafetyActionDocument";

/**
 * The account appeals one action taken against it, once. Suspended and
 * banned accounts are signed out, so their appeals arrive through support
 * (grievance@ or WhatsApp) and are recorded there.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AccountActionDeps} deps Dependencies.
 * @return {Promise<SubmitSafetyAppealCallableResponse>} Result.
 */
export async function submitSafetyAppealHandler(
  request: CallableRequest<unknown>,
  deps: AccountActionDeps
): Promise<SubmitSafetyAppealCallableResponse> {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<SubmitSafetyAppealCallablePayload>(
    request, validateSubmitSafetyAppealCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "submitSafetyAppeal",
    {maxRequests: 5, windowMs: 60 * 60_000});
  const text = payload.text.trim();
  if (!text) throw new HttpsError("invalid-argument", "Write your appeal.");
  const ref = db.collection(ACCOUNT_SAFETY_ACTIONS).doc(payload.actionId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const action = readRecordIfAny(snap, validateAccountSafetyActionDocument);
    if (!action || action.uid !== uid) {
      throw new HttpsError("not-found", "Nothing to appeal.");
    }
    if (!action.appealable || action.appeal !== null) {
      throw new HttpsError("failed-precondition",
        "This decision can be appealed once, and it already has been.");
    }
    if (action.status !== "active") {
      throw new HttpsError("failed-precondition",
        "This decision is no longer in force.");
    }
    const now = deps.now();
    tx.update(ref, {
      appeal: {
        status: "open",
        text,
        submittedAt: now,
        reviewerUid: null,
        decidedAt: null,
        decisionNote: null,
        replacementActionId: null,
      },
      updatedAt: now,
    });
  });
  return {appealed: true};
}

/**
 * Decides an appeal. The reviewer must not be the person who decided the
 * action; that is the whole review. Keep, reduce to a lighter step, or lift.
 * Policy: SAFETY_OPS_ROLES (STR-10).
 * @param {AccountActionDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminDecideSafetyAppealSpec(
  deps: AccountActionDeps):
  CallableSpec<
    AdminDecideSafetyAppealCallablePayload,
    AdminContext,
    AdminDecideSafetyAppealCallableResponse> {
  return {
    name: "adminDecideSafetyAppeal",
    policy: adminRoles(SAFETY_OPS_ROLES),
    input: validateAdminDecideSafetyAppealCallablePayload,
    handle: (context) => adminDecideSafetyAppealWork(context, deps),
  };
}

/**
 * The deployed path of adminDecideSafetyAppeal, for tests.
 * @internal Its tests call the deployed path here.
 */
export function adminDecideSafetyAppealHandler(
  request: CallableRequest<unknown>,
  deps: AccountActionDeps):
  Promise<AdminDecideSafetyAppealCallableResponse> {
  return runCallable(adminDecideSafetyAppealSpec(deps), request);
}

async function adminDecideSafetyAppealWork(
  {request, data: payload, actor: context}:
    CallableContext<AdminDecideSafetyAppealCallablePayload, AdminContext>,
  deps: AccountActionDeps):
  Promise<AdminDecideSafetyAppealCallableResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminDecideSafetyAppeal",
    {maxRequests: 20, windowMs: 60_000});
  if (payload.outcome === "reduce" && !payload.reduceTo) {
    throw new HttpsError("invalid-argument",
      "Choose the lighter step this becomes.");
  }
  const ref = db.collection(ACCOUNT_SAFETY_ACTIONS).doc(payload.actionId);
  const snap = await ref.get();
  const action = readRecordIfAny(snap, validateAccountSafetyActionDocument);
  if (!action) throw new HttpsError("not-found", "Account action not found.");
  if (action.appeal?.status !== "open") {
    throw new HttpsError("failed-precondition", "No appeal is waiting.");
  }
  if (action.decidedByUid === context.uid) {
    throw new HttpsError("permission-denied",
      "Someone who did not decide this must review the appeal.");
  }
  if (payload.outcome === "reduce") {
    const lighter = {warn: 0, restrict: 1, suspend: 2, ban: 3};
    if (lighter[payload.reduceTo!.kind] >= lighter[action.kind]) {
      throw new HttpsError("invalid-argument",
        "A reduced step must be lighter than the original.");
    }
  }

  let replacementActionId: string | null = null;
  if (payload.outcome === "reduce") {
    const reduced = await takeAccountSafetyAction(deps, {
      uid: action.uid,
      kind: payload.reduceTo!.kind,
      durationDays: payload.reduceTo!.durationDays as 7 | 30 | null,
      reasonCode: action.reasonCode,
      messageToUser: payload.messageToUser.trim(),
      caseTargetPath: null,
      resolveCase: false,
      notifyReporter: false,
      appealable: false,
      decidedByUid: context.uid,
      decidedByRole: safetyActorRole(context),
      automatic: false,
    });
    replacementActionId = reduced.actionId;
  }
  if (payload.outcome !== "keep") {
    await endAccountSafetyAction(deps, {
      actionId: action.actionId,
      status: payload.outcome === "lift" ? "lifted" : "replaced",
      endedByUid: context.uid,
      note: payload.note,
      notify: false,
    });
  }
  const now = deps.now();
  await db.runTransaction(async (tx) => {
    const current = readRecord(await tx.get(ref),
      validateAccountSafetyActionDocument);
    if (current.appeal?.status !== "open") {
      throw new HttpsError("aborted", "The appeal was decided already.");
    }
    tx.update(ref, {
      appeal: {
        ...current.appeal,
        status: payload.outcome === "keep" ? "kept" :
          payload.outcome === "lift" ? "lifted" : "reduced",
        reviewerUid: context.uid,
        decidedAt: now,
        decisionNote: payload.note,
        replacementActionId,
      },
      updatedAt: now,
    });
    const noticeId = `appeal-${action.actionId}`;
    tx.set(safetyNoticeRef(db, action.uid, noticeId), safetyNotice({
      noticeId,
      uid: action.uid,
      kind: "appealDecision",
      title: payload.outcome === "keep" ?
        "We looked at your appeal again" :
        "Your appeal changed our decision",
      body: payload.messageToUser.trim(),
      actionId: replacementActionId ?? action.actionId,
      appealable: false,
      createdAt: now,
    }));
    setAdminAuditLogInTransaction(tx, db, context, {
      action: "adminDecideSafetyAppeal",
      targetPath: `${ACCOUNT_SAFETY_ACTIONS}/${action.actionId}`,
      request,
      before: {kind: action.kind, decidedByUid: action.decidedByUid},
      after: {outcome: payload.outcome, replacementActionId},
      note: payload.note,
      serverTimestamp: deps.serverTimestamp,
    });
  });
  return {actionId: action.actionId, outcome: payload.outcome,
    replacementActionId};
}
