import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {organizerCan} from
  "../../platform/access/organizerPermissions";
import {eventParticipationId} from "../../platform/access/relationshipDocuments";
import type {
  EventDocument,
  EventHostPhotoDocument,
  OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {AddEventHostPhotoCallablePayload} from
  "../../platform/generated/addEventHostPhotoCallablePayload";
import type {DeleteEventHostPhotoCallablePayload} from
  "../../platform/generated/deleteEventHostPhotoCallablePayload";
import type {ListEventHostPhotosCallablePayload} from
  "../../platform/generated/listEventHostPhotosCallablePayload";
import type {EventHostPhotoCallableResponse} from
  "../../platform/generated/eventHostPhotoCallableResponse";
import type {EventHostPhotosCallableResponse} from
  "../../platform/generated/eventHostPhotosCallableResponse";
import type {DeleteEventHostPhotoCallableResponse} from
  "../../platform/generated/deleteEventHostPhotoCallableResponse";
import {validateAddEventHostPhotoCallablePayload} from
  "../../platform/generated/validators/addEventHostPhotoInput";
import {validateDeleteEventHostPhotoCallablePayload} from
  "../../platform/generated/validators/deleteEventHostPhotoInput";
import {validateListEventHostPhotosCallablePayload} from
  "../../platform/generated/validators/listEventHostPhotosInput";
import {validateEventHostPhotoCallableResponse} from
  "../../platform/generated/validators/eventHostPhotoOutput";
import {validateEventHostPhotosCallableResponse} from
  "../../platform/generated/validators/eventHostPhotosOutput";
import {validateDeleteEventHostPhotoCallableResponse} from
  "../../platform/generated/validators/deleteEventHostPhotoOutput";
import {validateEventHostPhotoDocument} from
  "../../platform/generated/validators/eventHostPhotoDocument";
import {privateFileLink} from "../../platform/links/privateFileLink";
import {logHiddenCause} from "../../platform/callables/hiddenCause";
import {uploadedFileMetadata} from "../../platform/media/uploadedFile";
import {fromOutside} from "../../platform/callables/outsideService";
import {organizerManagers, signedInWithin} from
  "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {isProgramEvent} from "../../platform/records/programEvents";
import {readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";

// Host photos for checked-in guests. The host team stages one original per
// photo at events/{eventId}/hostPhotoUploads/{photoId}/original.{ext} (the
// Storage rules allow only organizer owners and managers, once the event has
// started, JPEG or PNG up to 8 MB). addEventHostPhoto re-encodes it into a
// display JPEG and a thumbnail JPEG without EXIF, GPS or any other metadata,
// deletes the staged original and records the photo. Every direct read of
// either folder is denied; listEventHostPhotos hands checked-in guests and
// the host team short-lived signed URLs without download tokens.

export const EVENT_HOST_PHOTOS_COLLECTION = "eventHostPhotos";
/** The most photos one event can share. */
export const MAX_EVENT_HOST_PHOTOS = 100;
export const MAX_HOST_PHOTO_UPLOAD_BYTES = 8 * 1024 * 1024;
const UPLOAD_TYPES = new Set(["image/jpeg", "image/png"]);
const UPLOAD_FILE_NAMES = ["original.jpg", "original.jpeg", "original.png"];
const DISPLAY_EDGE = 2048;
const THUMBNAIL_EDGE = 480;
const MAX_INPUT_PIXELS = 40_000_000;
/** Signed read URLs live just long enough to render a screen. */
export const HOST_PHOTO_READ_URL_MILLIS = 15 * 60 * 1000;

export type HostPhotoBucket =
  ReturnType<ReturnType<typeof admin.storage>["bucket"]>;

export interface ReencodedHostPhoto {
  display: Buffer;
  thumbnail: Buffer;
  width: number;
  height: number;
}

export interface EventHostPhotoDeps {
  firestore: () => FirebaseFirestore.Firestore;
  storageBucket: () => HostPhotoBucket;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
  reencode: (source: Buffer) => Promise<ReencodedHostPhoto>;
}

export const defaultEventHostPhotoDeps: EventHostPhotoDeps = {
  firestore: () => admin.firestore(),
  storageBucket: () => admin.storage().bucket(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
  reencode: reencodeHostPhoto,
};

export function eventHostPhotoDocId(eventId: string, photoId: string): string {
  return `${eventId}_${photoId}`;
}

export function hostPhotoUploadPrefix(eventId: string, photoId: string):
  string {
  return `events/${eventId}/hostPhotoUploads/${photoId}/`;
}

export function hostPhotoPaths(eventId: string, photoId: string): {
  display: string; thumbnail: string;
} {
  const base = `events/${eventId}/hostPhotos/${photoId}`;
  return {display: `${base}/display.jpg`, thumbnail: `${base}/thumbnail.jpg`};
}

/**
 * Decodes an image and writes fresh JPEGs. sharp drops EXIF (GPS included),
 * XMP, IPTC and ICC metadata unless withMetadata() asks for them, so nothing
 * but pixels survives; rotate() first bakes the EXIF orientation in.
 * @param {Buffer} source The staged original.
 * @return {Promise<ReencodedHostPhoto>} Display and thumbnail JPEGs.
 */
export async function reencodeHostPhoto(source: Buffer):
  Promise<ReencodedHostPhoto> {
  const sharp = (await import("sharp")).default;
  let display: {data: Buffer; info: {width: number; height: number}};
  let thumbnail: Buffer;
  try {
    display = await sharp(source, {limitInputPixels: MAX_INPUT_PIXELS})
      .rotate()
      .resize(DISPLAY_EDGE, DISPLAY_EDGE,
        {fit: "inside", withoutEnlargement: true})
      .jpeg({quality: 82, mozjpeg: true})
      .toBuffer({resolveWithObject: true});
    thumbnail = await sharp(display.data)
      .resize(THUMBNAIL_EDGE, THUMBNAIL_EDGE,
        {fit: "inside", withoutEnlargement: true})
      .jpeg({quality: 76, mozjpeg: true})
      .toBuffer();
  } catch (error) {
    logHiddenCause("reading a photo a host uploaded", error);
    throw new HttpsError("invalid-argument",
      "This photo could not be read. Choose another photo.");
  }
  return {display: display.data, thumbnail,
    width: display.info.width, height: display.info.height};
}

interface EventAuthority {
  event: EventDocument;
  organizer: OrganizerDocument;
  organizerId: string;
  isHost: boolean;
}

async function loadEventAuthority(db: FirebaseFirestore.Firestore,
  eventId: string, uid: string): Promise<EventAuthority> {
  const eventSnap = await db.collection("events").doc(eventId).get();
  const event = readRecordIfAny(eventSnap,
    validateEventDocument);
  if (!event || isProgramEvent(event)) {
    throw new HttpsError("not-found", "Event not found.");
  }
  const organizerId = event.organizerId;
  if (!organizerId) {
    throw new HttpsError("failed-precondition", "Event has no organizer.");
  }
  const organizerSnap = await db.collection("organizers").doc(organizerId)
    .get();
  const organizer = readRecordIfAny(organizerSnap,
    validateOrganizerDocument);
  if (!organizer) throw new HttpsError("not-found", "Organizer not found.");
  return {event, organizer, organizerId,
    isHost: organizerCan(organizer, uid, ["events", "page"])};
}

function requireHost(authority: EventAuthority): void {
  if (!authority.isHost) {
    throw new HttpsError("permission-denied",
      "Only the event's host team can manage its photos.");
  }
}

function startMillis(event: EventDocument): number | null {
  const start = event.startTime as unknown;
  if (start && typeof start === "object" &&
      typeof (start as {toMillis?: unknown}).toMillis === "function") {
    return (start as FirebaseFirestore.Timestamp).toMillis();
  }
  return null;
}

/**
 * Mirrors hasCheckedInEventSuccessAccess in firestore.rules: an attended
 * Catch booking, or a ready runtime participant whose linked roster row is
 * checked in.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} eventId Event id.
 * @param {string} uid Caller.
 * @return {Promise<boolean>} Whether the caller checked in.
 */
export async function hasCheckedIn(db: FirebaseFirestore.Firestore,
  eventId: string, uid: string): Promise<boolean> {
  const [participationSnap, runtimeSnap] = await Promise.all([
    db.collection("eventBookings")
      .doc(eventParticipationId(eventId, uid)).get(),
    db.collection("eventRuntimeParticipants").doc(`${eventId}_${uid}`).get(),
  ]);
  const participation = participationSnap.data();
  if (participation?.status === "attended") return true;
  const runtime = runtimeSnap.data();
  if (!runtime || runtime.eventId !== eventId || runtime.uid !== uid ||
      runtime.accessStatus !== "ready" ||
      typeof runtime.eventAttendeeId !== "string") {
    return false;
  }
  const attendee = (await db.collection("eventAttendees")
    .doc(runtime.eventAttendeeId).get()).data();
  return attendee?.eventId === eventId && attendee.linkedUid === uid &&
    attendee.status === "checkedIn";
}

/** Removes a staged original. One that stays, the daily clean-up removes. */
async function discardStaged(bucket: HostPhotoBucket, path: string):
  Promise<void> {
  try {
    await bucket.file(path).delete({ignoreNotFound: true});
  } catch (error) {
    logHiddenCause("removing a host photo's original", error);
  }
}

async function signedUrl(bucket: HostPhotoBucket, path: string,
  expiresAtMillis: number): Promise<string> {
  return privateFileLink(bucket.file(path), expiresAtMillis);
}

async function photoItem(bucket: HostPhotoBucket,
  photo: EventHostPhotoDocument, expiresAtMillis: number) {
  const [thumbnailUrl, displayUrl] = await Promise.all([
    signedUrl(bucket, photo.thumbnailStoragePath, expiresAtMillis),
    signedUrl(bucket, photo.displayStoragePath, expiresAtMillis),
  ]);
  return {photoId: photo.photoId, thumbnailUrl, displayUrl,
    width: photo.width, height: photo.height,
    uploadedByUid: photo.uploadedByUid,
    createdAtMillis: photo.createdAtMillis};
}

function requireValid<T>(validate: (value: unknown) => boolean, value: T,
  label: string): T {
  if (!validate(value)) throw new HttpsError("internal", `Invalid ${label}.`);
  return value;
}

interface StagedUpload {
  path: string;
  sizeBytes: number;
}

/** Finds the caller's staged original and checks its binding. A staged
 *  object that breaks the upload policy is deleted and rejected. */
async function requireStagedUpload(bucket: HostPhotoBucket, eventId: string,
  photoId: string, uid: string): Promise<StagedUpload> {
  for (const fileName of UPLOAD_FILE_NAMES) {
    const path = hostPhotoUploadPrefix(eventId, photoId) + fileName;
    const file = bucket.file(path);
    const metadata = await uploadedFileMetadata(file);
    if (!metadata) continue;
    const sizeBytes = Number(metadata.size);
    const ok = Number.isSafeInteger(sizeBytes) && sizeBytes >= 1 &&
      sizeBytes <= MAX_HOST_PHOTO_UPLOAD_BYTES &&
      typeof metadata.contentType === "string" &&
      UPLOAD_TYPES.has(metadata.contentType) &&
      metadata.metadata?.uploaderUid === uid;
    if (!ok) {
      await discardStaged(bucket, path);
      throw new HttpsError("failed-precondition",
        "The uploaded photo did not match its upload.");
    }
    return {path, sizeBytes};
  }
  throw new HttpsError("failed-precondition", "Upload the photo first.");
}

/** Shares one staged photo with the event's checked-in guests. */
export async function addEventHostPhotoHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps = defaultEventHostPhotoDeps,
): Promise<EventHostPhotoCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<AddEventHostPhotoCallablePayload>(
    request, validateAddEventHostPhotoCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "addEventHostPhoto",
    {maxRequests: 120, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, data.eventId, uid);
  requireHost(authority);
  const nowMillis = deps.now().toMillis();
  const start = startMillis(authority.event);
  if (start === null || start > nowMillis) {
    throw new HttpsError("failed-precondition",
      "Photos can be shared once the event has started.");
  }
  const bucket = deps.storageBucket();
  const ref = db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .doc(eventHostPhotoDocId(data.eventId, data.photoId));
  const expiresAtMillis = nowMillis + HOST_PHOTO_READ_URL_MILLIS;
  const respond = async (photo: EventHostPhotoDocument) =>
    requireValid(validateEventHostPhotoCallableResponse, {
      eventId: data.eventId,
      photo: await photoItem(bucket, photo, expiresAtMillis),
      urlsExpireAtMillis: expiresAtMillis,
    }, "host photo");

  const existing = readRecordIfAny((await ref.get()),
    validateEventHostPhotoDocument);
  if (existing) return respond(existing);

  const staged = await requireStagedUpload(bucket, data.eventId,
    data.photoId, uid);
  const shared = await db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .where("eventId", "==", data.eventId)
    .limit(MAX_EVENT_HOST_PHOTOS).get();
  if (shared.size >= MAX_EVENT_HOST_PHOTOS) {
    await discardStaged(bucket, staged.path);
    throw new HttpsError("resource-exhausted",
      `An event can share up to ${MAX_EVENT_HOST_PHOTOS} photos.`);
  }
  const [source] = await fromOutside("File storage", () =>
    bucket.file(staged.path).download());
  let reencoded: ReencodedHostPhoto;
  try {
    reencoded = await deps.reencode(source);
  } catch (error) {
    await discardStaged(bucket, staged.path);
    throw error;
  }
  const paths = hostPhotoPaths(data.eventId, data.photoId);
  await fromOutside("File storage", () => Promise.all([
    bucket.file(paths.display).save(reencoded.display,
      {resumable: false, contentType: "image/jpeg"}),
    bucket.file(paths.thumbnail).save(reencoded.thumbnail,
      {resumable: false, contentType: "image/jpeg"}),
  ]));
  const next: EventHostPhotoDocument = {
    eventId: data.eventId,
    organizerId: authority.organizerId,
    photoId: data.photoId,
    displayStoragePath: paths.display,
    thumbnailStoragePath: paths.thumbnail,
    width: reencoded.width,
    height: reencoded.height,
    sizeBytes: reencoded.display.length,
    uploadedByUid: uid,
    createdAtMillis: nowMillis,
  };
  const stored = await db.runTransaction(async (tx) => {
    const current = readRecordIfAny((await tx.get(ref)),
      validateEventHostPhotoDocument);
    if (current) return current;
    tx.set(ref, requireValid(validateEventHostPhotoDocument, next,
      "host photo document"));
    return next;
  });
  await discardStaged(bucket, staged.path);
  return respond(stored);
}

/** The event's shared host photos for checked-in guests and the host team. */
export async function listEventHostPhotosHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps = defaultEventHostPhotoDeps,
): Promise<EventHostPhotosCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<ListEventHostPhotosCallablePayload>(
    request, validateListEventHostPhotosCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "listEventHostPhotos",
    {maxRequests: 60, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, data.eventId, uid);
  const access = authority.isHost ? "host" :
    await hasCheckedIn(db, data.eventId, uid) ? "guest" : "none";
  const expiresAtMillis = deps.now().toMillis() + HOST_PHOTO_READ_URL_MILLIS;
  let photos: Awaited<ReturnType<typeof photoItem>>[] = [];
  if (access !== "none") {
    const snap = await db.collection(EVENT_HOST_PHOTOS_COLLECTION)
      .where("eventId", "==", data.eventId)
      .limit(MAX_EVENT_HOST_PHOTOS).get();
    const docs = readRecords(snap.docs,
      validateEventHostPhotoDocument).map(({data: record}) => record)
      .filter((photo) => photo.organizerId === authority.organizerId)
      .sort((a, b) => b.createdAtMillis - a.createdAtMillis ||
        a.photoId.localeCompare(b.photoId));
    const bucket = deps.storageBucket();
    photos = await Promise.all(docs.map((photo) =>
      photoItem(bucket, photo, expiresAtMillis)));
  }
  const organizerName = typeof authority.organizer.name === "string" &&
    authority.organizer.name.trim().length > 0 ?
    authority.organizer.name.trim().slice(0, 200) : null;
  return requireValid(validateEventHostPhotosCallableResponse, {
    eventId: data.eventId,
    organizerName,
    access,
    maxPhotos: MAX_EVENT_HOST_PHOTOS,
    photos,
    urlsExpireAtMillis: expiresAtMillis,
  }, "host photos");
}

/** Removes a shared host photo and its files. */
export async function deleteEventHostPhotoHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps = defaultEventHostPhotoDeps,
): Promise<DeleteEventHostPhotoCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<DeleteEventHostPhotoCallablePayload>(
    request, validateDeleteEventHostPhotoCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "deleteEventHostPhoto",
    {maxRequests: 120, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, data.eventId, uid);
  requireHost(authority);
  const ref = db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .doc(eventHostPhotoDocId(data.eventId, data.photoId));
  const removed = await db.runTransaction(async (tx) => {
    const current = readRecordIfAny((await tx.get(ref)),
      validateEventHostPhotoDocument);
    if (!current) return null;
    if (current.eventId !== data.eventId ||
        current.organizerId !== authority.organizerId) {
      throw new HttpsError("permission-denied",
        "Only the event's host team can manage its photos.");
    }
    tx.delete(ref);
    return current;
  });
  const bucket = deps.storageBucket();
  const paths = removed ?
    [removed.displayStoragePath, removed.thumbnailStoragePath] :
    Object.values(hostPhotoPaths(data.eventId, data.photoId));
  await fromOutside("File storage", () => Promise.all(paths.map((path) =>
    bucket.file(path).delete({ignoreNotFound: true}))));
  return requireValid(validateDeleteEventHostPhotoCallableResponse, {
    eventId: data.eventId, photoId: data.photoId, deleted: removed !== null,
  }, "deleted host photo");
}

const reencodeLimits = {timeoutSeconds: 120, memory: "1GiB" as const,
  maxInstances: 20};
const readLimits = {timeoutSeconds: 60, maxInstances: 20};

export const addEventHostPhoto = callableWithLimits(reencodeLimits, {
  name: "addEventHostPhoto",
  policy: organizerManagers,
  input: validateAddEventHostPhotoCallablePayload,
  handler: (request) => addEventHostPhotoHandler(request),
});
export const listEventHostPhotos = callableWithLimits(readLimits, {
  name: "listEventHostPhotos",
  policy: signedInWithin(
    "photos go only to checked-in guests and the event's managers"),
  input: validateListEventHostPhotosCallablePayload,
  handler: (request) => listEventHostPhotosHandler(request),
});
export const deleteEventHostPhoto = callableWithLimits(readLimits, {
  name: "deleteEventHostPhoto",
  policy: organizerManagers,
  input: validateDeleteEventHostPhotoCallablePayload,
  handler: (request) => deleteEventHostPhotoHandler(request),
});
