import type {EventHostPhotosCallableResponse} from "../../../../functions/src/platform/generated/eventHostPhotosCallableResponse";
import type {EventHostPhotoCallableResponse} from "../../../../functions/src/platform/generated/eventHostPhotoCallableResponse";
import type {DeleteEventHostPhotoCallableResponse} from "../../../../functions/src/platform/generated/deleteEventHostPhotoCallableResponse";
import type {ReportEventHostPhotoCallableResponse} from "../../../../functions/src/platform/generated/reportEventHostPhotoCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {getFirebaseRuntime, invokeWebsiteCallable} from "./runtime";

/** An event's photos, as a guest who checked in sees, adds, removes and reports them. */
export type EventPhotoAlbum = EventHostPhotosCallableResponse;
export type EventPhoto = EventPhotoAlbum["photos"][number];

const call = <Request, Response>(name: string, payload: Request): Promise<Response> =>
  invokeWebsiteCallable(name, payload, claimFirebaseConfigured, "Event photos");

export function listEventPhotos(eventId: string): Promise<EventPhotoAlbum> {
  return call("listEventHostPhotos", {eventId, includeHeld: true});
}

/** Uploads the original where only the server can read it, then asks the server to check and share it. */
export async function addEventPhoto(eventId: string, uid: string, photoId: string, photo: Blob): Promise<EventPhoto> {
  const runtime = await getFirebaseRuntime();
  if (!runtime || !claimFirebaseConfigured) throw new Error("Event photos are not configured for this build.");
  const {getStorage, ref, uploadBytes} = await import("firebase/storage");
  const original = ref(getStorage(runtime.app), `events/${eventId}/guestPhotoUploads/${uid}/${photoId}/original.jpg`);
  await uploadBytes(original, photo, {contentType: "image/jpeg", customMetadata: {uploaderUid: uid}});
  return (await call<object, EventHostPhotoCallableResponse>("addEventHostPhoto", {eventId, photoId})).photo;
}

export function removeEventPhoto(eventId: string, photoId: string): Promise<DeleteEventHostPhotoCallableResponse> {
  return call("deleteEventHostPhoto", {eventId, photoId});
}

export function reportEventPhoto(eventId: string, photoId: string, reasonCode: string): Promise<ReportEventHostPhotoCallableResponse> {
  return call("reportEventHostPhoto", {eventId, photoId, reasonCode});
}
