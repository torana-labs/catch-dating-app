import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {readApplicantCommunityMembership} from
  "../memberships/communityMembershipSummary";
import type {GetOrganizerApplicationDetailCallablePayload} from
  "../shared/generated/getOrganizerApplicationDetailCallablePayload";
import type {GetOrganizerApplicationDetailCallableResponse} from
  "../shared/generated/getOrganizerApplicationDetailCallableResponse";
import type {ReviewOrganizerApplicationCallablePayload} from
  "../shared/generated/reviewOrganizerApplicationCallablePayload";
import type {ReviewOrganizerApplicationCallableResponse} from
  "../shared/generated/reviewOrganizerApplicationCallableResponse";
import type {
  OrganizerApplicationDocument,
  OrganizerApplicationResponseDocument,
  OrganizerContactDocument,
} from "../shared/generated/firestoreAdminTypes";
import {
  validateGetOrganizerApplicationDetailCallablePayload,
} from
  "../shared/generated/validators/getOrganizerApplicationDetailInput";
import {
  validateReviewOrganizerApplicationCallablePayload,
} from
  "../shared/generated/validators/reviewOrganizerApplicationInput";
import {requireAuth} from "../shared/auth";
import {requireOrganizerManager} from
  "../shared/organizerManagerAuthority";
import {checkRateLimit} from "../shared/rateLimit";
import {requireDoc, validateCallableWithAjv} from "../shared/validation";
import {organizerApplicationAccess, organizerApplicationContactId} from
  "./organizerApplicationAccess";
import {applicationAdmissionContactId} from "./organizerApplicationAdmission";
import {createOrganizerContactInTransaction} from "./organizerContacts";
import {organizerContactIdentityKey} from "./organizerAudienceSecrets";
import {resolveOrganizerAudienceCoverage} from "./organizerAudienceCoverage";
import {applicationReviewRateLimit} from "./applicationReviewRateLimit";
import {organizerManagers} from "../platform/callables/policies";
import {callableWithSecrets} from "../platform/callables/callable";

type Answer = OrganizerApplicationResponseDocument["answers"][number];
interface OrganizerApplicationDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  timestamp: () => FirebaseFirestore.Timestamp;
  identitySecret?: () => string;
}

const defaultDeps: OrganizerApplicationDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  timestamp: () => admin.firestore.Timestamp.now(),
};

/** Matches a resolved source contact or a verified account identity. */
export function customerApplicationMatches(
  application: Pick<OrganizerApplicationDocument, "contactId" | "linkedUid">,
  contactId: string,
  verifiedAccountUid: string | null
): boolean {
  return application.contactId === contactId ||
    (verifiedAccountUid !== null &&
      application.linkedUid === verifiedAccountUid);
}

/** Identity may locate an application; its grant still controls its answers. */
export function customerApplicationAccountUid(
  contact: Pick<OrganizerContactDocument,
    "organizerId" | "deletedAt" | "hiddenAt" | "identityState" |
    "linkedUid"> | undefined,
  organizerId: string
): string | null {
  if (!contact || contact.organizerId !== organizerId ||
      contact.deletedAt !== null || contact.hiddenAt != null ||
      contact.identityState === "merged") {
    throw new HttpsError("not-found", "Customer not found.");
  }
  return contact.identityState === "verified" ? contact.linkedUid : null;
}

/** Gets one manager-visible application answer snapshot. */
export async function getOrganizerApplicationDetailHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerApplicationDeps = defaultDeps
): Promise<GetOrganizerApplicationDetailCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    GetOrganizerApplicationDetailCallablePayload
  >(
    request,
    validateGetOrganizerApplicationDetailCallablePayload,
    normalizeDetailPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(
    db,
    actorUid,
    "getOrganizerApplicationDetail",
    {maxRequests: 60, windowMs: 60 * 1000}
  );
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid});
  const applicationSnap = await db.collection("organizerApplications")
    .doc(data.applicationId).get();
  if (!applicationSnap.exists) {
    throw new HttpsError("not-found", "Application not found.");
  }
  const application = requireDoc<OrganizerApplicationDocument>(
    applicationSnap,
    "OrganizerApplicationDocument"
  );
  if (application.organizerId !== data.organizerId) {
    throw new HttpsError("not-found", "Application not found.");
  }
  return organizerApplicationDetail({
    db, applicationId: data.applicationId, application,
  });
}

