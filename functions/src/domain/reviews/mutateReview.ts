import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import {moderateText} from "../safety/moderation/textFilter";
import type {
  ReviewDocument,
  EventDocument,
  EventBookingDocument,
  UserProfileDocument,
  OrganizerDocument,
  OrganizerPublicPageDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  checkIpRateLimit,
  checkRateLimit as defaultCheckRateLimit,
} from "../../platform/callables/rateLimit";
import {
  eventParticipationId,
} from "../../platform/access/relationshipDocuments";
import type {CreateEventReviewCallablePayload} from
  "../../platform/generated/createEventReviewCallablePayload";
import type {CreatePublicOrganizerReviewCallablePayload} from
  "../../platform/generated/createPublicOrganizerReviewCallablePayload";
import type {CreatePublicOrganizerReviewCallableResponse} from
  "../../platform/generated/createPublicOrganizerReviewCallableResponse";
import type {DeleteEventReviewCallablePayload} from
  "../../platform/generated/deleteEventReviewCallablePayload";
import {
  validateCreateEventReviewCallablePayload,
} from "../../platform/generated/validators/createEventReviewInput";
import {
  validateCreatePublicOrganizerReviewCallablePayload,
} from
  "../../platform/generated/validators/createPublicOrganizerReviewInput";
import {
  validateDeleteEventReviewCallablePayload,
} from "../../platform/generated/validators/deleteEventReviewInput";
import {
  validateSetReviewResponseCallablePayload,
} from "../../platform/generated/validators/setReviewResponseInput";
import {
  validateUpdateEventReviewCallablePayload,
} from "../../platform/generated/validators/updateEventReviewInput";
import type {SetReviewResponseCallablePayload} from
  "../../platform/generated/setReviewResponseCallablePayload";
import type {UpdateEventReviewCallablePayload} from
  "../../platform/generated/updateEventReviewCallablePayload";
import {normalizePayloadStrings, normalizeSingleIdPayload} from
  "../../platform/callables/callablePayloadNormalization";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {
  publicAvatarUrl,
  publicDisplayName,
} from "../../platform/profiles/profileProjection";
import {organizerHostProfiles} from
  "../../platform/access/organizerHosts";
import {organizerCan} from
  "../../platform/access/organizerPermissions";
import {assertPublicOrganizerPageEligible} from
  "../../platform/profiles/publicOrganizerPage";
import {organizerSupplyCapabilitiesFor} from
  "../../platform/access/organizerSupplyCapabilities";
import {eventGuests, organizerManagers, publicCallable, recordOwner} from
  "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";

/**
 * Moderation status for a freshly written review. If the comment or the
 * reviewer-supplied name trips the block filter, the review is held as
 * "pending" instead of "published" so it never renders on the public listing
 * nor counts toward the organizer rating until a human clears it.
 * @param {string} comment Review comment text.
 * @param {string} reviewerName Display name attached to the review.
 * @return {"published" | "pending"} Moderation status to store.
 */
function reviewModerationStatus(
  comment: string,
  reviewerName: string
): "published" | "pending" {
  const blocked = moderateText(comment).action === "block" ||
    moderateText(reviewerName).action === "block";
  return blocked ? "pending" : "published";
}

interface ReviewMutationDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp?: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  checkIpRateLimit?: (
    ip: string,
    maxRequests?: number,
    windowMs?: number
  ) => boolean;
}

const defaultDeps: ReviewMutationDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
  checkIpRateLimit,
};

