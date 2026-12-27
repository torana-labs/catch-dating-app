import {eventVenueSessionSigningKey} from "../../../domain/events/venueSessions";
import {recordAttendanceSignal} from "../../../domain/insights/marketplace/signalRecorders";
import {
  completeEventSuccessFirstHelloMissionHandler,
  type FirstHelloDeps,
  firstHelloPlatformDeps,
  startEventSuccessFirstHelloMissionHandler,
} from "../../../domain/live/eventSuccess/firstHelloCheckIn";
import {eventGuests} from "../../../platform/callables/policies";
import {validateStartEventSuccessFirstHelloMissionCallablePayload} from
  "../../../platform/generated/validators/startEventSuccessFirstHelloMissionInput";
import {callable, callableWithSecrets} from "../../../platform/callables/callable";
import {
  validateCompleteEventSuccessFirstHelloMissionCallablePayload,
} from
  "../../../platform/generated/validators/completeEventSuccessFirstHelloMissionInput";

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
