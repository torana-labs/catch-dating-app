import {eventVenueSessionSigningKey} from "../../events/venueSessions";
import {recordAttendanceSignal} from "../../marketplace/signalRecorders";
import {
  completeEventSuccessFirstHelloMissionHandler,
  type FirstHelloDeps,
  firstHelloPlatformDeps,
  startEventSuccessFirstHelloMissionHandler,
} from "../firstHelloCheckIn";
import {eventGuests} from "../../platform/callables/policies";
import {validateStartEventSuccessFirstHelloMissionCallablePayload} from
  "../../shared/generated/validators/startEventSuccessFirstHelloMissionInput";
import {callable, callableWithSecrets} from "../../platform/callables/callable";
import {
  validateCompleteEventSuccessFirstHelloMissionCallablePayload,
} from
  "../../shared/generated/validators/completeEventSuccessFirstHelloMissionInput"; // eslint-disable-line max-len

const firstHelloDeps: FirstHelloDeps = {
  ...firstHelloPlatformDeps,
  recordAttendanceSignal,
};

export const startEventSuccessFirstHelloMission = callableWithSecrets(
  [eventVenueSessionSigningKey],
  {},
  {
    name: "startEventSuccessFirstHelloMission",
    policy: eventGuests,
    input: validateStartEventSuccessFirstHelloMissionCallablePayload,
    handler: (request) => startEventSuccessFirstHelloMissionHandler(request,
      firstHelloDeps),
  },
);

export const completeEventSuccessFirstHelloMission = callable({
  name: "completeEventSuccessFirstHelloMission",
  policy: eventGuests,
  input: validateCompleteEventSuccessFirstHelloMissionCallablePayload,
  handler: (request) => completeEventSuccessFirstHelloMissionHandler(request,
    firstHelloDeps),
});