export async function createEventReviewHandler(
  request: CallableRequest<unknown>,
  deps: ReviewMutationDeps = defaultDeps
): Promise<{reviewId: string}> {
  const reviewerUserId = requireAuth(request);
  const data = validateCallableWithAjv<CreateEventReviewCallablePayload>(
    request,
    validateCreateEventReviewCallablePayload,
    normalizeCreateEventReviewPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, reviewerUserId, "createEventReview", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const reviewId = eventReviewId(data.eventId, reviewerUserId);
  const reviewRef = db.collection("reviews").doc(reviewId);
  const eventRef = db.collection("events").doc(data.eventId);
  const userRef = db.collection("users").doc(reviewerUserId);
  const deletedUserRef = db.collection("deletedUsers").doc(reviewerUserId);
  const participationRef = db
    .collection("eventBookings")
    .doc(eventParticipationId(data.eventId, reviewerUserId));

  await db.runTransaction(async (tx) => {
    const [
      reviewSnap,
      eventSnap,
      userSnap,
      deletedUserSnap,
      participationSnap,
    ] = await Promise.all([
      tx.get(reviewRef),
      tx.get(eventRef),
      tx.get(userRef),
      tx.get(deletedUserRef),
      tx.get(participationRef),
    ]);

    if (reviewSnap.exists) {
      throw new HttpsError(
        "already-exists",
        "You have already reviewed this event."
      );
    }
    assertCanWriteReview(
      eventSnap,
      userSnap,
      deletedUserSnap,
      participationSnap,
      data.organizerId
    );

    const user = requireDoc<UserProfileDocument>(

      userSnap,

      "UserProfileDocument"

    );
    tx.create(reviewRef, {
      organizerId: eventOrganizerId(eventSnap),
      eventId: data.eventId,
      reviewerUserId,
      reviewerName: publicDisplayName(user),
      rating: data.rating,
      comment: data.comment,
      verificationStatus: "verified",
      source: "catchEvent",
      moderationStatus: reviewModerationStatus(
        data.comment,
        publicDisplayName(user)
      ),
      isAnonymous: false,
      submittedFromPath: null,
      createdAt: deps.serverTimestamp?.() ??
        admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return {reviewId};
}

export async function createPublicOrganizerReviewHandler(
  request: CallableRequest<unknown>,
  deps: ReviewMutationDeps = defaultDeps
): Promise<CreatePublicOrganizerReviewCallableResponse> {
  const data =
    validateCallableWithAjv<CreatePublicOrganizerReviewCallablePayload>(
      request,
      validateCreatePublicOrganizerReviewCallablePayload,
      normalizeCreatePublicOrganizerReviewPayload
    );
  return createPublicOrganizerReviewFromData(
    request,
    data,
    deps,
    "createPublicOrganizerReview"
  );
}

async function createPublicOrganizerReviewFromData(
  request: CallableRequest<unknown>,
  data: CreatePublicOrganizerReviewCallablePayload,
  deps: ReviewMutationDeps,
  rateLimitAction: "createPublicOrganizerReview"
): Promise<CreatePublicOrganizerReviewCallableResponse> {
  const db = deps.firestore();
  const reviewerUserId = request.auth?.uid ?? null;

  if (reviewerUserId) {
    await deps.checkRateLimit?.(db, reviewerUserId, rateLimitAction, {
      maxRequests: 5, windowMs: 60 * 60 * 1000,
    });
  } else {
    const ip = requesterIp(request);
    const allowed = deps.checkIpRateLimit?.(
      ip,
      5,
      60 * 60 * 1000
    ) ?? true;
    if (!allowed) {
      throw new HttpsError(
        "resource-exhausted",
        "Too many public reviews from this connection. Please try again later."
      );
    }
  }

  const organizerRef = db.collection("organizers").doc(data.organizerId);
  const pageRef = db.collection("organizerPublicPage").doc(data.organizerId);
  const reviewRef = db.collection("reviews").doc();
  const createdAt = new Date().toISOString();
  const reviewerName = publicReviewerName(data);
  const moderationStatus = reviewModerationStatus(data.comment, reviewerName);

  await db.runTransaction(async (tx) => {
    const [organizerSnap, pageSnap] = await Promise.all([
      tx.get(organizerRef), tx.get(pageRef),
    ]);
    assertCanReceivePublicReview(organizerSnap, data.submittedFromPath);
    assertHasFinishedEvent(pageSnap, Date.parse(createdAt));
    tx.create(reviewRef, {
      organizerId: data.organizerId,
      eventId: null,
      reviewerUserId,
      reviewerName,
      rating: data.rating,
      comment: data.comment,
      verificationStatus: "unverified",
      source: "publicListing",
      moderationStatus,
      isAnonymous: data.isAnonymous,
      submittedFromPath: data.submittedFromPath,
      createdAt: deps.serverTimestamp?.() ??
        admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return {
    reviewId: reviewRef.id,
    review: {
      id: reviewRef.id,
      reviewerName,
      rating: data.rating,
      comment: data.comment,
      createdAt,
      verificationStatus: "unverified",
      source: "publicListing",
      moderationStatus,
      isAnonymous: data.isAnonymous,
      ownerResponse: null,
    },
  };
}

export async function updateEventReviewHandler(
  request: CallableRequest<unknown>,
  deps: ReviewMutationDeps = defaultDeps
): Promise<{updated: boolean}> {
  const reviewerUserId = requireAuth(request);
  const data = validateCallableWithAjv<UpdateEventReviewCallablePayload>(
    request,
    validateUpdateEventReviewCallablePayload,
    normalizeUpdateEventReviewPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, reviewerUserId, "updateEventReview", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const reviewRef = db.collection("reviews").doc(data.reviewId);
  await db.runTransaction(async (tx) => {
    const reviewSnap = await tx.get(reviewRef);
    assertOwnsReview(reviewSnap, reviewerUserId);
    tx.update(reviewRef, {
      rating: data.rating,
      comment: data.comment,
      updatedAt: deps.serverTimestamp?.() ??
        admin.firestore.FieldValue.serverTimestamp(),
    });
  });

  return {updated: true};
}

export async function deleteEventReviewHandler(
  request: CallableRequest<unknown>,
  deps: ReviewMutationDeps = defaultDeps
): Promise<{deleted: boolean}> {
  const reviewerUserId = requireAuth(request);
  const data = validateCallableWithAjv<DeleteEventReviewCallablePayload>(
    request,
    validateDeleteEventReviewCallablePayload,
    normalizeSingleIdPayload("reviewId")
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, reviewerUserId, "deleteEventReview", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const reviewRef = db.collection("reviews").doc(data.reviewId);
  await db.runTransaction(async (tx) => {
    const reviewSnap = await tx.get(reviewRef);
    assertOwnsReview(reviewSnap, reviewerUserId);
    tx.delete(reviewRef);
  });

  return {deleted: true};
}

export async function setReviewResponseHandler(
  request: CallableRequest<unknown>,
  deps: ReviewMutationDeps = defaultDeps
): Promise<{updated: boolean}> {
  const hostUserId = requireAuth(request);
  const data = validateCallableWithAjv<SetReviewResponseCallablePayload>(
    request,
    validateSetReviewResponseCallablePayload,
    normalizeSetReviewResponsePayload
  );
  // The host response is published immediately, so reject blocked content
  // outright (the host can edit and resubmit) rather than holding it.
  if (moderateText(data.message).action === "block") {
    throw new HttpsError(
      "invalid-argument",
      "This response can't be posted. Please revise the wording."
    );
  }
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, hostUserId, "setReviewResponse", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const reviewRef = db.collection("reviews").doc(data.reviewId);
  const userRef = db.collection("users").doc(hostUserId);
  const deletedUserRef = db.collection("deletedUsers").doc(hostUserId);

  await db.runTransaction(async (tx) => {
    const reviewSnap = await tx.get(reviewRef);
    if (!reviewSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that review. It may have been removed.");
    }
    const review = requireDoc<ReviewDocument>(
      reviewSnap,
      "ReviewDocument"
    );
    const organizerId = review.organizerId;
    if (!organizerId) {
      throw new HttpsError(
        "failed-precondition",
        "Review organizer is missing."
      );
    }
    const organizerRef = db.collection("organizers").doc(organizerId);
    const [
      organizerSnap,
      userSnap,
      deletedUserSnap,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(userRef),
      tx.get(deletedUserRef),
    ]);
    assertCanRespondToReview(
      organizerSnap,
      userSnap,
      deletedUserSnap,
      hostUserId
    );
    const hostProfiles = organizerHostProfiles(requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    ));
    const user = requireDoc<UserProfileDocument>(
      userSnap,
      "UserProfileDocument"
    );
    const existingResponse = responseRecord(review.ownerResponse);
    const hostProfile = hostProfiles
      .find((profile) => profile.uid === hostUserId);
    const timestamp = deps.serverTimestamp?.() ??
      admin.firestore.FieldValue.serverTimestamp();

    tx.update(reviewRef, {
      ownerResponse: {
        hostUserId,
        hostName: hostProfile?.displayName ?? publicDisplayName(user),
        hostAvatarUrl: hostProfile?.avatarUrl ?? publicAvatarUrl(user),
        message: data.message,
        createdAt: existingResponse?.createdAt ?? timestamp,
        updatedAt: timestamp,
      },
    });
  });

  return {updated: true};
}

function normalizeCreateEventReviewPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: ["organizerId", "eventId", "comment"],
  });
}

function normalizeCreatePublicOrganizerReviewPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: [
      "organizerId",
      "comment",
      "reviewerName",
      "submittedFromPath",
    ],
  });
}

function normalizeUpdateEventReviewPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: ["reviewId", "comment"],
  });
}

function normalizeSetReviewResponsePayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: ["reviewId", "message"],
  });
}

function assertCanWriteReview(
  eventSnap: FirebaseFirestore.DocumentSnapshot,
  userSnap: FirebaseFirestore.DocumentSnapshot,
  deletedUserSnap: FirebaseFirestore.DocumentSnapshot,
  participationSnap: FirebaseFirestore.DocumentSnapshot,
  organizerId: string
) {
  if (deletedUserSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "This account cannot write reviews."
    );
  }
  if (!userSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that profile. It may have been removed.");
  }
  if (!eventSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that event. It may have been removed.");
  }

  const event = requireDoc<EventDocument>(

    eventSnap,

    "EventDocument"

  );
  if (event.organizerId !== organizerId) {
    throw new HttpsError(
      "failed-precondition",
      "This review does not match the organizer."
    );
  }
  if (!participationSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "Only attended attendees can review an event."
    );
  }

  const participation = requireDoc<EventBookingDocument>(
    participationSnap,
    "EventBookingDocument"
  );
  if (participation.status !== "attended") {
    throw new HttpsError(
      "failed-precondition",
      "Only attended attendees can review an event."
    );
  }
}

function eventOrganizerId(
  eventSnap: FirebaseFirestore.DocumentSnapshot
): string {
  const event = eventSnap.data() as {organizerId?: unknown} | undefined;
  if (typeof event?.organizerId === "string") return event.organizerId;
  throw new HttpsError("failed-precondition", "Event organizer is missing.");
}

