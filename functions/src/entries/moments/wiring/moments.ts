import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {programMomentSends} from "../../../domain/programmes/momentSends";
import {runOrganizerMomentRequest} from "../../../domain/messaging/moments/momentCallables";
import {ingestTravelLegWrite} from
  "../../../domain/messaging/moments/momentSchedule";
import {sweepMomentsAndReminders} from
  "../../../domain/messaging/eventNotices/reminders";
import {buildMomentRunnerDeps} from "../../../domain/messaging/moments/momentWiring";
import {momentTeam} from "../../../platform/callables/policies";
import {validateRunOrganizerMomentCallablePayload} from
  "../../../platform/generated/validators/runOrganizerMomentInput";
import {callableWithLimits} from "../../../platform/callables/callable";

const momentCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

export const runOrganizerMoment = callableWithLimits(momentCallableLimits, {
  name: "runOrganizerMoment",
  policy: momentTeam,
  input: validateRunOrganizerMomentCallablePayload,
  handler: (request) => runOrganizerMomentRequest(request,
    () => buildMomentRunnerDeps(programMomentSends)),
});

export const organizerMomentSweep = onSchedule(
  {
    schedule: "every 5 minutes",
    timeoutSeconds: 540,
    maxInstances: 1,
    // Scheduler wall clock only — quiet hours use each scope's own tz.
    timeZone: "Asia/Kolkata",
  },
  () => sweepMomentsAndReminders(buildMomentRunnerDeps(programMomentSends))
);

export const programTravelLegMoments = onDocumentWritten(
  {document: "programTravelLegs/{legId}", retry: true},
  (event) => ingestTravelLegWrite(event,
    () => buildMomentRunnerDeps(programMomentSends))
);
