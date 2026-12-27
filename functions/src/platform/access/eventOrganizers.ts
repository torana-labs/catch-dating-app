import {HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument,
  OrganizerDocument,
} from "../generated/firestoreAdminTypes";
import {isOrganizerManager} from "./organizerHosts";
import {requireDoc} from "../callables/validation";
import {isProgramEvent} from "../records/programEvents";

export type EventOrganizerDocument = OrganizerDocument;

/**
 * Returns an event's required canonical organizer id. A program event has no
 * ordinary event surface, so every shared organizer check refuses it here;
 * the program callables check the program's own access instead.
 */
export function eventOrganizerId(event: EventDocument): string {
  if (isProgramEvent(event)) {
    throw new HttpsError("not-found", "Event not found.");
  }
  if (!event.organizerId) {
    throw new HttpsError("failed-precondition", "Event has no organizer.");
  }
  return event.organizerId;
}

/** Returns the canonical organizer authority reference for an event. */
export function eventOrganizerRef(
  db: FirebaseFirestore.Firestore,
  event: EventDocument
): FirebaseFirestore.DocumentReference {
  return db.collection("organizers").doc(eventOrganizerId(event));
}

/** Parses an event's canonical organizer authority document. */
export function requireEventOrganizer(
  snap: FirebaseFirestore.DocumentSnapshot,
  event: EventDocument
): EventOrganizerDocument {
  if (!snap.exists) {
    throw new HttpsError("not-found", "Organizer not found.");
  }
  eventOrganizerId(event);
  return requireDoc<OrganizerDocument>(snap, "OrganizerDocument");
}

/** Checks management privilege using canonical organizer authority. */
export function isEventOrganizerManager(
  organizer: EventOrganizerDocument,
  event: EventDocument,
  uid: string
): boolean {
  eventOrganizerId(event);
  return isOrganizerManager(organizer, uid);
}