/**
 * One application as its managers see it: the exact submitted answers of a
 * generic-form response or the immutable imported snapshot, the outreach
 * actions validated from them, the current People link and the applicant's
 * community membership. A withdrawn or unreadable response returns no
 * answers, no outreach and no membership. The callable and the
 * hostApplicationDetailViews read model share this projection; with a
 * transaction every source is read in it.
 * @param {object} params The application and where to read its sources.
 * @return {Promise<object>} The detail getOrganizerApplicationDetail returns.
 */
export async function organizerApplicationDetail(params: {
  db: FirebaseFirestore.Firestore;
  applicationId: string;
  application: OrganizerApplicationDocument;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<GetOrganizerApplicationDetailCallableResponse> {
  const {db, applicationId, application, transaction} = params;
  const read = transaction ?
    (collection: string, id: string) =>
      transaction.get(db.collection(collection).doc(id)) :
    undefined;
  const visible = await organizerApplicationAccess({
    db, applicationId, application, transaction,
  });
  return {
    organizerId: application.organizerId,
    applicationId,
    contactId: await organizerApplicationContactId({
      db, applicationId, application, read}),
    sourceResponseId: visible.sourceResponseId,
    formId: application.formId,
    formVersionId: application.formVersionId,
    targetKind: application.targetKind,
    targetId: application.targetId,
    applicantDisplayName:
      visible.accessState === "revokedParticipantGrant" ?
        "Withdrawn applicant" : application.applicantDisplayName,
    reviewStatus: application.reviewStatus,
    dataAccessState: visible.accessState,
    answers: visible.answers,
    outreach: applicationOutreach(visible.answers, visible.identity),
    reviewNote: application.reviewNote,
    assignedReviewerUid: application.assignedReviewerUid,
    submittedAtMillis: application.submittedAt.toMillis(),
    reviewedAtMillis: application.reviewedAt?.toMillis() ?? null,
    revision: application.revision,
    communityMembership:
      visible.accessState === "revokedParticipantGrant" ?
        null :
        await readApplicantCommunityMembership({
          db, organizerId: application.organizerId, application,
          tx: transaction,
        }),
  };
}

/** Applies one optimistic manager review transition. */
export async function reviewOrganizerApplicationHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerApplicationDeps = defaultDeps
): Promise<ReviewOrganizerApplicationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    ReviewOrganizerApplicationCallablePayload
  >(
    request,
    validateReviewOrganizerApplicationCallablePayload,
    normalizeReviewPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "reviewOrganizerApplication",
    applicationReviewRateLimit);
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid});
  const ref = db.collection("organizerApplications").doc(data.applicationId);
  const now = deps.timestamp();
  const initialSourceCoverage = data.reviewStatus === "approved" ?
    await resolveOrganizerAudienceCoverage({
      db, organizerId: data.organizerId, storedCoverage: null,
    }) : "partial";
  const result = await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists) {
      throw new HttpsError("not-found",
        "Application not found.");
    }
    const application = requireDoc<OrganizerApplicationDocument>(
      snapshot, "OrganizerApplicationDocument");
    if (application.organizerId !== data.organizerId) {
      throw new HttpsError("not-found", "Application not found.");
    }
    const access = await organizerApplicationAccess({
      db, applicationId: data.applicationId, application, transaction: tx,
    });
    if (application.reviewStatus === "withdrawn" ||
        access.accessState === "revokedParticipantGrant") {
      throw new HttpsError("failed-precondition",
        "This application was withdrawn or its response is unavailable.");
    }
    const replay = application.reviewStatus === data.reviewStatus &&
      application.reviewNote === data.reviewNote &&
      application.revision === data.expectedRevision + 1 &&
      (data.reviewStatus !== "approved" || application.contactId !== null);
    if (replay) {
      return {revision: application.revision,
        contactId: application.contactId,
        reviewedAtMillis: application.reviewedAt!.toMillis()};
    }
    if (application.revision !== data.expectedRevision) {
      throw new HttpsError("aborted",
        "This application changed. Reload before reviewing it.");
    }
    let contactId = application.contactId;
    if (data.reviewStatus === "approved") {
      const outreach = applicationOutreach(access.answers, access.identity);
      contactId = await applicationAdmissionContactId({
        db, transaction: tx, applicationId: data.applicationId,
        application, access, phoneE164: outreach.phoneE164,
        email: outreach.email,
      });
      await createOrganizerContactInTransaction({
        db, transaction: tx, initialSourceCoverage, contactId,
        organizerId: data.organizerId, actorUid,
        displayName: application.applicantDisplayName.slice(0, 120),
        phoneE164: outreach.phoneE164, email: outreach.email,
        initialNote: null,
        identitySecret: (deps.identitySecret ??
          (() => organizerContactIdentityKey.value()))(),
        origin: {
          kind: access.sourceResponseId ?
            "hostFormResponse" : "hostApplicationResponse",
          formId: application.formId, responseId: application.latestResponseId,
          observedAt: application.submittedAt,
        }, now,
      });
    }
    const revision = application.revision + 1;
    tx.update(ref, {
      reviewStatus: data.reviewStatus, reviewNote: data.reviewNote,
      assignedReviewerUid: actorUid, contactId, revision,
      updatedAt: now, reviewedAt: now,
      ...(data.reviewStatus === "approved" &&
        application.reviewStatus !== "approved" ?
        {approvalNotificationBasis: {revision,
          approvedAtMillis: now.toMillis()}} : {}),
    });
    return {revision, contactId, reviewedAtMillis: now.toMillis()};
  });
  return {organizerId: data.organizerId, applicationId: data.applicationId,
    reviewStatus: data.reviewStatus, ...result};
}

