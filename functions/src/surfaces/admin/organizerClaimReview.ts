import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {
  OrganizerClaimRequestDocument,
  OrganizerDocument,
  UserProfileDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {requireAdminRole} from "../../platform/access/adminAuth";
import {adminRoles} from "../../platform/callables/policies";
import {callable, checkedByHandler} from "../../platform/callables/callable";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerClaimRequestDocument} from
  "../../platform/generated/validators/organizerClaimRequestDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";

const claimReviewRoles = ["admin", "adminOwner", "support"] as const;
const claimRequestIdPattern = /^[A-Za-z0-9_-]{1,200}$/u;

export interface AdminOrganizerClaimListRow {
  requestId: string;
  targetPath: string;
  organizerId: string;
  requesterUid: string;
  requesterName: string;
  requesterRole: string;
  contact: string | null;
  proofCount: number;
  status: string;
  createdAt: string | null;
}

export interface AdminGetOrganizerClaimRequestDetailsPayload {
  requestId: string;
}

export interface AdminOrganizerClaimRequestDetails
  extends AdminOrganizerClaimListRow {
  businessEmail: string | null;
  businessPhone: string | null;
  proofUrls: string[];
  message: string | null;
  updatedAt: string | null;
  requesterProfile: {
    exists: boolean;
    profileComplete: boolean;
  };
  /**
   * Set when the claimer's verified phone matched a phone Catch held for this
   * organizer (shadow profiles). A hint for review, never proof on its own:
   * a weak source is often a venue's or a shared line.
   */
  phoneMatch: {
    sources: string[];
    strength: "strong" | "medium" | "weak";
  } | null;
  organizer: {
    exists: boolean;
    name: string | null;
    claimState: string | null;
    ownershipState: string | null;
    ownerUserId: string | null;
    canonicalPath: string | null;
  };
}

export interface AdminGetOrganizerClaimRequestDetailsResponse {
  request: AdminOrganizerClaimRequestDetails;
}

interface OrganizerClaimReviewDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: OrganizerClaimReviewDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  checkRateLimit: defaultCheckRateLimit,
};

export async function adminGetOrganizerClaimRequestDetailsHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerClaimReviewDeps = defaultDeps
): Promise<AdminGetOrganizerClaimRequestDetailsResponse> {
  const adminContext = requireAdminRole(request, claimReviewRoles);
  const payload = normalizeOrganizerClaimDetailsPayload(request.data);
  const db = deps.firestore();
  await deps.checkRateLimit?.(
    db,
    adminContext.uid,
    "adminGetOrganizerClaimRequestDetails",
    {maxRequests: 60, windowMs: 60 * 1000}
  );
  const requestRef = db.collection("organizerClaimRequests")
    .doc(payload.requestId);
  const requestSnapshot = await requestRef.get();
  if (!requestSnapshot.exists) {
    throw new HttpsError("not-found", "Organizer claim request not found.");
  }
  const claimRequest = readRecord(requestSnapshot,
    validateOrganizerClaimRequestDocument);
  const [organizerSnapshot, requesterSnapshot] = await Promise.all([
    db.collection("organizers").doc(claimRequest.organizerId).get(),
    db.collection("users").doc(claimRequest.requesterUid).get(),
  ]);
  const organizer = organizerSnapshot.exists ?
    readRecord(organizerSnapshot, validateOrganizerDocument) :
    null;
  const requester = requesterSnapshot.exists ?
    readRecord(requesterSnapshot, validateUserProfileDocument) :
    null;
  return {
    request: claimDetails(payload.requestId, claimRequest, organizer,
      requester),
  };
}

export function normalizeOrganizerClaimDetailsPayload(
  data: unknown
): AdminGetOrganizerClaimRequestDetailsPayload {
  if (!isRecord(data)) {
    throw new HttpsError("invalid-argument", "Expected an object payload.");
  }
  const requestId = stringValue(data.requestId);
  if (!requestId || !claimRequestIdPattern.test(requestId)) {
    throw new HttpsError(
      "invalid-argument",
      "A valid organizer claim request id is required."
    );
  }
  return {requestId};
}

function claimListRow(
  requestId: string,
  data: FirebaseFirestore.DocumentData
): AdminOrganizerClaimListRow {
  return {
    requestId,
    targetPath: `organizerClaimRequests/${requestId}`,
    organizerId: stringValue(data.organizerId) ?? "unknown",
    requesterUid: stringValue(data.requesterUid) ?? "unknown",
    requesterName: stringValue(data.requesterName) ?? "Unknown requester",
    requesterRole: stringValue(data.requesterRole) ?? "unknown",
    contact: stringValue(data.businessEmail) ??
      stringValue(data.businessPhone) ??
      null,
    proofCount: stringArray(data.proofUrls).length,
    status: stringValue(data.status) ?? "unknown",
    createdAt: isoFromTimestamp(data.createdAt),
  };
}

function claimDetails(
  requestId: string,
  claimRequest: OrganizerClaimRequestDocument,
  organizer: OrganizerDocument | null,
  requester: UserProfileDocument | null
): AdminOrganizerClaimRequestDetails {
  return {
    ...claimListRow(requestId, claimRequest),
    businessEmail: stringValue(claimRequest.businessEmail),
    businessPhone: stringValue(claimRequest.businessPhone),
    proofUrls: stringArray(claimRequest.proofUrls),
    message: stringValue(claimRequest.message),
    updatedAt: isoFromTimestamp(claimRequest.updatedAt),
    requesterProfile: {
      exists: requester !== null,
      profileComplete: requester?.profileComplete === true,
    },
    phoneMatch: phoneMatchFor(claimRequest),
    organizer: {
      exists: organizer !== null,
      name: stringValue(organizer?.name),
      claimState: stringValue(organizer?.claim?.state),
      ownershipState: stringValue(organizer?.ownership?.state),
      ownerUserId: stringValue(organizer?.ownerUserId),
      canonicalPath: stringValue(organizer?.publicPage?.canonicalPath),
    },
  };
}

function phoneMatchFor(
  claimRequest: OrganizerClaimRequestDocument
): AdminOrganizerClaimRequestDetails["phoneMatch"] {
  const evidence = (claimRequest as {evidence?: unknown}).evidence;
  if (!isRecord(evidence) || evidence.kind !== "phone_match") return null;
  const strength = evidence.strength;
  if (strength !== "strong" && strength !== "medium" && strength !== "weak") {
    return null;
  }
  return {sources: stringArray(evidence.sources), strength};
}

function isoFromTimestamp(value: unknown): string | null {
  if (value instanceof Date && Number.isFinite(value.getTime())) {
    return value.toISOString();
  }
  if (isRecord(value) && typeof value.toDate === "function") {
    const date = value.toDate();
    return date instanceof Date && Number.isFinite(date.getTime()) ?
      date.toISOString() :
      null;
  }
  if (typeof value === "string" && Number.isFinite(Date.parse(value))) {
    return new Date(value).toISOString();
  }
  return null;
}

function stringArray(value: unknown): string[] {
  return Array.isArray(value) ?
    value.filter((item): item is string => typeof item === "string") :
    [];
}

function stringValue(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const normalized = value.trim();
  return normalized.length > 0 ? normalized : null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export const adminGetOrganizerClaimRequestDetails = callable({
  name: "adminGetOrganizerClaimRequestDetails",
  policy: adminRoles(claimReviewRoles),
  input: checkedByHandler,
  handler: (request) => adminGetOrganizerClaimRequestDetailsHandler(request),
});
