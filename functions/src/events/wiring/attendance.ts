import * as logger from "firebase-functions/logger";
import {onCall} from "firebase-functions/v2/https";
import {deferCompanionReadyCue} from "../../eventSuccess/deferredGuestCues";
import {recordAttendanceSignal} from "../../marketplace/signalRecorders";
import {
  appCheckCallableOptions,
  appCheckCallableOptionsWithSecrets,
} from "../../shared/callableOptions";
import {
  type EventAttendeeDeps,
  eventAttendeePlatformDeps,
  markEventAttendeeAttendanceHandler,
  setEventAttendeeAttendanceHandler,
} from "../eventAttendees";
import {
  followHostAttendance,
  type MarkEventAttendanceDeps,
  markEventAttendanceHandler,
  markEventAttendancePlatformDeps,
} from "../markEventAttendance";
import {
  type SelfCheckInDeps,
  selfCheckInAttendanceHandler,
  selfCheckInPlatformDeps,
} from "../selfCheckInAttendance";
import {eventVenueSessionSigningKey} from "../venueSessions";

const markEventAttendanceDeps: MarkEventAttendanceDeps = {
  ...markEventAttendancePlatformDeps,
  recordAttendanceSignal,
  deferCompanionReadyCue,
};

const selfCheckInDeps: SelfCheckInDeps = {
  ...selfCheckInPlatformDeps,
  recordAttendanceSignal,
};

const eventAttendeeDeps: EventAttendeeDeps = {
  ...eventAttendeePlatformDeps,
  // The guest is checked in by now; the door never waits on, or fails for,
  // what follows.
  followAttendance: (db, change) =>
    followHostAttendance(db, markEventAttendanceDeps, change)
      .catch((error: unknown) => {
        logger.error("A check-in's follow-up failed.",
          {eventId: change.eventId, error});
      }),
};

export const markEventAttendeeAttendance = onCall(
  appCheckCallableOptions,
  (request) => markEventAttendeeAttendanceHandler(request, eventAttendeeDeps)
);

export const setEventAttendeeAttendance = onCall(
  appCheckCallableOptions,
  (request) => setEventAttendeeAttendanceHandler(request, eventAttendeeDeps)
);

export const markEventAttendance = onCall(
  appCheckCallableOptions,
  (request) => markEventAttendanceHandler(request, markEventAttendanceDeps)
);

export const selfCheckInAttendance = onCall(
  appCheckCallableOptionsWithSecrets([eventVenueSessionSigningKey]),
  (request) => selfCheckInAttendanceHandler(request, selfCheckInDeps)
);
