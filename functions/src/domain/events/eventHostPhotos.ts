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
import {signedInWithin} from
  "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {flagPhoto, type ScreenPhoto, screenPhoto} from
  "../safety/moderation/photoScreening";
import {eventRunSettingsFor} from
  "../formats/eventRunSettings";
import {isProgramEvent} from "../../platform/records/programEvents";
import {readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateEventSuccessPlanDocument} from
  "../../platform/generated/validators/eventSuccessPlanDocument";

// An event's photos, for its checked-in guests. The host team stages one
// original per photo at events/{eventId}/hostPhotoUploads/{photoId}/, and a
// guest, when the host lets guests add photos, at
// events/{eventId}/guestPhotoUploads/{uid}/{photoId}/ (JPEG or PNG up to
// 8 MB). A guest's photo goes through the automatic check first: a bad one is
// refused, and a doubtful or unchecked one waits for the host.
// eventPhotoReview.ts shows and reports photos. addEventHostPhoto re-encodes
// the original into a
// display JPEG and a thumbnail JPEG without EXIF, GPS or any other metadata,
// deletes the staged original and records the photo. Every direct read of
// either folder is denied; listEventHostPhotos hands checked-in guests and
// the host team short-lived signed URLs without download tokens.

export const EVENT_HOST_PHOTOS_COLLECTION = "eventHostPhotos";
/** The most photos the host team can share at one event. */
export const MAX_EVENT_HOST_PHOTOS = 100;
/** The most photos an event's guests can share, together and each. */
export const MAX_EVENT_GUEST_PHOTOS = 200;
export const MAX_PHOTOS_PER_GUEST = 20;
export const MAX_EVENT_PHOTOS = MAX_EVENT_HOST_PHOTOS + MAX_EVENT_GUEST_PHOTOS;
/** Guests can add photos until this long after the event ends. */
const GUESTS_CAN_ADD_MILLIS = 14 * 24 * 60 * 60 * 1000;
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
  screen: ScreenPhoto;
}

