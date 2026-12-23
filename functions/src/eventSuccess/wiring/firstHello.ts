import {onCall} from "firebase-functions/v2/https";
import {eventVenueSessionSigningKey} from "../../events/venueSessions";
import {recordAttendanceSignal} from "../../marketplace/signalRecorders";
import {
  appCheckCallableOptions,
  appCheckCallableOptionsWithSecrets,
} from "../../shared/callableOptions";
import {
  completeEventSuccessFirstHelloMissionHandler,
  type FirstHelloDeps,
  firstHelloPlatformDeps,
  startEventSuccessFirstHelloMissionHandler,
} from "../firstHelloCheckIn";

const firstHelloDeps: FirstHelloDeps = {
  ...firstHelloPlatformDeps,
  recordAttendanceSignal,
};

export const startEventSuccessFirstHelloMission = onCall(
  appCheckCallableOptionsWithSecrets([eventVenueSessionSigningKey]),
  (request) => startEventSuccessFirstHelloMissionHandler(request,
    firstHelloDeps)
);

export const completeEventSuccessFirstHelloMission = onCall(
  appCheckCallableOptions,
  (request) => completeEventSuccessFirstHelloMissionHandler(request,
    firstHelloDeps)
);
