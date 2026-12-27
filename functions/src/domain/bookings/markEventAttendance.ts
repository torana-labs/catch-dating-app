import {CallableRequest, HttpsError} from
  "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {loadVerifiedRosterPhone, participationAfterPatch,
  readCatchBookingRoster, writeCatchBookingRoster} from "./catchBookingRoster";
import * as logger from "firebase-functions/logger";
import type {
  EventDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {requireAuth} from "../../platform/access/auth";
import type {MarkEventAttendanceCallablePayload} from
  "../../platform/generated/markEventAttendanceCallablePayload";
import {
  validateMarkEventAttendanceCallablePayload,
} from "../../platform/generated/validators/markEventAttendanceInput";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {
  eventParticipationId,
  eventParticipationPatch,
} from "../../platform/access/relationshipDocuments";
import {normalizeMarkEventAttendancePayload} from "../events/eventPayloadNormalization";
import {
  eventSuccessGuestCueAllowed,
  eventSuccessPrimitivesFor,
} from "../formats/formatPrimitives";
import {
  incrementInviteLinkCounterBestEffort,
} from "../events/inviteLinks";
import {
  eventOrganizerRef,
  isEventOrganizerManager,
  requireEventOrganizer,
} from "../../platform/access/eventOrganizers";
import {
  allowsPushPreference,
  eventCompanionReadyNotificationCopy,
  NotificationPreferenceDocument,
  sendFcmNotification,
} from "../../platform/push/notifications";
import {readConsumerPushToken} from "../../platform/push/consumerPushToken";
import {updateEventBookingCounters} from "../events/eventDocumentWrites";
import type {MovedBooking} from "./bookingAttendance";

export interface MarkEventAttendanceDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  increment: (value: number) => FirebaseFirestore.FieldValue;
  checkRateLimit: typeof checkRateLimit;
  /** Reports the check-in to insights, which owns the signal facts. */
  recordAttendanceSignal: (db: FirebaseFirestore.Firestore, attendance: {
    eventId: string;
    organizerId: string;
    uid: string;
    attended: boolean;
    sourceId: string;
  }) => Promise<void>;
  /** Holds the companion cue for a guest whose phone is away; live owns it. */
  deferCompanionReadyCue: (db: FirebaseFirestore.Firestore, params: {
    eventId: string;
    organizerId: string;
    uid: string;
  }) => Promise<void>;
  sendNotification: typeof sendFcmNotification;
}

interface EventSuccessPlanLike {
  selectedModuleIds?: unknown;
  contextualOpenersEnabled?: unknown;
}

const CONTEXTUAL_OPENERS_MODULE_ID = "contextual_openers";
const DECOMPOSED_FEEDBACK_MODULE_ID = "decomposed_feedback";

export const markEventAttendancePlatformDeps: Omit<MarkEventAttendanceDeps,
  "recordAttendanceSignal" | "deferCompanionReadyCue"> = {
    firestore: () => admin.firestore(),
    now: () => new Date(),
    increment: (value) => admin.firestore.FieldValue.increment(value),
    checkRateLimit,
    sendNotification: sendFcmNotification,
  };

/**
 * Callable function that toggles a single user's attendance for an event.
 *
 * Must be called by one of the event club's hosts.
 * Check-in window opens 10 minutes before the event's start time.
 *
 * If the user is already attended they are moved back to signed up; otherwise
 * they are marked attended. The eventParticipation edge is the roster source.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {MarkEventAttendanceDeps} deps Injectable dependencies for tests.
 * @return {Promise<object>} Attendance result.
 */
