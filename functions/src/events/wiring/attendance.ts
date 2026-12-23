import {onCall} from "firebase-functions/v2/https";
import {deferCompanionReadyCue} from "../../eventSuccess/deferredGuestCues";
import {recordAttendanceSignal} from "../../marketplace/signalRecorders";
import {
  appCheckCallableOptions,
  appCheckCallableOptionsWithSecrets,
} from "../../shared/callableOptions";
import {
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

export const markEventAttendance = onCall(
  appCheckCallableOptions,
  (request) => markEventAttendanceHandler(request, markEventAttendanceDeps)
);

export const selfCheckInAttendance = onCall(
  appCheckCallableOptionsWithSecrets([eventVenueSessionSigningKey]),
  (request) => selfCheckInAttendanceHandler(request, selfCheckInDeps)
);
