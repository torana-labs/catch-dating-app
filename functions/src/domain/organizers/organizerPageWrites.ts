import type {
  OrganizerClaimRequestDocument,
  OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {organizerRelationshipId} from "../../platform/access/relationshipDocuments";
import {organizerRouteReservationId} from "./organizerPublishingGuards";

/**
 * Organizers-owned writes to organizers/{organizerId} and the records beside
 * it, for the callers that decide them: Admin edits and indexes a page,
 * Supply publishes and suspends one, the owner page sets its links, notes and
 * photo order, reviews refresh its rating, and an unused try-it workspace is
 * removed. Every function but the review totals stages its write on the
 * caller's transaction, so the caller's order and atomicity are unchanged.
 */
type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;
type Patch = FirebaseFirestore.UpdateData<FirebaseFirestore.DocumentData>;

const organizerRef = (db: Db, organizerId: string) =>
  db.collection("organizers").doc(organizerId);

/** Stages a new organizer; the write fails if the id is taken. */
export function stageNewOrganizer(tx: Tx, db: Db, organizerId: string,
  organizer: OrganizerDocument): void {
  tx.create(organizerRef(db, organizerId), organizer);
}

/** Stages reviewed details: an Admin edit or an imported page. */
export function stageOrganizerDetails(tx: Tx, db: Db, organizerId: string,
  patch: Patch): void {
  tx.update(organizerRef(db, organizerId), patch);
}

/** Stages Admin's decision on whether search engines may list the page. */
export function stageOrganizerIndexReview(tx: Tx, db: Db, params: {
  organizerId: string;
  indexStatus: string;
  publishStatus: string;
  robots: string;
  review: {reviewedAt: FirebaseFirestore.FieldValue; reviewedByUid: string;
    checklist: unknown; reviewNote: string | null};
  adminSearch: unknown;
}): void {
  const {organizerId, indexStatus, publishStatus, robots, review} = params;
  tx.update(organizerRef(db, organizerId), {
    "publicPage.indexStatus": indexStatus,
    "publicPage.publishStatus": publishStatus,
    "publicPage.robots": robots,
    "publicPage.indexReview": {
      reviewedAt: review.reviewedAt,
      reviewedByUid: review.reviewedByUid,
      indexStatus,
      checklist: review.checklist,
      reviewNote: review.reviewNote,
    },
    "adminSearch": params.adminSearch,
  });
}

/** Takes the page off the site, out of search and every format page count. */
export function stageOrganizerSuspension(tx: Tx, db: Db,
  organizerId: string): void {
  tx.update(organizerRef(db, organizerId), {
    "publicPage.publishStatus": "suppressed",
    "publicPage.indexStatus": "noindex",
    "publicPage.robots": "noindex, follow",
  });
}

/** Stages the owner's own page links. */
export function stageOrganizerOwnerLinks(tx: Tx, db: Db, organizerId: string,
  ownerLinks: OrganizerDocument["ownerLinks"]): void {
  tx.update(organizerRef(db, organizerId), {ownerLinks});
}

/** Stages the notes on the page. */
export function stageOrganizerNotes(tx: Tx, db: Db, organizerId: string,
  publicNotes: OrganizerDocument["publicNotes"]): void {
  tx.update(organizerRef(db, organizerId), {publicNotes});
}

/** Stages a reordered gallery, whose first photo is the page's cover. */
export function stageOrganizerPhotoOrder(tx: Tx, db: Db, organizerId: string,
  organizerPhotos: NonNullable<OrganizerDocument["organizerPhotos"]>): void {
  tx.update(organizerRef(db, organizerId), {organizerPhotos,
    imageUrl: organizerPhotos[0]?.url ?? null});
}

/** Saves the review totals the page shows. */
export async function saveOrganizerReviewTotals(db: Db, organizerId: string,
  totals: {rating: number; reviewCount: number; verifiedReviewCount: number}
): Promise<void> {
  await organizerRef(db, organizerId).set(totals, {merge: true});
}

/** Stages a staff recommendation on a pending claim request. */
export function stageOrganizerClaimRecommendation(tx: Tx, db: Db, params: {
  requestId: string;
  recommendation: NonNullable<OrganizerClaimRequestDocument["recommendation"]>;
  updatedAt: FirebaseFirestore.FieldValue;
}): void {
  tx.update(db.collection("organizerClaimRequests").doc(params.requestId),
    {recommendation: params.recommendation, updatedAt: params.updatedAt});
}

/**
 * Reads what an unused try-it workspace's organizer holds: its own document,
 * the route it reserved and its owner's membership. The returned step stages
 * the deletes and frees the route.
 */
export async function prepareWorkspaceOrganizerRemoval(tx: Tx, db: Db,
  params: {
    organizerId: string;
    ownerUid: string;
    organizer: FirebaseFirestore.DocumentData | undefined;
    releasedByUid: string;
  }): Promise<{
  releaseRoute: boolean;
  canonicalPath: string | null;
  apply: (timestamp: FirebaseFirestore.FieldValue) => void;
}> {
  const {organizerId, organizer} = params;
  const ref = organizerRef(db, organizerId);
  const page = organizer?.publicPage as {canonicalPath?: unknown} | undefined;
  const canonicalPath = typeof page?.canonicalPath === "string" ?
    page.canonicalPath : null;
  const routeRef = canonicalPath ? db.collection("publicRouteReservations")
    .doc(organizerRouteReservationId(canonicalPath)) : null;
  const teamRef = db.collection("organizerTeamMemberships")
    .doc(organizerRelationshipId(organizerId, params.ownerUid));
  const [routeSnap, teamSnap] = await Promise.all([
    routeRef ? tx.get(routeRef) : Promise.resolve(null),
    tx.get(teamRef),
  ]);
  const route = routeSnap?.data();
  const releaseRoute = Boolean(routeRef && route?.status === "active" &&
    route.targetPath === ref.path);
  return {releaseRoute, canonicalPath, apply: (timestamp) => {
    if (organizer) tx.delete(ref);
    if (routeRef && releaseRoute) {
      tx.update(routeRef, {status: "released", updatedAt: timestamp,
        releasedAt: timestamp, releasedByUid: params.releasedByUid,
        replacementRoutePath: null});
    }
    if (teamSnap.exists) tx.delete(teamRef);
  }};
}
