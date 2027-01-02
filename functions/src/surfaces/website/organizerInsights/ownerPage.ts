import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {requireDoc, validateCallableWithAjv} from "../../../platform/callables/validation";
import type {OrganizerDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {
  ManageOrganizerOwnerPageCallablePayload,
} from "../../../platform/generated/manageOrganizerOwnerPageCallablePayload";
import type {
  ManageOrganizerOwnerPageCallableResponse,
} from "../../../platform/generated/manageOrganizerOwnerPageCallableResponse";
import {
  validateManageOrganizerOwnerPageCallablePayload,
} from "../../../platform/generated/validators/manageOrganizerOwnerPageInput";
import {
  validateManageOrganizerOwnerPageCallableResponse,
} from "../../../platform/generated/validators/manageOrganizerOwnerPageOutput";
import {adminOwnerLinks, storedOwnerLinks} from "../../../domain/organizers/organizerLinks";
import {
  organizerNoteViews,
  withOrganizerNote,
  withoutOrganizerNotes,
  withPinnedOrganizerNote,
  type StoredOrganizerNote,
} from "../../../domain/organizers/organizerNotes";
import {createOrganizerPostHandler} from "../../../domain/messaging/organizerPosts";
import type {CreateOrganizerPostCallableResponse} from
  "../../../platform/generated/createOrganizerPostCallableResponse";
import {previewOrganizerPages} from "../publicPages/rebuild";
import {ownerViewRole, requireOwnerViewCapability} from "../../../domain/insights/organizerInsights/ownerAccess";
import {
  followerMessageLimit,
  releaseFollowerMessage,
  reserveFollowerMessage,
} from "../../../domain/insights/organizerInsights/followerMessages";
import {
  stageOrganizerNotes,
  stageOrganizerOwnerLinks,
  stageOrganizerPhotoOrder,
} from "../../../domain/organizers/organizerPageWrites";
import {organizerManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface OwnerPageDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  timestampFromDate: (date: Date) => unknown;
  checkRateLimit?: typeof defaultCheckRateLimit;
  sendFollowerUpdate: (
    request: CallableRequest<unknown>
  ) => Promise<unknown>;
  previewPages: typeof previewOrganizerPages;
}

const defaultDeps: OwnerPageDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  timestampFromDate: (date) => admin.firestore.Timestamp.fromDate(date),
  checkRateLimit: defaultCheckRateLimit,
  sendFollowerUpdate: (request) => createOrganizerPostHandler(request),
  previewPages: previewOrganizerPages,
};

/**
 * The website owner view's writes that no existing command covers (#1109).
 * setLinks lets the organizer's team edit the page's owner links (add,
 * reorder, pin, schedule) through the same owner-link policy the admin
 * editor uses; the page read model rebuilds from the organizer write.
 * addNote, pinNote and removeNote keep the page's short notes.
 * sendFollowerMessage sends one follower update through createOrganizerPost
 * after reserving one of the month's two sends; the message module decides how
 * it reaches each follower.
 * preview is the team's one read here: the page records as publishing now
 * would build them.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {OwnerPageDeps} deps Injectable dependencies.
 * @return {Promise<ManageOrganizerOwnerPageCallableResponse>} The result.
 */
export async function manageOrganizerOwnerPageHandler(
  request: CallableRequest<unknown>,
  deps: OwnerPageDeps = defaultDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<
    ManageOrganizerOwnerPageCallablePayload
  >(request, validateManageOrganizerOwnerPageCallablePayload, normalize);
  const db = deps.firestore();
  // Looking at a preview never uses up the edits it is there to check.
  await deps.checkRateLimit?.(db, uid, data.action === "preview" ?
    "previewOrganizerPage" : "manageOrganizerOwnerPage", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  const response = await runAction(db, uid, data, request, deps);
  if (!validateManageOrganizerOwnerPageCallableResponse(response)) {
    throw new HttpsError("internal", "The page change needs review.");
  }
  return response;
}

function runAction(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload,
  request: CallableRequest<unknown>,
  deps: OwnerPageDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  switch (data.action) {
  case "setLinks": return setLinks(db, uid, data, deps);
  case "setPhotoOrder": return setPhotoOrder(db, uid, data);
  case "preview": return previewPage(db, uid, data, deps);
  case "sendFollowerMessage":
    return sendFollowerMessage(db, uid, data, request, deps);
  case "addNote":
  case "pinNote":
  case "removeNote": return changeNotes(db, uid, data, deps);
  }
}

/** Anyone on the organizer's team may look; nobody else learns it exists. */
async function previewPage(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload,
  deps: OwnerPageDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const snap = await db.collection("organizers").doc(data.organizerId).get();
  if (!snap.exists ||
      !ownerViewRole(snap.data() as OrganizerDocument, uid)) {
    throw new HttpsError("permission-denied",
      "Only this organizer's team can preview the page.");
  }
  const preview = await deps.previewPages(db, data.organizerId,
    data.eventId ?? null, deps.now().getTime());
  return {action: "preview", idempotentReplay: false, links: null,
    photoIds: null, followerMessages: null, preview};
}

async function setLinks(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload,
  deps: OwnerPageDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const ref = db.collection("organizers").doc(data.organizerId);
  const saved = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    const organizer = requireDoc<OrganizerDocument>(snap, "OrganizerDocument");
    requireOwnerViewCapability(organizer, uid, "links");
    const ownerLinks = storedOwnerLinks(data.links ?? [],
      deps.timestampFromDate);
    stageOrganizerOwnerLinks(tx, db, data.organizerId,
      ownerLinks as OrganizerDocument["ownerLinks"]);
    return ownerLinks;
  });
  return {action: "setLinks", idempotentReplay: false,
    links: adminOwnerLinks(saved), photoIds: null, followerMessages: null};
}

