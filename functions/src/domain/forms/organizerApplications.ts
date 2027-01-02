import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {readApplicantCommunityMembership} from
  "./memberships/communityMembershipSummary";
import type {GetOrganizerApplicationDetailCallableResponse} from
  "../../platform/generated/getOrganizerApplicationDetailCallableResponse";
import type {ReviewOrganizerApplicationCallablePayload} from
  "../../platform/generated/reviewOrganizerApplicationCallablePayload";
import type {ReviewOrganizerApplicationCallableResponse} from
  "../../platform/generated/reviewOrganizerApplicationCallableResponse";
import type {
  OrganizerApplicationDocument,
  OrganizerApplicationResponseDocument,
  OrganizerContactDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  validateReviewOrganizerApplicationCallablePayload,
} from
  "../../platform/generated/validators/reviewOrganizerApplicationInput";
import {requireAuth} from "../../platform/access/auth";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {organizerApplicationAccess, organizerApplicationContactId} from
  "./organizerApplicationAccess";
import type {OrganizerApplicationAccess} from "./organizerApplicationAccess";
import {applicationAdmissionContactId} from "./organizerApplicationAdmission";
import {createOrganizerContactInTransaction} from "../audience/organizerContacts";
import {organizerContactIdentityKey} from "../audience/organizerAudienceSecrets";
import {resolveOrganizerAudienceCoverage} from "../audience/organizerAudienceCoverage";
import {applicationPileField, waitsForAnswer} from "./applicationPile";
import {applicationReviewRateLimit} from "./applicationReviewRateLimit";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithSecrets} from "../../platform/callables/callable";

type Answer = OrganizerApplicationResponseDocument["answers"][number];
export interface OrganizerApplicationDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  timestamp: () => FirebaseFirestore.Timestamp;
  identitySecret?: () => string;
}

export const organizerApplicationDeps: OrganizerApplicationDeps = {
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
    throw new HttpsError("not-found",
      "We couldn't find that person. They may have been removed.");
  }
  return contact.identityState === "verified" ? contact.linkedUid : null;
}

/**
 * One application as its managers see it: the exact submitted answers of a
 * generic-form response or the immutable imported snapshot, the outreach
 * actions validated from them, the current People link and the applicant's
 * community membership. A withdrawn or unreadable response returns no
 * answers, no outreach and no membership.
 * @param {object} params The application and the transaction every source is
 *     read in.
 * @return {Promise<object>} The detail hostApplicationDetailViews holds.
 */
export async function organizerApplicationDetail(params: {
  db: FirebaseFirestore.Firestore;
  applicationId: string;
  application: OrganizerApplicationDocument;
  transaction: FirebaseFirestore.Transaction;
}): Promise<GetOrganizerApplicationDetailCallableResponse> {
  const {db, applicationId, application, transaction} = params;
  const read = (collection: string, id: string) =>
    transaction.get(db.collection(collection).doc(id));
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
    ...(visible.accessState === "revokedParticipantGrant" ? {} :
      applicationPileField(application)),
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
  deps: OrganizerApplicationDeps = organizerApplicationDeps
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
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "guests"});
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
        "We couldn't find that application. It may have been removed.");
    }
    const application = requireDoc<OrganizerApplicationDocument>(
      snapshot, "OrganizerApplicationDocument");
    if (application.organizerId !== data.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that application. It may have been removed.");
    }
    const access = await organizerApplicationAccess({
      db, applicationId: data.applicationId, application, transaction: tx,
    });
    if (application.reviewStatus === "withdrawn" ||
        access.accessState === "revokedParticipantGrant") {
      throw new HttpsError("failed-precondition",
        "This application was withdrawn or its response is unavailable.");
    }
    const reviewNote = data.reviewNote === undefined ?
      application.reviewNote : data.reviewNote;
    const replay = application.reviewStatus === data.reviewStatus &&
      application.reviewNote === reviewNote &&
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
    return writeApplicationAnswer({
      db, tx, ref, application, access, actorUid, now, initialSourceCoverage,
      reviewStatus: data.reviewStatus, reviewNote,
      identitySecret: deps.identitySecret,
    });
  });
  return {organizerId: data.organizerId, applicationId: data.applicationId,
    reviewStatus: data.reviewStatus, ...result};
}

/**
 * Writes one answer after its checks: an approved person is added to People
 * and is told as the event's settings say, and an answered one leaves the
 * team's piles.
 */
export async function writeApplicationAnswer(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  ref: FirebaseFirestore.DocumentReference;
  application: OrganizerApplicationDocument;
  access: OrganizerApplicationAccess;
  actorUid: string;
  now: FirebaseFirestore.Timestamp;
  initialSourceCoverage:
    Awaited<ReturnType<typeof resolveOrganizerAudienceCoverage>>;
  reviewStatus: ReviewOrganizerApplicationCallablePayload["reviewStatus"];
  reviewNote: string | null;
  identitySecret?: () => string;
}): Promise<{revision: number; contactId: string | null;
  reviewedAtMillis: number}> {
  const {db, tx, ref, application, access, actorUid, now, reviewStatus} =
    params;
  const {organizerId} = application;
  let contactId = application.contactId;
  if (reviewStatus === "approved") {
    const outreach = applicationOutreach(access.answers, access.identity);
    contactId = await applicationAdmissionContactId({
      db, transaction: tx, applicationId: ref.id,
      application, access, phoneE164: outreach.phoneE164,
      email: outreach.email,
    });
    await createOrganizerContactInTransaction({
      db, transaction: tx, contactId, organizerId, actorUid,
      initialSourceCoverage: params.initialSourceCoverage,
      displayName: application.applicantDisplayName.slice(0, 120),
      phoneE164: outreach.phoneE164, email: outreach.email,
      initialNote: null,
      identitySecret: (params.identitySecret ??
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
    reviewStatus, reviewNote: params.reviewNote,
    assignedReviewerUid: actorUid, contactId, revision,
    updatedAt: now, reviewedAt: now,
    // Answered, so out of the team's piles.
    ...(application.pile && !waitsForAnswer({reviewStatus}) ?
      {pile: null} : {}),
    ...(reviewStatus === "approved" &&
      application.reviewStatus !== "approved" ?
      {approvalNotificationBasis: {revision,
        approvedAtMillis: now.toMillis()}} : {}),
  });
  return {revision, contactId, reviewedAtMillis: now.toMillis()};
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

function normalizeReviewPayload(value: unknown): unknown {
  if (!isRecord(value)) return value;
  return {
    ...value,
    organizerId: normalizedString(value.organizerId),
    applicationId: normalizedString(value.applicationId),
    ...(value.reviewNote === undefined ? {} :
      {reviewNote: normalizedNullableString(value.reviewNote)}),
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