function assertCanReceivePublicReview(
  organizerSnap: FirebaseFirestore.DocumentSnapshot,
  submittedFromPath: string | null
) {
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that organizer. It may have been removed.");
  }
  const organizer = requireDoc<OrganizerDocument>(
    organizerSnap,
    "OrganizerDocument"
  );
  assertPublicOrganizerPageEligible(organizer, {pagePath: submittedFromPath});
  const {reviewPolicy} = organizerSupplyCapabilitiesFor({
    ownershipState: organizer.ownership?.state,
    claimState: organizer.claim?.state,
  });
  if (reviewPolicy !== "after_event_end") {
    throw new HttpsError(
      "failed-precondition",
      "Only people who went to one of this organizer's events can review them."
    );
  }
}

/**
 * An open review needs an event that is over (supply rule R7), read from the
 * same page the visitor is on.
 * @param {FirebaseFirestore.DocumentSnapshot} pageSnap Public organizer page.
 * @param {number} now Current time in milliseconds.
 * @return {void}
 */
function assertHasFinishedEvent(
  pageSnap: FirebaseFirestore.DocumentSnapshot,
  now: number
) {
  const page = pageSnap.data() as
    OrganizerPublicPageDocument | undefined;
  const finished = [
    ...page?.pastMoments ?? [], ...page?.upcomingEvents ?? [],
  ].some((item) =>
    Date.parse(item.event.endTime ?? item.event.startTime) < now);
  if (!finished) {
    throw new HttpsError(
      "failed-precondition",
      "Reviews open once one of this organizer's events has finished."
    );
  }
}