/** Adds, pins or removes one note. Whoever sets the links keeps the notes. */
async function changeNotes(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload,
  deps: OwnerPageDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const ref = db.collection("organizers").doc(data.organizerId);
  const noteId = data.noteId ?? "";
  const {notes, replay} = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    const organizer = requireDoc<OrganizerDocument>(snap, "OrganizerDocument");
    requireOwnerViewCapability(organizer, uid, "links");
    const current = organizer.publicNotes;
    const next = data.action === "addNote" ? withOrganizerNote(current, {
      requestId: data.requestId, text: data.text ?? "",
      pinned: data.pinned ?? false,
      createdAt: deps.timestampFromDate(deps.now()) as
        StoredOrganizerNote["createdAt"],
    }) : {replay: false, notes: data.action === "pinNote" ?
      withPinnedOrganizerNote(current, noteId, data.pinned ?? false) :
      withoutOrganizerNotes(current, [noteId])};
    if (!next.replay) {
      stageOrganizerNotes(tx, db, data.organizerId,
        next.notes);
    }
    return next;
  });
  return {action: data.action, idempotentReplay: replay, links: null,
    photoIds: null, followerMessages: null, notes: organizerNoteViews(notes)};
}

/**
 * Reorders the page's existing photos, as updateOrganizer does for a
 * reordered gallery: positions follow the order and the first photo becomes
 * the cover (imageUrl). The ids must be exactly the stored ones, so nothing
 * is added or removed here and no stored media is orphaned.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid Caller.
 * @param {ManageOrganizerOwnerPageCallablePayload} data Payload.
 * @return {Promise<ManageOrganizerOwnerPageCallableResponse>} Saved order.
 */
async function setPhotoOrder(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const ref = db.collection("organizers").doc(data.organizerId);
  const ids = data.photoIds ?? [];
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    const organizer = requireDoc<OrganizerDocument>(snap, "OrganizerDocument");
    requireOwnerViewCapability(organizer, uid, "photos");
    const photos = organizer.organizerPhotos ?? [];
    const byId = new Map(photos.map((photo) => [photo.id, photo]));
    if (ids.length !== photos.length || ids.some((id) => !byId.has(id))) {
      throw new HttpsError("failed-precondition",
        "The photos changed. Refresh and try again.");
    }
    const organizerPhotos = ids.map((id, position) =>
      ({...byId.get(id)!, position}));
    stageOrganizerPhotoOrder(tx, db, data.organizerId, organizerPhotos);
  });
  return {action: "setPhotoOrder", idempotentReplay: false, links: null,
    photoIds: ids, followerMessages: null};
}

async function sendFollowerMessage(
  db: FirebaseFirestore.Firestore,
  uid: string,
  data: ManageOrganizerOwnerPageCallablePayload,
  request: CallableRequest<unknown>,
  deps: OwnerPageDeps
): Promise<ManageOrganizerOwnerPageCallableResponse> {
  const snap = await db.collection("organizers").doc(data.organizerId).get();
  if (!snap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that organizer. It may have been removed.");
  }
  const organizer = requireDoc<OrganizerDocument>(snap, "OrganizerDocument");
  requireOwnerViewCapability(organizer, uid, "messageFollowers");
  const now = deps.now();
  const reservation = await reserveFollowerMessage(db, {
    organizerId: data.organizerId, requestId: data.requestId, now});
  let sent: Partial<CreateOrganizerPostCallableResponse> | null = null;
  try {
    sent = await deps.sendFollowerUpdate({...request, data: {
      organizerId: data.organizerId,
      requestId: data.requestId,
      text: data.text,
    }}) as Partial<CreateOrganizerPostCallableResponse> | null;
  } catch (error) {
    if (!reservation.replay) {
      await releaseFollowerMessage(db, {organizerId: data.organizerId,
        requestId: data.requestId, month: reservation.month, now});
    }
    throw error;
  }
  return {action: "sendFollowerMessage", idempotentReplay: reservation.replay,
    links: null, photoIds: null, followerMessages: {month: reservation.month,
      limit: followerMessageLimit, used: reservation.used,
      ...(sent && typeof sent.activityAvailableCount === "number" ? {
        delivery: {appRecipientCount: sent.activityAvailableCount,
          whatsapp: sent.whatsapp ?? null},
      } : {})}};
}

function normalize(raw: unknown): unknown {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return raw;
  const input = {...raw as Record<string, unknown>};
  for (const field of ["organizerId", "requestId", "text"]) {
    if (typeof input[field] === "string") {
      input[field] = (input[field] as string).trim();
    }
  }
  return input;
}

export const manageOrganizerOwnerPage = callable({
  name: "manageOrganizerOwnerPage",
  policy: organizerManagers,
  input: validateManageOrganizerOwnerPageCallablePayload,
  handler: (request) => manageOrganizerOwnerPageHandler(request),
});