export const defaultEventHostPhotoDeps: EventHostPhotoDeps = {
  firestore: () => admin.firestore(),
  storageBucket: () => admin.storage().bucket(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
  reencode: reencodeHostPhoto,
  screen: screenPhoto,
};

export function eventHostPhotoDocId(eventId: string, photoId: string): string {
  return `${eventId}_${photoId}`;
}

export function hostPhotoUploadPrefix(eventId: string, photoId: string):
  string {
  return `events/${eventId}/hostPhotoUploads/${photoId}/`;
}

export function guestPhotoUploadPrefix(eventId: string, uid: string,
  photoId: string): string {
  return `events/${eventId}/guestPhotoUploads/${uid}/${photoId}/`;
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

export interface EventAuthority {
  event: EventDocument;
  organizer: OrganizerDocument;
  organizerId: string;
  isHost: boolean;
}

export async function loadEventAuthority(db: FirebaseFirestore.Firestore,
  eventId: string, uid: string): Promise<EventAuthority> {
  const eventSnap = await db.collection("events").doc(eventId).get();
  const event = readRecordIfAny(eventSnap, validateEventDocument);
  if (!event || isProgramEvent(event)) {
    throw new HttpsError("not-found", "Event not found.");
  }
  const organizerId = event.organizerId;
  if (!organizerId) {
    throw new HttpsError("failed-precondition", "Event has no organizer.");
  }
  const organizerSnap = await db.collection("organizers").doc(organizerId)
    .get();
  const organizer = readRecordIfAny(organizerSnap, validateOrganizerDocument);
  if (!organizer) throw new HttpsError("not-found", "Organizer not found.");
  return {event, organizer, organizerId,
    isHost: organizerCan(organizer, uid, ["events", "page"])};
}

export function requireHost(authority: EventAuthority): void {
  if (!authority.isHost) {
    throw new HttpsError("permission-denied",
      "Only the event's host team can manage its photos.");
  }
}

function millisOf(time: unknown): number | null {
  if (time && typeof time === "object" &&
      typeof (time as {toMillis?: unknown}).toMillis === "function") {
    return (time as FirebaseFirestore.Timestamp).toMillis();
  }
  return null;
}

/** Whether the host lets checked-in guests add photos. */
async function guestsCanAdd(db: FirebaseFirestore.Firestore, eventId: string,
  event: EventDocument): Promise<boolean> {
  const plan = readRecordIfAny(
    await db.collection("eventSuccessPlans").doc(eventId).get(),
    validateEventSuccessPlanDocument);
  return eventRunSettingsFor(plan ?? {}, event.eventFormat).guestPhotos;
}

/** Whether a guest's photo would come after the time to add them. */
function closedToGuests(event: EventDocument, nowMillis: number): boolean {
  const end = millisOf(event.endTime) ?? millisOf(event.startTime);
  return end === null || nowMillis > end + GUESTS_CAN_ADD_MILLIS;
}

const addedByGuest = (photo: EventHostPhotoDocument) =>
  photo.addedBy === "guest";
export const isHeld = (photo: EventHostPhotoDocument) =>
  photo.status === "held";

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

export async function photoItem(bucket: HostPhotoBucket,
  photo: EventHostPhotoDocument, expiresAtMillis: number,
  viewer: {uid: string; isHost: boolean}) {
  const [thumbnailUrl, displayUrl] = await Promise.all([
    signedUrl(bucket, photo.thumbnailStoragePath, expiresAtMillis),
    signedUrl(bucket, photo.displayStoragePath, expiresAtMillis),
  ]);
  return {photoId: photo.photoId, thumbnailUrl, displayUrl,
    width: photo.width, height: photo.height,
    uploadedByUid: photo.uploadedByUid,
    createdAtMillis: photo.createdAtMillis,
    addedBy: photo.addedBy ?? "host",
    mine: photo.uploadedByUid === viewer.uid,
    status: photo.status ?? "shown",
    heldReason: viewer.isHost ? photo.heldReason ?? null : null};
}

export function requireValid<T>(validate: (value: unknown) => boolean, value: T,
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
async function requireStagedUpload(bucket: HostPhotoBucket, prefix: string,
  uid: string): Promise<StagedUpload> {
  for (const fileName of UPLOAD_FILE_NAMES) {
    const path = prefix + fileName;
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

/** Why this person can't add a photo now, or nothing when they can. */
async function requireCanAdd(db: FirebaseFirestore.Firestore, eventId: string,
  uid: string, authority: EventAuthority, nowMillis: number): Promise<void> {
  if (!authority.isHost) {
    const [checkedIn, open] = await Promise.all([
      hasCheckedIn(db, eventId, uid),
      guestsCanAdd(db, eventId, authority.event)]);
    if (!checkedIn || !open) {
      throw new HttpsError("permission-denied", checkedIn ?
        "The organizer hasn't opened photos to guests." :
        "Check in at the event to add photos.");
    }
    if (closedToGuests(authority.event, nowMillis)) {
      throw new HttpsError("failed-precondition",
        "It's too late to add photos to this event.");
    }
  }
  const start = millisOf(authority.event.startTime);
  if (start === null || start > nowMillis) {
    throw new HttpsError("failed-precondition",
      "Photos can be shared once the event has started.");
  }
}

/** Why no more photos fit, or null. */
function limitReached(photos: readonly EventHostPhotoDocument[], uid: string,
  isHost: boolean): string | null {
  const ofGuests = photos.filter(addedByGuest);
  if (isHost) {
    return photos.length - ofGuests.length < MAX_EVENT_HOST_PHOTOS ? null :
      `An event can share up to ${MAX_EVENT_HOST_PHOTOS} photos.`;
  }
  if (ofGuests.length >= MAX_EVENT_GUEST_PHOTOS) {
    return "This event has all the guest photos it can hold.";
  }
  return ofGuests.filter(({uploadedByUid}) => uploadedByUid === uid).length <
    MAX_PHOTOS_PER_GUEST ? null :
    `You can add up to ${MAX_PHOTOS_PER_GUEST} photos to an event.`;
}

async function eventPhotos(db: FirebaseFirestore.Firestore, eventId: string):
  Promise<EventHostPhotoDocument[]> {
  const snap = await db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .where("eventId", "==", eventId).limit(MAX_EVENT_PHOTOS).get();
  return readRecords(snap.docs, validateEventHostPhotoDocument)
    .map(({data}) => data);
}

/**
 * Checks a guest's photo before anyone sees it. A bad one is refused; a
 * doubtful one, or one that couldn't be checked, waits for the host.
 */
async function screenGuestPhoto(db: FirebaseFirestore.Firestore,
  deps: Pick<EventHostPhotoDeps, "screen" | "now">, uid: string,
  path: string, image: Buffer):
  Promise<Pick<EventHostPhotoDocument, "status" | "heldReason">> {
  let screening;
  try {
    screening = await deps.screen(image);
  } catch (error) {
    logHiddenCause("checking a guest's event photo", error);
    return {status: "held", heldReason: "unscreened"};
  }
  if (screening.severity === "allow") {
    return {status: "shown", heldReason: null};
  }
  await flagPhoto(db, {targetUserId: uid, source: "event_photo", path,
    results: screening.results, createdAt: deps.now()});
  if (screening.severity === "block") {
    throw new HttpsError("failed-precondition",
      "This photo can't be shared. Choose another one.",
      {reason: "photo_refused"});
  }
  return {status: "held", heldReason: "flagged"};
}

/** Shares one staged photo with the event's checked-in guests. */
export async function addEventHostPhotoHandler(
  request: CallableRequest<unknown>,
  deps: EventHostPhotoDeps = defaultEventHostPhotoDeps,
): Promise<EventHostPhotoCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<AddEventHostPhotoCallablePayload>(
    request, validateAddEventHostPhotoCallablePayload);
  const {eventId, photoId} = data;
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "addEventHostPhoto",
    {maxRequests: 120, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, eventId, uid);
  const {isHost} = authority;
  const nowMillis = deps.now().toMillis();
  await requireCanAdd(db, eventId, uid, authority, nowMillis);
  const bucket = deps.storageBucket();
  const ref = db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .doc(eventHostPhotoDocId(eventId, photoId));
  const expiresAtMillis = nowMillis + HOST_PHOTO_READ_URL_MILLIS;
  const respond = async (photo: EventHostPhotoDocument) =>
    requireValid(validateEventHostPhotoCallableResponse, {
      eventId,
      photo: await photoItem(bucket, photo, expiresAtMillis, {uid, isHost}),
      urlsExpireAtMillis: expiresAtMillis,
    }, "host photo");

  const existing = readRecordIfAny(await ref.get(),
    validateEventHostPhotoDocument);
  if (existing) return respond(requireOwn(existing, uid, isHost));

  const staged = await requireStagedUpload(bucket, isHost ?
    hostPhotoUploadPrefix(eventId, photoId) :
    guestPhotoUploadPrefix(eventId, uid, photoId), uid);
  // The original carries location data, so it goes once the photo is shared or
  // refused. When something didn't answer, it stays for the next try.
  try {
    const full = limitReached(await eventPhotos(db, eventId), uid, isHost);
    if (full) throw new HttpsError("resource-exhausted", full);
    const [source] = await fromOutside("File storage", () =>
      bucket.file(staged.path).download());
    const reencoded = await deps.reencode(source);
    const paths = hostPhotoPaths(eventId, photoId);
    const screened = isHost ? {status: "shown" as const, heldReason: null} :
      await screenGuestPhoto(db, deps, uid, paths.display, reencoded.display);
    await fromOutside("File storage", () => Promise.all([
      bucket.file(paths.display).save(reencoded.display,
        {resumable: false, contentType: "image/jpeg"}),
      bucket.file(paths.thumbnail).save(reencoded.thumbnail,
        {resumable: false, contentType: "image/jpeg"}),
    ]));
    const next: EventHostPhotoDocument = {
      eventId,
      organizerId: authority.organizerId,
      photoId,
      displayStoragePath: paths.display,
      thumbnailStoragePath: paths.thumbnail,
      width: reencoded.width,
      height: reencoded.height,
      sizeBytes: reencoded.display.length,
      uploadedByUid: uid,
      createdAtMillis: nowMillis,
      addedBy: isHost ? "host" : "guest",
      ...screened,
      reviewedAtMillis: null,
    };
    const stored = await db.runTransaction(async (tx) => {
      const current = readRecordIfAny(await tx.get(ref),
        validateEventHostPhotoDocument);
      if (current) return requireOwn(current, uid, isHost);
      tx.set(ref, requireValid(validateEventHostPhotoDocument, next,
        "host photo document"));
      return next;
    });
    await discardStaged(bucket, staged.path);
    return respond(stored);
  } catch (error) {
    if (error instanceof HttpsError && error.code !== "unavailable") {
      await discardStaged(bucket, staged.path);
    }
    throw error;
  }
}

/** A guest who picks someone else's photo id learns nothing about it. */
function requireOwn(photo: EventHostPhotoDocument, uid: string,
  isHost: boolean): EventHostPhotoDocument {
  if (isHost || photo.uploadedByUid === uid) return photo;
  throw new HttpsError("already-exists", "Choose the photo again.");
}

/** The event's shared photos for checked-in guests and the host team. */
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
  const nowMillis = deps.now().toMillis();
  const expiresAtMillis = nowMillis + HOST_PHOTO_READ_URL_MILLIS;
  const {isHost, event} = authority;
  const guestPhotos = access !== "none" &&
    await guestsCanAdd(db, data.eventId, event);
  let photos: Awaited<ReturnType<typeof photoItem>>[] = [];
  let canAdd = false;
  if (access !== "none") {
    const all = (await eventPhotos(db, data.eventId))
      .filter((photo) => photo.organizerId === authority.organizerId);
    const start = millisOf(event.startTime);
    canAdd = start !== null && start <= nowMillis &&
      (isHost || guestPhotos && !closedToGuests(event, nowMillis)) &&
      limitReached(all, uid, isHost) === null;
    const bucket = deps.storageBucket();
    photos = await Promise.all(all
      .filter((photo) => !isHeld(photo) || data.includeHeld === true &&
        (isHost || photo.uploadedByUid === uid))
      .sort((a, b) => b.createdAtMillis - a.createdAtMillis ||
        a.photoId.localeCompare(b.photoId))
      .map((photo) => photoItem(bucket, photo, expiresAtMillis,
        {uid, isHost})));
  }
  const organizerName = typeof authority.organizer.name === "string" &&
    authority.organizer.name.trim().length > 0 ?
    authority.organizer.name.trim().slice(0, 200) : null;
  return requireValid(validateEventHostPhotosCallableResponse, {
    eventId: data.eventId,
    organizerName,
    access,
    maxPhotos: isHost ? MAX_EVENT_HOST_PHOTOS : MAX_PHOTOS_PER_GUEST,
    photos,
    urlsExpireAtMillis: expiresAtMillis,
    canAdd,
    guestPhotos,
  }, "host photos");
}

/** Removes a shared photo and its files. */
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
  const ref = db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .doc(eventHostPhotoDocId(data.eventId, data.photoId));
  const removed = await db.runTransaction(async (tx) => {
    const current = readRecordIfAny(await tx.get(ref),
      validateEventHostPhotoDocument);
    if (current === undefined) {
      // Asked again after storage cut out: only leftover files remain, and
      // whoever took the photo back may finish that.
      if (!await hasCheckedIn(db, data.eventId, uid)) requireHost(authority);
      return null;
    }
    if (current.eventId !== data.eventId ||
        current.organizerId !== authority.organizerId) {
      throw new HttpsError("permission-denied",
        "Only the event's host team can manage its photos.");
    }
    // Guests take back their own photo, even one that is held.
    if (!addedByGuest(current) || current.uploadedByUid !== uid) {
      requireHost(authority);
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
  policy: signedInWithin(
    "photos come only from the event's managers and its checked-in guests"),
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
  policy: signedInWithin(
    "the event's managers remove any photo, and guests only their own"),
  input: validateDeleteEventHostPhotoCallablePayload,
  handler: (request) => deleteEventHostPhotoHandler(request),
});