function assertOwnsReview(
  reviewSnap: FirebaseFirestore.DocumentSnapshot,
  reviewerUserId: string
) {
  if (!reviewSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that review. It may have been removed.");
  }
  const review = requireDoc<ReviewDocument>(
    reviewSnap,
    "ReviewDocument"
  );
  if (review.reviewerUserId !== reviewerUserId) {
    throw new HttpsError(
      "permission-denied",
      "Only the review author can change this review."
    );
  }
}

function assertCanRespondToReview(
  organizerSnap: FirebaseFirestore.DocumentSnapshot,
  userSnap: FirebaseFirestore.DocumentSnapshot,
  deletedUserSnap: FirebaseFirestore.DocumentSnapshot,
  hostUserId: string,
) {
  if (deletedUserSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "This account cannot respond to reviews."
    );
  }
  if (!userSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that profile. It may have been removed.");
  }
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that organizer. It may have been removed.");
  }
  const canRespond = organizerCan(
    requireDoc<OrganizerDocument>(organizerSnap, "OrganizerDocument"),
    hostUserId, "page"
  );
  if (!canRespond) {
    throw new HttpsError(
      "permission-denied",
      "Only the organizer team can respond to this review."
    );
  }
}

function responseRecord(value: unknown): Record<string, unknown> | null {
  if (typeof value !== "object" || value === null || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, unknown>;
}

function eventReviewId(eventId: string, reviewerUserId: string): string {
  return `${eventId}~${reviewerUserId}`;
}

function publicReviewerName(data: {
  isAnonymous: boolean;
  reviewerName: string;
}) {
  if (data.isAnonymous) return "Anonymous reviewer";
  const name = data.reviewerName.trim();
  if (!name) {
    throw new HttpsError(
      "invalid-argument",
      "Name is required unless the review is anonymous."
    );
  }
  return name;
}

function requesterIp(request: CallableRequest<unknown>): string {
  const rawRequest = request.rawRequest as
    | {ip?: string; headers?: Record<string, string | string[] | undefined>}
    | undefined;
  const forwarded = rawRequest?.headers?.["x-forwarded-for"];
  const forwardedIp = Array.isArray(forwarded) ? forwarded[0] : forwarded;
  return rawRequest?.ip ?? forwardedIp?.split(",")[0]?.trim() ?? "unknown";
}

export const createEventReview = callable({
  name: "createEventReview",
  policy: eventGuests,
  input: validateCreateEventReviewCallablePayload,
  handler: (request) => createEventReviewHandler(request),
});

export const createPublicOrganizerReview = callable({
  name: "createPublicOrganizerReview",
  policy: publicCallable("anyone can review an organizer's public page"),
  input: validateCreatePublicOrganizerReviewCallablePayload,
  handler: (request) => createPublicOrganizerReviewHandler(request),
});

export const updateEventReview = callable({
  name: "updateEventReview",
  policy: recordOwner,
  input: validateUpdateEventReviewCallablePayload,
  handler: (request) => updateEventReviewHandler(request),
});

export const deleteEventReview = callable({
  name: "deleteEventReview",
  policy: recordOwner,
  input: validateDeleteEventReviewCallablePayload,
  handler: (request) => deleteEventReviewHandler(request),
});

export const setReviewResponse = callable({
  name: "setReviewResponse",
  policy: organizerManagers,
  input: validateSetReviewResponseCallablePayload,
  handler: (request) => setReviewResponseHandler(request),
});
