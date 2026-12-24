import * as logger from "firebase-functions/logger";
import {deferCompanionReadyCue} from "../../eventSuccess/deferredGuestCues";
import {recordAttendanceSignal} from "../../marketplace/signalRecorders";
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
import {eventGuests, eventManagers, eventTeam} from
  "../../platform/callables/policies";
import {validateMarkEventAttendeeAttendanceCallablePayload} from
  "../../shared/generated/validators/markEventAttendeeAttendanceInput";
import {callable, callableWithSecrets} from "../../platform/callables/callable";
import {validateSetEventAttendeeAttendanceCallablePayload} from
  "../../shared/generated/validators/setEventAttendeeAttendanceInput";
import {validateMarkEventAttendanceCallablePayload} from
  "../../shared/generated/validators/markEventAttendanceInput";
import {validateSelfCheckInAttendanceCallablePayload} from
  "../../shared/generated/validators/selfCheckInAttendanceInput";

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
