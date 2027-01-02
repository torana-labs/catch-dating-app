import {normalizeEventItinerary, assertValidEventItinerary} from
  "../event_itinerary";
import {normalizeUploadedPhotosForFirestore} from
  "../../../platform/media/uploadedPhotoNormalization";
import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {putEventSeatLedgerInTransaction} from
  "../eventSeatLedgers";
import type {EventDocument, OrganizerEventVenueDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {requireDoc} from "../../../platform/callables/validation";
import {EVENT_MAX_DURATION_MINUTES} from "../../../platform/businessRules";
import {organizerEventVenueDocumentId,
  assertOrganizerEventVenueSource} from "../organizerEventVenues";
import {canonicalJson} from
  "../../formats/eventSetupPreferences/resolve";
import {projectManagerEventSetupDefaults} from
  "../../formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from
  "../../formats/eventSetupDefaults/dependencies";
import {eventCityForVenue} from "../eventVenueCity";
import {assertPrivateEventBasicsEditable} from "./commitments";
import {assertCanSetEventPrice} from "../eventPriceAuthority";
import {eventListingTermsPatch, listingTermsCurrency,
  preparePrivateListingTerms, privateListingInviteCode} from "./listingTerms";
import {authorizeSetupManager, hashRequest, receiptFor,
  requireRevision, ProgressiveSetupDependencies,
  ProgressiveSetupResult} from "./service";

import type {UpdatePrivateEventDetailsCallablePayload} from
  "../../../platform/generated/updatePrivateEventDetailsCallablePayload";
import {validateUpdatePrivateEventDetailsCallablePayload} from
  "../../../platform/generated/validators/updatePrivateEventDetailsInput";

export type UpdatePrivateEventDetailsCommand =
  UpdatePrivateEventDetailsCallablePayload;
const ID = /^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$/;

function duration(value: unknown): number {
  if (!Number.isInteger(value) || (value as number) < 15 ||
      (value as number) > EVENT_MAX_DURATION_MINUTES) {
    throw new HttpsError("invalid-argument", "Invalid event duration.");
  }
  return value as number;
}

function venueName(value: unknown): string {
  if (!value || typeof value !== "object" ||
      typeof (value as {name?: unknown}).name !== "string") {
    throw new HttpsError("invalid-argument", "Invalid event venue.");
  }
  const name = (value as {name: string}).name.trim();
  if (!name || name.length > 240) {
    throw new HttpsError("invalid-argument", "Invalid event venue.");
  }
  return name;
}

/** Saves optional private details on the same canonical events/{id} record. */
export async function updatePrivateEventDetails(params: {
  actorUid: string;
  command: UpdatePrivateEventDetailsCommand;
  deps: ProgressiveSetupDependencies;
}): Promise<ProgressiveSetupResult> {
  const {actorUid, command, deps} = params;
  if (!ID.test(actorUid)) {
    throw new HttpsError("unauthenticated", "Sign in first.");
  }
  if (!validateUpdatePrivateEventDetailsCallablePayload(command)) {
    throw new HttpsError("invalid-argument", "Invalid event details.");
  }
  const {db} = deps;
  const eventRef = db.collection("events").doc(command.eventId);
  const receiptRef = receiptFor(db, actorUid, command.organizerId,
    command.requestId);
  const hash = hashRequest("details", command);
  return db.runTransaction(async (tx) => {
    const [organizerSnap, deletedSnap, eventSnap, defaultsSnap, receiptSnap] =
      await Promise.all([
        tx.get(db.collection("organizers").doc(command.organizerId)),
        tx.get(db.collection("deletedUsers").doc(actorUid)),
        tx.get(eventRef),
        tx.get(db.collection("organizerEventSetupDefaults")
          .doc(command.organizerId)),
        tx.get(receiptRef),
      ]);
    const organizer = authorizeSetupManager(organizerSnap, deletedSnap,
      actorUid);
    const event = eventSnap.data();
    if (!event || event.organizerId !== command.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    if (receiptSnap.exists) {
      const receipt = receiptSnap.data();
      if (isDiscardedDetailsReceipt(receipt!, actorUid, command)) {
        throw new HttpsError("aborted", "This change was discarded.", {
          ...privateDetailsReviewStale(command).details as object,
          reason: "event-details-discarded"});
      }
      if (receipt?.operation !== "details" ||
          receipt.actorUid !== actorUid ||
          receipt.organizerId !== command.organizerId ||
          receipt.eventId !== command.eventId ||
          receipt.requestHash !== hash ||
          !Number.isSafeInteger(receipt.appliedRevision)) {
        throw new HttpsError("already-exists",
          "This was already saved with different details. Refresh and try " +
            "again.");
      }
      return {eventId: command.eventId,
        setupRevision: receipt.appliedRevision,
        replayed: true};
    }
    if (!validateEventDocument(event) ||
        event.publicationState !== "private" ||
        event.publicRegistrationEnabled !== false ||
        event.status !== "active") {
      throw new HttpsError("failed-precondition",
        "Only active private event details can be edited here.");
    }
    const revision = requireRevision(event);
    if (revision !== command.expectedSetupRevision) {
      throw privateDetailsReviewStale(command);
    }
    const defaults = projectManagerEventSetupDefaults(command.organizerId,
      organizer, defaultsSnap.data(), eventSetupDefaultsDependencies(db));
    if (defaults.preferencesHash !== command.reviewedDefaultsHash) {
      throw privateDetailsReviewStale(command);
    }
    const venueDecision = command.details.venue;
    const preferredVenueId = venueDecision?.mode === "inherit" ?
      defaults.preferences.preferredVenueId : undefined;
    let savedVenue: OrganizerEventVenueDocument | undefined;
    if (venueDecision?.mode === "inherit") {
      if (!preferredVenueId || !ID.test(preferredVenueId)) {
        throw new HttpsError("failed-precondition",
          "Choose a venue before inheriting a saved place.");
      }
      const venueSnap = await tx.get(db.collection("organizerEventVenues")
        .doc(organizerEventVenueDocumentId(command.organizerId,
          preferredVenueId)));
      if (!venueSnap.exists) {
        throw new HttpsError("failed-precondition",
          "The saved place is unavailable.");
      }
      savedVenue = requireDoc<OrganizerEventVenueDocument>(venueSnap,
        "OrganizerEventVenueDocument");
      assertOrganizerEventVenueSource({venue: savedVenue,
        organizerId: command.organizerId, venueId: preferredVenueId,
        meetingLocation: savedVenue.meetingLocation});
    }

    const next: Record<string, unknown> = {...event};
    const patch: Record<string, unknown> = {};
    const drop = (key: string) => {
      if (!(key in next)) return;
      delete next[key];
      patch[key] = admin.firestore.FieldValue.delete();
    };
    const set = (key: string, value: unknown) => {
      next[key] = value;
      patch[key] = value;
    };
    if (command.details.description !== undefined) {
      set("description", command.details.description.trim());
    }
    if (command.details.distanceKm !== undefined) {
      set("distanceKm", command.details.distanceKm);
    }
    if (command.details.pace !== undefined) set("pace", command.details.pace);
    const externalBooking = command.details.externalBooking;
    if (externalBooking?.mode === "set") {
      set("externalBooking", {provider: externalBooking.value.provider,
        url: externalBooking.value.url});
    } else if (externalBooking?.mode === "clear") {
      drop("externalBooking");
    }
    if (command.details.planVisibleToGuests !== undefined) {
      set("planVisibleToGuests", command.details.planVisibleToGuests);
    }
    if (command.details.itinerary !== undefined) {
      set("itinerary", normalizeEventItinerary(command.details.itinerary));
    }
    if (command.details.eventPhotos !== undefined) {
      const photos = normalizeUploadedPhotosForFirestore(
        command.details.eventPhotos)
        .map((photo, position) => ({...photo, position}));
      set("eventPhotos", photos);
      set("photoUrl", photos[0]?.url ?? null);
    }
    const terms = command.details.admissionTerms;
    const privateAccessRef = db.collection("eventPrivateAccess")
      .doc(command.eventId);
    const privateAccessSnap = terms ? await tx.get(privateAccessRef) : null;
    if (terms) {
      // The event's market sets the currency; money records keep the old.
      const currency = await listingTermsCurrency({db, tx,
        eventId: command.eventId, event: event as unknown as EventDocument,
        terms});
      const termsPatch = eventListingTermsPatch(
        event as unknown as EventDocument, terms, currency);
      const priced = event as unknown as EventDocument;
      assertCanSetEventPrice({organizer, actorUid,
        next: {...termsPatch.eventPolicy?.pricing,
          basePriceInPaise: terms.priceInPaise},
        current: {...priced.eventPolicy?.pricing,
          basePriceInPaise: priced.priceInPaise ?? 0},
        usualPriceMinor: defaults.preferences.startingPriceMinor});
      for (const [key, value] of Object.entries(termsPatch)) set(key, value);
    }
    const durationDecision = command.details.durationMinutes;
    if (durationDecision) {
      if (durationDecision.mode === "clear") {
        drop("endTime");
      } else {
        const minutes = duration(durationDecision.mode === "inherit" ?
          defaults.preferences.usualDurationMinutes : durationDecision.value);
        const start = event.startTime as unknown as
          FirebaseFirestore.Timestamp;
        const startMillis = typeof start?.toMillis === "function" ?
          start.toMillis() : null;
        if (startMillis === null || !Number.isSafeInteger(startMillis)) {
          throw new HttpsError("failed-precondition",
            "Event start time needs review.");
        }
        set("endTime", deps.timestampFromMillis(startMillis +
          minutes * 60_000));
      }
    }
    if (event.firstPublishedAt !== undefined &&
        canonicalJson(event.endTime) !== canonicalJson(next.endTime)) {
      throw new HttpsError("failed-precondition",
        "A previously published schedule needs the event change flow.");
    }
    if (venueDecision) {
      for (const key of ["meetingPoint", "meetingLocation", "sourceVenueId",
        "startingPointLat", "startingPointLng", "locationDetails"]) {
        drop(key);
      }
      if (venueDecision.mode === "set") {
        const location = venueDecision.value;
        const name = venueName(location);
        set("meetingPoint", name);
        if ("latitude" in location && "longitude" in location) {
          set("meetingLocation", {...location, name});
          set("startingPointLat", location.latitude);
          set("startingPointLng", location.longitude);
          set("locationDetails", location.notes ?? null);
        }
      } else if (venueDecision.mode === "inherit" && savedVenue) {
        set("meetingPoint", savedVenue.meetingLocation.name);
        set("meetingLocation", savedVenue.meetingLocation);
        set("sourceVenueId", preferredVenueId);
        set("startingPointLat", savedVenue.meetingLocation.latitude);
        set("startingPointLng", savedVenue.meetingLocation.longitude);
        set("locationDetails", savedVenue.meetingLocation.notes ?? null);
      }
      const city = eventCityForVenue(event,
        next.meetingLocation as EventDocument["meetingLocation"]);
      if (city) {
        set("eventCityId", city.eventCityId);
        set("eventMarketId", city.eventMarketId);
      }
    }
    const formatDecision = command.details.eventFormat;
    if (formatDecision?.mode === "clear") drop("eventFormat");
    if (formatDecision?.mode === "set") {
      set("eventFormat", formatDecision.value);
    }
    if (formatDecision?.mode === "set") {
      const distanceKinds = ["socialRun", "running", "walking", "cycling"];
      if (!distanceKinds.includes(formatDecision.value.activityKind)) {
        // Compatibility fields are hidden for non-distance formats by readers.
        set("distanceKm", 0);
        set("pace", "easy");
      } else if (!event.eventFormat ||
          !distanceKinds.includes(event.eventFormat.activityKind)) {
        if (command.details.distanceKm === undefined) drop("distanceKm");
        if (command.details.pace === undefined) drop("pace");
      }
    }
    // Hosts can complete location/duration after offers or roster import.
    // Format changes can alter cohort/rotation expectations, so they retain
    // the same commitment guard as date/city changes. Unchanged format is
    // harmless when a client saves the complete details form.
    if (canonicalJson(event.eventFormat ?? null) !==
        canonicalJson(next.eventFormat ?? null)) {
      const guard = deps.assertBasicsEditable ??
        assertPrivateEventBasicsEditable;
      await guard({tx, db, eventId: command.eventId, event});
    }
    const startMillis = (event.startTime as unknown as
      FirebaseFirestore.Timestamp).toMillis();
    const endMillis = (next.endTime as FirebaseFirestore.Timestamp | undefined)
      ?.toMillis() ?? startMillis + EVENT_MAX_DURATION_MINUTES * 60_000;
    assertValidEventItinerary({
      itinerary: next.itinerary as EventDocument["itinerary"],
      startTimeMillis: startMillis, endTimeMillis: endMillis,
      eventFormat: next.eventFormat as EventDocument["eventFormat"],
    });
    if (!validateEventDocument(next)) {
      throw new HttpsError("invalid-argument", "Invalid event details.");
    }
    const ledger = terms ? await preparePrivateListingTerms({db, tx,
      eventId: command.eventId, before: event as unknown as EventDocument,
      after: next as unknown as EventDocument}) : null;
    // The host-private invite code follows the admission policy, as the
    // published update keeps it; checked before anything is written.
    const inviteCode = terms && privateAccessSnap ? privateListingInviteCode({
      eventPolicy: next.eventPolicy as EventDocument["eventPolicy"],
      terms, savedCode: privateAccessSnap.data()?.inviteCode}) : null;
    if (ledger?.ledger) {
      putEventSeatLedgerInTransaction(tx, db, ledger.ledger);
    }
    if (terms && privateAccessSnap) {
      if (inviteCode) {
        tx.set(privateAccessRef, {eventId: command.eventId,
          organizerId: command.organizerId, inviteCode,
          createdAt: privateAccessSnap.data()?.createdAt ??
            deps.serverTimestamp()}, {merge: true});
      } else if (privateAccessSnap.exists) {
        tx.delete(privateAccessRef);
      }
    }
    tx.update(eventRef, {...patch, setupRevision: revision + 1,
      updatedAt: deps.serverTimestamp()});
    tx.create(receiptRef, {operation: "details", actorUid,
      organizerId: command.organizerId, eventId: command.eventId,
      requestHash: hash, appliedRevision: revision + 1,
      createdAt: deps.serverTimestamp()});
    return {eventId: command.eventId, setupRevision: revision + 1,
      replayed: false};
  });
}


/** Only use after the transaction established no receipt and no active run. */
function privateDetailsReviewStale(
  command: UpdatePrivateEventDetailsCommand
): HttpsError {
  return new HttpsError("aborted", "Event settings changed. Review them again.",
    {reason: "event-details-review-stale", requestId: command.requestId,
      organizerId: command.organizerId, eventId: command.eventId,
      expectedSetupRevision: command.expectedSetupRevision,
      reviewedDefaultsHash: command.reviewedDefaultsHash});
}


/** Durable rejection blocks delayed sends of a discarded command. */
function isDiscardedDetailsReceipt(raw: Record<string, unknown>,
  actorUid: string, command: UpdatePrivateEventDetailsCommand): boolean {
  if (raw.outcome !== "discarded") return false;
  if (raw.operation !== "details" || raw.actorUid !== actorUid ||
      raw.organizerId !== command.organizerId ||
      raw.eventId !== command.eventId ||
      raw.requestHash !== hashRequest("details", command) ||
      raw.expectedSetupRevision !== command.expectedSetupRevision ||
      raw.appliedRevision !== undefined) {
    throw new HttpsError("already-exists",
      "This was already saved with different details. Refresh and try " +
        "again.");
  }
  return true;
}
