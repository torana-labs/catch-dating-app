import crypto from "node:crypto";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import {requireAdminRole} from "../../platform/access/adminAuth";
import {setAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import type {
  OrganizerClaimRequestDocument,
  OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {RequestOrganizerClaimCallablePayload} from
  "../../platform/generated/requestOrganizerClaimCallablePayload";
import type {RequestOrganizerClaimCallableResponse} from
  "../../platform/generated/requestOrganizerClaimCallableResponse";
import type {AdminDecideOrganizerClaimCallablePayload} from
  "../../platform/generated/adminDecideOrganizerClaimCallablePayload";
import {
  validateAdminDecideOrganizerClaimCallablePayload,
} from
  "../../platform/generated/validators/adminDecideOrganizerClaimInput";
import {
  validateRequestOrganizerClaimCallablePayload,
} from "../../platform/generated/validators/requestOrganizerClaimInput";
import {prepareMissingAccount} from "../profiles/newAccount";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {
  activityNotificationId,
  setActivityNotificationInTransaction,
} from "../../platform/push/notifications";
import {organizerSupplyCapabilitiesFor} from
  "../../platform/access/organizerSupplyCapabilities";
import {
  assertCanBeClaimed,
  claimRequestOwnsPendingState,
  organizerClaimRequestId,
  prepareOrganizerClaimApproval,
  type PrepareClaimStep,
} from "./organizerClaimApproval";
import {phoneMatchEvidence} from "./phoneLeads/find";
import {BRAND} from "../../platform/generated/brand";

// Ops recommend a claim (adminRecommendOrganizerClaim); only the owner
// approves or rejects it.
export const claimDecisionRoles = ["admin", "adminOwner"] as const;

export interface OrganizerClaimDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  phoneMatch?: typeof phoneMatchEvidence;
  /** Sales records the claim as activity on the account. */
  prepareSalesStep: PrepareClaimStep;
}

export const claimPlatformDeps:
Omit<OrganizerClaimDeps, "prepareSalesStep"> = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
};

export interface AdminDecideOrganizerClaimResponse {
  requestId: string;
  organizerId: string;
  decision: "approve" | "reject";
  status: "approved" | "rejected";
}

