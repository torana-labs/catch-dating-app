import * as logger from "firebase-functions/logger";
import {deferCompanionReadyCue} from "../../../domain/live/eventSuccess/deferredGuestCues";
import {recordAttendanceSignal} from "../../../domain/insights/marketplace/signalRecorders";
import {
  type EventAttendeeDeps,
  eventAttendeePlatformDeps,
  markEventAttendeeAttendanceHandler,
  setEventAttendeeAttendanceHandler,
} from "../../../domain/bookings/eventAttendees";
import {
  followHostAttendance,
  type MarkEventAttendanceDeps,
  markEventAttendanceHandler,
  markEventAttendancePlatformDeps,
} from "../../../domain/bookings/markEventAttendance";
import {
  type SelfCheckInDeps,
  selfCheckInAttendanceHandler,
  selfCheckInPlatformDeps,
} from "../../../domain/bookings/selfCheckInAttendance";
import {eventVenueSessionSigningKey} from "../../../domain/events/venueSessions";
import {eventGuests, eventManagers, eventTeam} from
  "../../../platform/callables/policies";
import {validateMarkEventAttendeeAttendanceCallablePayload} from
  "../../../platform/generated/validators/markEventAttendeeAttendanceInput";
import {callable, callableWithSecrets} from "../../../platform/callables/callable";
import {validateSetEventAttendeeAttendanceCallablePayload} from
  "../../../platform/generated/validators/setEventAttendeeAttendanceInput";
import {validateMarkEventAttendanceCallablePayload} from
  "../../../platform/generated/validators/markEventAttendanceInput";
import {validateSelfCheckInAttendanceCallablePayload} from
  "../../../platform/generated/validators/selfCheckInAttendanceInput";
import {errorFacts} from "../../../platform/callables/hiddenCause";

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
          {eventId: change.eventId, error: errorFacts(error)});
      }),
};

export const markEventAttendeeAttendance = callable({
  name: "markEventAttendeeAttendance",
  policy: eventTeam,
  input: validateMarkEventAttendeeAttendanceCallablePayload,
  handler: (request) =>
    markEventAttendeeAttendanceHandler(request, eventAttendeeDeps),
});

export const setEventAttendeeAttendance = callable({
  name: "setEventAttendeeAttendance",
  policy: eventTeam,
  input: validateSetEventAttendeeAttendanceCallablePayload,
  handler: (request) =>
    setEventAttendeeAttendanceHandler(request, eventAttendeeDeps),
});

export const markEventAttendance = callable({
  name: "markEventAttendance",
  policy: eventManagers,
  input: validateMarkEventAttendanceCallablePayload,
  handler: (request) =>
    markEventAttendanceHandler(request, markEventAttendanceDeps),
});

export const selfCheckInAttendance = callableWithSecrets(
  [eventVenueSessionSigningKey],
  {},
  {
    name: "selfCheckInAttendance",
    policy: eventGuests,
    input: validateSelfCheckInAttendanceCallablePayload,
    handler: (request) =>
      selfCheckInAttendanceHandler(request, selfCheckInDeps),
  },
);