export async function markEventAttendanceHandler(
  request: CallableRequest<unknown>,
  deps: MarkEventAttendanceDeps
): Promise<{userId: string; attended: boolean}> {
  const uid = requireAuth(request);
  const {eventId, userId} =
    validateCallableWithAjv<MarkEventAttendanceCallablePayload>(
      request,
      validateMarkEventAttendanceCallablePayload,
      normalizeMarkEventAttendancePayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "markEventAttendance", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const eventRef = db.collection("events").doc(eventId);
  const eventSnap = await eventRef.get();

  if (!eventSnap.exists) {
    throw new HttpsError("not-found", "Event not found.");
  }

  const event = eventSnap.data() as EventDocument;
  if (event.status === "cancelled") {
    throw new HttpsError(
      "failed-precondition",
      "This event has been cancelled."
    );
  }

  const organizerSnap = await eventOrganizerRef(db, event).get();
  const organizer = requireEventOrganizer(organizerSnap, event);
  if (!isEventOrganizerManager(organizer, event, uid)) {
    throw new HttpsError(
      "permission-denied",
      "Only an organizer manager can mark attendance."
    );
  }

  // Check-in window opens 10 minutes before the event starts.
  const startTime = (event.startTime as FirebaseFirestore.Timestamp).toDate();
  const checkinWindow = new Date(startTime.getTime() - 10 * 60 * 1000);
  if (deps.now() < checkinWindow) {
    throw new HttpsError(
      "failed-precondition",
      "Attendance check-in is not open yet."
    );
  }

  const participationRef = db
    .collection("eventBookings")
    .doc(eventParticipationId(eventId, userId));

  // Read the participation edge and apply the checkedInCount delta inside one
  // transaction, conditioned on the in-transaction status, so concurrent or
  // retried check-ins cannot double-count or lose updates.
  const checkIn = await db.runTransaction(async (tx) => {
    const participationSnap = await tx.get(participationRef);
    const existingParticipation = participationSnap.exists ?
      participationSnap.data() as {
        status?: string;
        inviteLinkId?: string | null;
      } :
      null;
    if (
      existingParticipation?.status !== "signedUp" &&
      existingParticipation?.status !== "attended"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "This runner is not booked for this event."
      );
    }
    const alreadyAttended = existingParticipation.status === "attended";
    const rosterSlot = await readCatchBookingRoster({db, tx, eventId,
      uid: userId, verifiedPhone: () => loadVerifiedRosterPhone(userId)});
    updateEventBookingCounters(tx, eventRef, {
      checkedInCount: deps.increment(alreadyAttended ? -1 : 1),
    });
    const attendance = eventParticipationPatch({
      exists: participationSnap.exists,
      eventId,
      organizerId: event.organizerId,
      uid: userId,
      status: alreadyAttended ? "signedUp" : "attended",
    });
    tx.set(participationRef, attendance, {merge: true});
    writeCatchBookingRoster({db, tx, slot: rosterSlot,
      booking: participationAfterPatch(participationSnap.data(), attendance),
      now: admin.firestore.Timestamp.now()});
    return {
      alreadyAttended,
      inviteLinkId: existingParticipation.inviteLinkId,
    };
  });
  const {alreadyAttended, inviteLinkId} = checkIn;

  const attended = !alreadyAttended;
  await followHostAttendance(db, deps, {eventId, event,
    booking: {uid: userId, attended, inviteLinkId: inviteLinkId ?? null}});
  return {userId, attended};
}

/**
 * What follows whenever a host checks in, or undoes, a guest with a Catch
 * booking: their invite link's count, the attendance signal, and the cue that
 * opens their event companion.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {MarkEventAttendanceDeps} deps Injectable dependencies.
 * @param {object} change The event and the booking that changed.
 */
export async function followHostAttendance(
  db: FirebaseFirestore.Firestore,
  deps: MarkEventAttendanceDeps,
  change: {eventId: string; event: EventDocument; booking: MovedBooking},
): Promise<void> {
  const {eventId, event, booking: {uid, attended, inviteLinkId}} = change;
  await incrementInviteLinkCounterBestEffort({
    db,
    inviteLinkId,
    field: "checkedInCount",
    delta: attended ? 1 : -1,
  });
  await deps.recordAttendanceSignal(db, {
    eventId,
    organizerId: event.organizerId,
    uid,
    attended,
    sourceId: `host_attendance_${eventId}_${uid}_${attended}`,
  });
  if (attended) {
    await notifyCompanionReadyBestEffort({
      db, deps, eventId, userId: uid, event});
  }
}

/**
 * Sends a best-effort background companion deep link after host check-in.
 * @param {object} params Notification parameters.
 * @param {FirebaseFirestore.Firestore} params.db Firestore instance.
 * @param {MarkEventAttendanceDeps} params.deps Injectable dependencies.
 * @param {string} params.eventId Event id.
 * @param {string} params.userId Attendee uid.
 * @param {EventDocument} params.event Event document.
 * @return {Promise<void>}
 */