export async function requestOrganizerClaimHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerClaimDeps
): Promise<RequestOrganizerClaimCallableResponse> {
  const requesterUid = requireAuth(request);
  const data = validateCallableWithAjv<RequestOrganizerClaimCallablePayload>(
    request,
    validateRequestOrganizerClaimCallablePayload,
    normalizeRequestPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, requesterUid, "requestOrganizerClaim", {
    maxRequests: 5, windowMs: 60 * 60 * 1000,
  });
  const requestId = organizerClaimRequestId(data.organizerId, requesterUid);
  const organizerRef = db.collection("organizers").doc(data.organizerId);
  const requestRef = db.collection("organizerClaimRequests").doc(requestId);
  const deletedUserRef = db.collection("deletedUsers").doc(requesterUid);
  const transitionId = crypto.randomUUID();
  const recordedAt = new Date().toISOString();

  await db.runTransaction(async (tx) => {
    // Approval needs the claimant's account, which someone who only uses
    // Catch Host does not have yet.
    const [organizerSnap, requestSnap, deletedUserSnap, stageAccount] =
      await Promise.all([
        tx.get(organizerRef),
        tx.get(requestRef),
        tx.get(deletedUserRef),
        prepareMissingAccount(tx, db, {uid: requesterUid,
          name: data.requesterName,
          verifiedPhone: request.auth?.token?.phone_number}),
      ]);
    if (deletedUserSnap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "This account cannot claim organizer listings."
      );
    }
    if (!organizerSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    const organizer = requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    );
    assertCanBeClaimed(organizer);
    if (requestSnap.exists) {
      const existing = requireDoc<OrganizerClaimRequestDocument>(
        requestSnap,
        "OrganizerClaimRequestDocument"
      );
      if (existing.status === "pending") {
        if (claimRequestOwnsPendingState(organizer, requestId)) {
          stageAccount();
          return;
        }
        throw new HttpsError(
          "failed-precondition",
          "Another organizer claim is already under review."
        );
      }
      if (existing.status === "approved") {
        throw new HttpsError(
          "failed-precondition",
          "This claim request has already been approved."
        );
      }
    }
    if (organizer.claim?.state === "claimPending") {
      throw new HttpsError(
        "failed-precondition",
        "Another organizer claim is already under review."
      );
    }
    // Shadow profiles: a claimer whose verified phone Catch already holds
    // for this organizer is marked for staff; it never approves on its own.
    const phoneMatch = await (deps.phoneMatch ?? phoneMatchEvidence)(tx, db, {
      phone: request.auth?.token?.phone_number, organizerId: data.organizerId,
    });
    const stageSalesTransition = await deps.prepareSalesStep(tx, db, {
      organizerId: data.organizerId, claimRequestId: requestId,
      transitionId, status: "requested", actorUid: requesterUid, recordedAt,
    });
    const timestamp = deps.serverTimestamp();
    stageAccount();
    tx.set(requestRef, {
      ...(phoneMatch ? {evidence: phoneMatch} : {}),
      requestId,
      organizerId: data.organizerId,
      requesterUid,
      requesterName: data.requesterName,
      requesterRole: data.requesterRole,
      businessEmail: data.businessEmail ?? null,
      businessPhone: data.businessPhone ?? null,
      proofUrls: data.proofUrls ?? [],
      message: data.message ?? null,
      status: "pending",
      createdAt: timestamp,
      updatedAt: timestamp,
      decidedAt: null,
      decidedByUid: null,
      decisionReason: null,
      previousRequestId: null,
    });
    const claim = {
      state: "claimPending",
      claimHref: organizer.claim?.claimHref ?? "/host/#founding-hosts",
      lastClaimRequestId: requestId,
    };
    const supplyCapabilities = organizerSupplyCapabilitiesFor({
      ownershipState: organizer.ownership?.state,
      claimState: claim.state,
    });
    tx.update(organizerRef, {claim, supplyCapabilities});
    stageSalesTransition();
  });
  return {requestId, status: "pending"};
}

export async function adminDecideOrganizerClaimHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerClaimDeps
): Promise<AdminDecideOrganizerClaimResponse> {
  const adminContext = requireAdminRole(request, claimDecisionRoles);
  const data = validateCallableWithAjv<
    AdminDecideOrganizerClaimCallablePayload
  >(
    request,
    validateAdminDecideOrganizerClaimCallablePayload,
    normalizeDecisionPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(
    db,
    adminContext.uid,
    "adminDecideOrganizerClaim",
    {maxRequests: 30, windowMs: 60 * 1000}
  );
  let response: AdminDecideOrganizerClaimResponse | null = null;
  const transitionId = crypto.randomUUID();
  const recordedAt = new Date().toISOString();

  await db.runTransaction(async (tx) => {
    const requestRef = db.collection("organizerClaimRequests")
      .doc(data.requestId);
    const requestSnap = await tx.get(requestRef);
    if (!requestSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that request. It may have been removed.");
    }
    const claimRequest = requireDoc<OrganizerClaimRequestDocument>(
      requestSnap,
      "OrganizerClaimRequestDocument"
    );
    if (claimRequest.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        "This claim request has already been reviewed."
      );
    }
    const organizerRef = db.collection("organizers")
      .doc(claimRequest.organizerId);
    const organizerSnap = await tx.get(organizerRef);
    const organizer = organizerSnap.exists ?
      requireDoc<OrganizerDocument>(organizerSnap, "OrganizerDocument") : null;

    if (data.decision === "reject") {
      const stageSalesTransition = await deps.prepareSalesStep(tx, db, {
        organizerId: claimRequest.organizerId, claimRequestId: data.requestId,
        transitionId, status: "rejected", actorUid: adminContext.uid,
        recordedAt,
      });
      const timestamp = deps.serverTimestamp();
      tx.set(requestRef, {
        status: "rejected",
        updatedAt: timestamp,
        decidedAt: timestamp,
        decidedByUid: adminContext.uid,
        decisionReason: data.decisionReason ?? null,
      }, {merge: true});
      if (organizer && claimRequestOwnsPendingState(
        organizer,
        data.requestId
      )) {
        const claim = {
          state: "unclaimed",
          claimHref: organizer.claim?.claimHref ?? "/host/#founding-hosts",
          lastClaimRequestId: data.requestId,
        };
        const supplyCapabilities = organizerSupplyCapabilitiesFor({
          ownershipState: organizer.ownership?.state,
          claimState: claim.state,
        });
        tx.update(organizerRef, {claim, supplyCapabilities});
      }
      setActivityNotificationInTransaction(tx, db, {
        id: activityNotificationId(
          "organizerUpdate",
          `${data.requestId}_rejected`
        ),
        uid: claimRequest.requesterUid,
        type: "organizerUpdate",
        title: "Organizer claim update",
        body: organizer?.name ?
          `${BRAND.name} could not verify the claim for ${organizer.name}.` :
          `${BRAND.name} could not verify this organizer claim.`,
        createdAt: timestamp,
        organizerId: claimRequest.organizerId,
        actorUid: adminContext.uid,
      });
      setAdminAuditLogInTransaction(tx, db, adminContext, {
        action: "adminDecideOrganizerClaim",
        targetPath: requestRef.path,
        request,
        before: {status: claimRequest.status},
        after: {
          status: "rejected",
          decision: data.decision,
          organizerId: claimRequest.organizerId,
        },
        note: data.decisionReason,
        serverTimestamp: deps.serverTimestamp,
      });
      response = {
        requestId: data.requestId,
        organizerId: claimRequest.organizerId,
        decision: "reject",
        status: "rejected",
      };
      stageSalesTransition();
      return;
    }

    if (!organizer) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    // Ownership has one writer: verified claims approve through it too.
    const stageApproval = await prepareOrganizerClaimApproval(tx, db, {
      requestId: data.requestId,
      organizerId: claimRequest.organizerId,
      requesterUid: claimRequest.requesterUid,
      organizer,
      decidedByUid: adminContext.uid,
      decisionReason: data.decisionReason ?? null,
      notificationActorUid: adminContext.uid,
      newRequest: null,
      supersedeOtherPendingClaim: false,
      transitionId,
      recordedAt,
      serverTimestamp: deps.serverTimestamp,
      prepareSalesStep: deps.prepareSalesStep,
    });
    stageApproval();
    setAdminAuditLogInTransaction(tx, db, adminContext, {
      action: "adminDecideOrganizerClaim",
      targetPath: requestRef.path,
      request,
      before: {status: claimRequest.status},
      after: {
        status: "approved",
        decision: data.decision,
        organizerId: claimRequest.organizerId,
        requesterUid: claimRequest.requesterUid,
      },
      note: data.decisionReason,
      serverTimestamp: deps.serverTimestamp,
    });
    response = {
      requestId: data.requestId,
      organizerId: claimRequest.organizerId,
      decision: "approve",
      status: "approved",
    };
  });

  if (!response) {
    throw new HttpsError("internal", "Claim decision did not complete.");
  }
  return response;
}

function normalizeRequestPayload(value: unknown): Record<string, unknown> {
  const data = isRecord(value) ? value : {};
  return {
    ...data,
    organizerId: trimString(data.organizerId),
    requesterName: trimString(data.requesterName),
    requesterRole: trimString(data.requesterRole),
    businessEmail: nullableTrimmedString(data.businessEmail),
    businessPhone: nullableTrimmedString(data.businessPhone),
    proofUrls: uniqueStrings(Array.isArray(data.proofUrls) ?
      data.proofUrls.map((url) => trimString(url)) : []),
    message: nullableTrimmedString(data.message),
  };
}

function normalizeDecisionPayload(value: unknown): Record<string, unknown> {
  const data = isRecord(value) ? value : {};
  return {
    ...data,
    requestId: trimString(data.requestId),
    decision: trimString(data.decision),
    decisionReason: nullableTrimmedString(data.decisionReason),
  };
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function trimString(value: unknown): unknown {
  return typeof value === "string" ? value.trim() : value;
}

function nullableTrimmedString(value: unknown): string | null {
  if (value == null || typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
}

function uniqueStrings(values: unknown[]): string[] {
  return [...new Set(values.filter((value): value is string =>
    typeof value === "string" && value.length > 0
  ))];
}
