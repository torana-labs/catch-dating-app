import type {CallableRequest} from "firebase-functions/v2/https";
import {HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {callable} from "../../platform/callables/callable";
import {organizerManagers, signedInWithin} from
  "../../platform/callables/policies";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {EventHostPhotoCallableResponse} from
  "../../platform/generated/eventHostPhotoCallableResponse";
import type {EventHostPhotoDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ReportEventHostPhotoCallablePayload} from
  "../../platform/generated/reportEventHostPhotoCallablePayload";
import type {ReportEventHostPhotoCallableResponse} from
  "../../platform/generated/reportEventHostPhotoCallableResponse";
import type {ShowEventHostPhotoCallablePayload} from
  "../../platform/generated/showEventHostPhotoCallablePayload";
import {validateEventHostPhotoCallableResponse} from
  "../../platform/generated/validators/eventHostPhotoOutput";
import {validateReportEventHostPhotoCallablePayload} from
  "../../platform/generated/validators/reportEventHostPhotoInput";
import {validateShowEventHostPhotoCallablePayload} from
  "../../platform/generated/validators/showEventHostPhotoInput";
import type {fileSafetyReport} from "../safety/reporting";
import {
  defaultEventHostPhotoDeps, EVENT_HOST_PHOTOS_COLLECTION,
  type EventAuthority, eventHostPhotoDocId, type EventHostPhotoDeps,
  hasCheckedIn, HOST_PHOTO_READ_URL_MILLIS, isHeld, loadEventAuthority,
  photoItem, requireHost, requireValid,
} from "./eventHostPhotos";

// What happens to an event photo after it was added: anyone who can see it
// can report it, which hides it until the host has looked, and the host shows
// a held photo or removes it (deleteEventHostPhoto).

type FileReport = (input: Parameters<typeof fileSafetyReport>[1]) =>
  Promise<unknown>;

/** Changes one photo, or refuses when it is gone or another event's. */
async function changePhoto(db: FirebaseFirestore.Firestore,
  {eventId, photoId}: {eventId: string; photoId: string},
  {organizerId}: EventAuthority,
  change: (photo: EventHostPhotoDocument) => Partial<EventHostPhotoDocument>
): Promise<EventHostPhotoDocument> {
  const ref = db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .doc(eventHostPhotoDocId(eventId, photoId));
  return db.runTransaction(async (tx) => {
    const photo = (await tx.get(ref)).data() as
      EventHostPhotoDocument | undefined;
    if (!photo || photo.eventId !== eventId ||
        photo.organizerId !== organizerId) {
      throw new HttpsError("not-found", "This photo has been removed.");
    }
    const changed = change(photo);
    if (Object.keys(changed).length > 0) tx.update(ref, changed);
    return {...photo, ...changed};
  });
}

export async function showEventHostPhotoHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps = defaultEventHostPhotoDeps,
): Promise<EventHostPhotoCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ShowEventHostPhotoCallablePayload>(
    request, validateShowEventHostPhotoCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "showEventHostPhoto",
    {maxRequests: 120, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, data.eventId, uid);
  requireHost(authority);
  const nowMillis = deps.now().toMillis();
  const photo = await changePhoto(db, data, authority, () =>
    ({status: "shown", heldReason: null, reviewedAtMillis: nowMillis}));
  const expiresAtMillis = nowMillis + HOST_PHOTO_READ_URL_MILLIS;
  return requireValid(validateEventHostPhotoCallableResponse, {
    eventId: data.eventId,
    photo: await photoItem(deps.storageBucket(), photo, expiresAtMillis,
      {uid, isHost: true}),
    urlsExpireAtMillis: expiresAtMillis,
  }, "host photo");
}

export const showEventHostPhoto = callable({
  name: "showEventHostPhoto",
  policy: organizerManagers,
  input: validateShowEventHostPhotoCallablePayload,
  handler: (request) => showEventHostPhotoHandler(request),
});

export async function reportEventHostPhotoHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps & {fileReport: FileReport},
): Promise<ReportEventHostPhotoCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ReportEventHostPhotoCallablePayload>(
    request, validateReportEventHostPhotoCallablePayload);
  const {eventId, photoId} = data;
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "reportEventHostPhoto",
    {maxRequests: 20, windowMs: 60 * 60 * 1000});
  const authority = await loadEventAuthority(db, eventId, uid);
  if (!authority.isHost && !await hasCheckedIn(db, eventId, uid)) {
    throw new HttpsError("permission-denied",
      "Only people at the event can report its photos.");
  }
  const photo = await changePhoto(db, data, authority, (current) => {
    if (current.uploadedByUid === uid) {
      throw new HttpsError("failed-precondition",
        "This is your own photo. Remove it instead.");
    }
    if (isHeld(current) && !authority.isHost) {
      throw new HttpsError("not-found", "This photo has been removed.");
    }
    // Once the host has looked at it, one more report can't hide it again.
    return isHeld(current) || (current.reviewedAtMillis ?? null) !== null ?
      {} : {status: "held", heldReason: "reported"};
  });
  await deps.fileReport({
    reporterUserId: uid,
    reporterRole: authority.isHost ? "organizer" : "guest",
    targetUserId: photo.uploadedByUid,
    source: "eventPhoto",
    reasonCode: data.reasonCode,
    contextId: eventHostPhotoDocId(eventId, photoId).slice(0, 128),
    ...data.notes?.trim() ? {notes: data.notes.trim()} : {},
    organizerId: authority.organizerId,
    eventId,
  });
  return {eventId, photoId, hidden: isHeld(photo)};
}

export const reportEventHostPhotoEndpoint = (fileReport: FileReport) =>
  callable({
    name: "reportEventHostPhoto",
    policy: signedInWithin(
      "only checked-in guests and the event's managers see its photos"),
    input: validateReportEventHostPhotoCallablePayload,
    handler: (request) => reportEventHostPhotoHandler(request,
      {...defaultEventHostPhotoDeps, fileReport}),
  });