async function notifyCompanionReadyBestEffort(params: {
  db: FirebaseFirestore.Firestore;
  deps: MarkEventAttendanceDeps;
  eventId: string;
  userId: string;
  event: EventDocument;
}): Promise<void> {
  try {
    const [planSnap, userSnap] = await Promise.all([
      params.db.collection("eventSuccessPlans").doc(params.eventId).get(),
      params.db.collection("users").doc(params.userId).get(),
    ]);
    if (!planSnap.exists) return;

    const plan = planSnap.data() as EventSuccessPlanLike | undefined;
    if (!plan) return;
    const now = params.deps.now();
    const endTime = (params.event.endTime as FirebaseFirestore.Timestamp)
      .toDate();
    if (endTime > now &&
        !companionPushRespectsPhoneAvailability(params.event, now)) {
      // Phones are away while the activity runs: hold the push for the
      // next planned stop or the finish instead of dropping it.
      await params.deps.deferCompanionReadyCue(params.db, {
        eventId: params.eventId,
        organizerId: params.event.organizerId,
        uid: params.userId,
      });
      return;
    }
    if (!companionHasRelevantSurface({
      event: params.event,
      plan,
      now: params.deps.now(),
    })) {
      return;
    }

    const user = userSnap.data() as NotificationPreferenceDocument | undefined;
    if (!allowsPushPreference(user, "eventStatusUpdates")) return;
    const token = await readConsumerPushToken(params.db, params.userId);
    if (!token) return;

    const copy = eventCompanionReadyNotificationCopy(params.event);
    await params.deps.sendNotification({
      token,
      title: copy.title,
      body: copy.body,
      type: "eventCompanionReady",
      eventId: params.eventId,
      organizerId: params.event.organizerId,
    });
  } catch (error) {
    logger.error("Failed to send companion-ready notification", {
      eventId: params.eventId,
      userId: params.userId,
      error,
      reasonMessage: error instanceof Error ? error.message : String(error),
    });
  }
}

/**
 * Returns whether a companion push can land on an active attendee surface.
 * @param {object} params Runtime parameters.
 * @param {EventDocument} params.event Event document.
 * @param {EventSuccessPlanLike} params.plan Event-success plan.
 * @param {Date} params.now Current time.
 * @return {boolean} Whether the companion has relevant attendee content.
 */
function companionHasRelevantSurface(params: {
  event: EventDocument;
  plan: EventSuccessPlanLike;
  now: Date;
}): boolean {
  const eventEndTime = (
    params.event.endTime as FirebaseFirestore.Timestamp
  ).toDate();
  if (eventEndTime > params.now) {
    return companionPushRespectsPhoneAvailability(params.event, params.now);
  }

  return moduleSelected(
    params.plan.selectedModuleIds,
    DECOMPOSED_FEEDBACK_MODULE_ID
  ) || (
    params.plan.contextualOpenersEnabled === true &&
    moduleSelected(
      params.plan.selectedModuleIds,
      CONTEXTUAL_OPENERS_MODULE_ID
    )
  );
}

/**
 * A check-in push is an arrival cue. It may not interrupt a guest whose
 * phone stays away while the activity runs, such as a runner checked in by
 * the host after the start.
 * @param {EventDocument} event Event document.
 * @param {Date} now Current time.
 * @return {boolean} Whether the event's phone availability allows the push.
 */
export function companionPushRespectsPhoneAvailability(
  event: EventDocument,
  now: Date
): boolean {
  const startTime = (event.startTime as FirebaseFirestore.Timestamp).toDate();
  return eventSuccessGuestCueAllowed(
    eventSuccessPrimitivesFor(event.eventFormat).phoneAvailability,
    "arrival",
    startTime <= now
  );
}

/**
 * Checks whether a persisted event-success module id is selected.
 * @param {unknown} selectedModuleIds Persisted selected module ids.
 * @param {string} moduleId Module id to check.
 * @return {boolean} Whether the module is selected.
 */
function moduleSelected(selectedModuleIds: unknown, moduleId: string): boolean {
  return Array.isArray(selectedModuleIds) &&
    selectedModuleIds.includes(moduleId);
}
