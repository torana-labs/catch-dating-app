import type {CallableRequest} from "firebase-functions/v2/https";
import {HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {callableWithLimits} from "../../../platform/callables/callable";
import {organizerManagers} from "../../../platform/callables/policies";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {TellEventGuestsPhotosReadyCallablePayload} from
  "../../../platform/generated/tellEventGuestsPhotosReadyCallablePayload";
import type {TellEventGuestsPhotosReadyCallableResponse} from
  "../../../platform/generated/tellEventGuestsPhotosReadyCallableResponse";
import {validateTellEventGuestsPhotosReadyCallablePayload} from
  "../../../platform/generated/validators/tellEventGuestsPhotosReadyInput";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {EVENT_HOST_PHOTOS_COLLECTION, isHeld, loadEventAuthority,
  MAX_EVENT_PHOTOS, requireHost} from "../../events/eventHostPhotos";
import {EVENT_RUN_UPDATES, runningEvent} from "./readUpdate";
import {firestore, guestsOf, tellGuests, type TellGuestsDeps, tellGuestsDeps}
  from "./tellGuests";
import {readRecordIfAny, readRecords} from
  "../../../platform/records/checkedReads";
import {validateEventHostPhotoDocument} from
  "../../../platform/generated/validators/eventHostPhotoDocument";
import {validateEventRunUpdateDocument} from
  "../../../platform/generated/validators/eventRunUpdateDocument";

// The host's button that tells the guests who came that the event's photos
// are ready. Pressing it again tells only those who haven't heard.

export interface PhotosReadyDeps extends TellGuestsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const photosReadyDeps: PhotosReadyDeps =
  {...tellGuestsDeps, firestore, checkRateLimit};

export async function tellEventGuestsPhotosReadyHandler(
  request: CallableRequest<unknown>,
  deps: PhotosReadyDeps = photosReadyDeps
): Promise<TellEventGuestsPhotosReadyCallableResponse> {
  const uid = requireAuth(request);
  const {eventId, action} =
    validateCallableWithAjv<TellEventGuestsPhotosReadyCallablePayload>(
      request, validateTellEventGuestsPhotosReadyCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "tellEventGuestsPhotosReady",
    {maxRequests: 30, windowMs: 60 * 1000});
  const authority = await loadEventAuthority(db, eventId, uid);
  requireHost(authority);
  const event = runningEvent(authority.event);
  const available = deps.enabled() && event !== null;
  let newlyTold = 0;
  if (action === "send") {
    if (!available) {
      throw new HttpsError("failed-precondition",
        "Messages to guests aren't on yet.", {reason: "messages_off"});
    }
    if (!await hasShownPhoto(db, eventId)) {
      throw new HttpsError("failed-precondition",
        "Add a photo first.", {reason: "no_photos"});
    }
    const due = {kind: "photos" as const, occurrence: "photos",
      entryId: null, contestId: null, roundIndex: null};
    // Only someone who came can see them.
    const tellings = (await guestsOf(db, eventId))
      .filter(({row}) => row.status === "checkedIn")
      .map((guest) => ({guest, due}));
    newlyTold = await tellGuests(db, {eventId, event, tellings}, deps);
  }
  return {eventId, available, newlyTold,
    toldAtMillis: await firstToldAt(db, eventId)};
}

async function hasShownPhoto(db: FirebaseFirestore.Firestore,
  eventId: string): Promise<boolean> {
  const photos = await db.collection(EVENT_HOST_PHOTOS_COLLECTION)
    .where("eventId", "==", eventId).limit(MAX_EVENT_PHOTOS).get();
  return readRecords(photos.docs, validateEventHostPhotoDocument)
    .some(({data}) => !isHeld(data));
}

async function firstToldAt(db: FirebaseFirestore.Firestore,
  eventId: string): Promise<number | null> {
  const first = await db.collection(EVENT_RUN_UPDATES)
    .where("eventId", "==", eventId).where("kind", "==", "photos")
    .orderBy("createdAtMillis").limit(1).get();
  const told = readRecordIfAny(first.docs[0], validateEventRunUpdateDocument);
  return told?.createdAtMillis ?? null;
}

// A large event's emails take a while.
export const tellEventGuestsPhotosReady = callableWithLimits(
  {timeoutSeconds: 300}, {
    name: "tellEventGuestsPhotosReady",
    policy: organizerManagers,
    input: validateTellEventGuestsPhotosReadyCallablePayload,
    handler: (request) => tellEventGuestsPhotosReadyHandler(request),
  });