export function applicationOutreach(
  answers: Answer[],
  identity?: {phoneE164: string | null; email: string | null}
): GetOrganizerApplicationDetailCallableResponse["outreach"] {
  const text = (field: Answer["canonicalFieldId"]): string | null =>
    answers.find((answer) => answer.canonicalFieldId === field)
      ?.value.textValue?.trim() || null;
  const phoneE164 = normalizeE164(text("phoneNumber") ?? "") ??
    normalizeE164(identity?.phoneE164 ?? "");
  const submittedEmail = text("email")?.toLowerCase() ?? null;
  const emailCandidate = submittedEmail && isValidEmail(submittedEmail) ?
    submittedEmail : identity?.email?.trim().toLowerCase() ?? null;
  const instagram = text("instagramHandle");
  const linkedin = text("linkedinUrl");
  return {
    phoneE164,
    email: emailCandidate && isValidEmail(emailCandidate) ?
      emailCandidate : null,
    instagramUrl: safeInstagramUrl(instagram),
    linkedinUrl: safeLinkedinUrl(linkedin),
  };
}

function safeInstagramUrl(value: string | null): string | null {
  if (!value) return null;
  const handle = value.replace(/^@/, "");
  if (/^[A-Za-z0-9._]{1,30}$/.test(handle)) {
    return `https://www.instagram.com/${handle}/`;
  }
  const url = safeHttpUrl(value);
  if (!url) return null;
  try {
    const host = new URL(url).hostname.toLowerCase();
    return host === "instagram.com" || host.endsWith(".instagram.com") ?
      url : null;
  } catch {
    return null;
  }
}

function safeLinkedinUrl(value: string | null): string | null {
  const url = value ? safeHttpUrl(value) : null;
  if (!url) return null;
  try {
    const host = new URL(url).hostname.toLowerCase();
    return host === "linkedin.com" || host.endsWith(".linkedin.com") ?
      url : null;
  } catch {
    return null;
  }
}

function normalizeE164(value: string): string | null {
  const normalized = value.trim().replace(/[\s().-]/g, "");
  return /^\+[1-9][0-9]{7,14}$/.test(normalized) ? normalized : null;
}

function isValidEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function safeHttpUrl(value: string): string | null {
  try {
    const url = new URL(value);
    return url.protocol === "https:" || url.protocol === "http:" ?
      url.toString() : null;
  } catch {
    return null;
  }
}

function normalizeDetailPayload(value: unknown): unknown {
  if (!isRecord(value)) return value;
  return {
    ...value,
    organizerId: normalizedString(value.organizerId),
    applicationId: normalizedString(value.applicationId),
  };
}

function normalizeReviewPayload(value: unknown): unknown {
  if (!isRecord(value)) return value;
  return {
    ...value,
    organizerId: normalizedString(value.organizerId),
    applicationId: normalizedString(value.applicationId),
    reviewNote: normalizedNullableString(value.reviewNote),
  };
}

function normalizedString(value: unknown): unknown {
  return typeof value === "string" ? value.trim() : value;
}

function normalizedNullableString(value: unknown): unknown {
  if (typeof value !== "string") return value;
  const normalized = value.trim();
  return normalized ? normalized : null;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return Boolean(value) && typeof value === "object" && !Array.isArray(value);
}

export const reviewOrganizerApplication = callableWithSecrets(
  [organizerContactIdentityKey],
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "reviewOrganizerApplication",
    policy: organizerManagers,
    input: validateReviewOrganizerApplicationCallablePayload,
    handler: (request) => reviewOrganizerApplicationHandler(request),
  },
);
